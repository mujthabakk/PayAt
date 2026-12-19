import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide UserInfo;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/activity.dart';
import '../models/payment.dart';

class AppUser {
  final String uid;
  final String email;
  const AppUser(this.uid, this.email);
  bool get isAdmin => email.toLowerCase() == AppConfig.adminEmail.toLowerCase();
}

/// Everything the UI needs from the backend.
abstract class Repository {
  bool get isDemo;
  Stream<AppUser?> authChanges();
  AppUser? get currentUser;
  Future<void> signIn(String email, String password);

  /// Creates a new (non-admin) account and signs it in.
  Future<void> signUp(String email, String password);
  Future<void> signOut();

  /// Admin gets every entry; other users get only their own.
  Stream<List<Payment>> payments(AppUser user);
  Future<void> add(Payment p);
  Future<void> update(Payment p);
  Future<void> delete(Payment p);

  /// Records that [user] is active (and registers them the first time).
  Future<void> touchUser(AppUser user);

  /// Admin only: every registered user.
  Stream<List<UserInfo>> users();

  /// Admin only: recent activity from everyone, newest first.
  Stream<List<Activity>> activity();
}

// ---------------------------------------------------------------------------
// Firebase (the real backend)
// ---------------------------------------------------------------------------

class FirebaseRepository implements Repository {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(AppConfig.collection);

  @override
  bool get isDemo => false;

  AppUser? _map(User? u) => u == null ? null : AppUser(u.uid, u.email ?? '');

  @override
  Stream<AppUser?> authChanges() => _auth.authStateChanges().map(_map);

  @override
  AppUser? get currentUser => _map(_auth.currentUser);

  @override
  Future<void> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthError(_message(e.code));
    }
  }

  @override
  Future<void> signUp(String email, String password) async {
    try {
      await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthError(_message(e.code));
    }
  }

  String _message(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'An account with this email already exists. Sign in instead.';
      case 'weak-password':
        return 'Choose a stronger password (at least 6 characters).';
      case 'operation-not-allowed':
        return 'Sign-up is turned off. Enable Email/Password in the '
            'Firebase console (Authentication → Sign-in method).';
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection.';
      default:
        return 'That did not work ($code). Please try again.';
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Stream<List<Payment>> payments(AppUser user) {
    // Sorting happens on the device so no composite index is needed.
    final Query<Map<String, dynamic>> q = user.isAdmin
        ? _col
        : _col.where('createdBy', isEqualTo: user.uid);
    return q.snapshots().map((s) {
      final list = s.docs
          .map((d) => Payment.fromFirestore(d.id, d.data()))
          .toList();
      list.sort((a, b) => b.sn.compareTo(a.sn));
      return list;
    });
  }

  @override
  Future<void> add(Payment p) async {
    await _col.add(p.toFirestore());
    await _log('added', p);
  }

  @override
  Future<void> update(Payment p) async {
    await _col.doc(p.id).update(p.toFirestore());
    await _log('edited', p);
  }

  @override
  Future<void> delete(Payment p) async {
    await _col.doc(p.id).delete();
    await _log('deleted', p);
  }

  /// Activity logging never blocks or fails the real action.
  Future<void> _log(String type, [Payment? p]) async {
    final u = _auth.currentUser;
    if (u == null) return;
    try {
      await _db.collection('activity').add({
        'type': type,
        'uid': u.uid,
        'email': u.email ?? '',
        'sn': p?.sn ?? 0,
        'name': p?.name ?? '',
        'amount': p?.amount ?? 0,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  @override
  Future<void> touchUser(AppUser user) async {
    try {
      final ref = _db.collection('users').doc(user.uid);
      final isNew = !(await ref.get()).exists;
      await ref.set({
        'email': user.email,
        'lastSeen': FieldValue.serverTimestamp(),
        if (isNew) 'joined': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (isNew) await _log('joined');
    } catch (_) {}
  }

  @override
  Stream<List<UserInfo>> users() => _db
      .collection('users')
      .snapshots()
      .map((s) => [for (final d in s.docs) UserInfo.fromMap(d.id, d.data())]);

  @override
  Stream<List<Activity>> activity() => _db
      .collection('activity')
      .orderBy('at', descending: true)
      .limit(500)
      .snapshots()
      .map((s) => [for (final d in s.docs) Activity.fromMap(d.id, d.data())]);
}

// ---------------------------------------------------------------------------
// Demo mode: used only until Firebase is configured (see SETUP.md).
// Data is kept on this device, so you can try the app straight away.
// ---------------------------------------------------------------------------

class DemoRepository implements Repository {
  static const _demoPassword = 'admin@123##2';
  static const _key = 'demo_payments';
  static const _userKey = 'demo_user';
  static const _accountsKey = 'demo_accounts';
  static const _usersKey = 'demo_users';
  static const _activityKey = 'demo_activity';
  final _usersCtrl = StreamController<List<UserInfo>>.broadcast();
  final _activityCtrl = StreamController<List<Activity>>.broadcast();

  final _authCtrl = StreamController<AppUser?>.broadcast();
  final _dataCtrl = StreamController<List<Payment>>.broadcast();
  AppUser? _user;
  List<Payment> _items = [];
  late SharedPreferences _prefs;

  static Future<DemoRepository> create() async {
    final r = DemoRepository();
    r._prefs = await SharedPreferences.getInstance();
    final raw = r._prefs.getString(_key);
    if (raw != null) {
      r._items = (jsonDecode(raw) as List)
          .map((e) => Payment.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    final saved = r._prefs.get(_userKey);
    if (saved == true) {
      r._user = const AppUser('demo-admin', AppConfig.adminEmail);
    } else if (saved is String && saved.isNotEmpty) {
      r._user = AppUser('demo-$saved', saved);
    }
    return r;
  }

  @override
  bool get isDemo => true;

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> authChanges() async* {
    yield _user;
    yield* _authCtrl.stream;
  }

  @override
  Future<void> signIn(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final e = email.trim().toLowerCase();
    if (e == AppConfig.adminEmail && password == _demoPassword) {
      _user = const AppUser('demo-admin', AppConfig.adminEmail);
    } else if (e != AppConfig.adminEmail && _accounts[e] == password) {
      _user = AppUser('demo-$e', e);
    } else {
      throw AuthError('Wrong email or password.');
    }
    if (_user!.isAdmin) {
      await _prefs.setBool(_userKey, true);
    } else {
      await _prefs.setString(_userKey, e);
    }
    _authCtrl.add(_user);
  }

  Map<String, String> get _accounts {
    final raw = _prefs.getString(_accountsKey);
    return raw == null ? {} : Map<String, String>.from(jsonDecode(raw) as Map);
  }

  @override
  Future<void> signUp(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final e = email.trim().toLowerCase();
    final accounts = _accounts;
    if (e == AppConfig.adminEmail || accounts.containsKey(e)) {
      throw AuthError(
        'An account with this email already exists. Sign in instead.',
      );
    }
    if (password.length < 6) {
      throw AuthError('Choose a stronger password (at least 6 characters).');
    }
    accounts[e] = password;
    await _prefs.setString(_accountsKey, jsonEncode(accounts));
    _user = AppUser('demo-$e', e);
    await _prefs.setString(_userKey, e);
    _authCtrl.add(_user);
  }

  @override
  Future<void> signOut() async {
    _user = null;
    await _prefs.remove(_userKey);
    _authCtrl.add(null);
  }

  List<Payment> get _sorted =>
      [..._items]..sort((a, b) => b.sn.compareTo(a.sn));

  Future<void> _save() async {
    await _prefs.setString(
      _key,
      jsonEncode(_items.map((e) => e.toJson()).toList()),
    );
    _dataCtrl.add(_sorted);
  }

  @override
  Stream<List<Payment>> payments(AppUser user) async* {
    yield _sorted;
    yield* _dataCtrl.stream;
  }

  @override
  Future<void> add(Payment p) async {
    _items.add(
      p.copyWith(id: DateTime.now().microsecondsSinceEpoch.toString()),
    );
    await _save();
    await _log('added', p);
  }

  @override
  Future<void> update(Payment p) async {
    _items = [for (final e in _items) e.id == p.id ? p : e];
    await _save();
    await _log('edited', p);
  }

  @override
  Future<void> delete(Payment p) async {
    _items.removeWhere((e) => e.id == p.id);
    await _save();
    await _log('deleted', p);
  }

  List<Activity> get _activity {
    final raw = _prefs.getString(_activityKey);
    if (raw == null) return [];
    return [
      for (final e in jsonDecode(raw) as List)
        Activity.fromMap('', Map<String, dynamic>.from(e as Map)),
    ];
  }

  Map<String, UserInfo> get _users {
    final raw = _prefs.getString(_usersKey);
    if (raw == null) return {};
    return {
      for (final e in (jsonDecode(raw) as Map).entries)
        e.key as String: UserInfo.fromMap(
          e.key as String,
          Map<String, dynamic>.from(e.value as Map),
        ),
    };
  }

  Future<void> _log(String type, [Payment? p]) async {
    final u = _user;
    if (u == null) return;
    final list = [
      Activity(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        type: type,
        uid: u.uid,
        email: u.email,
        sn: p?.sn ?? 0,
        name: p?.name ?? '',
        amount: p?.amount ?? 0,
        at: DateTime.now(),
      ),
      ..._activity,
    ].take(500).toList();
    await _prefs.setString(
      _activityKey,
      jsonEncode([for (final a in list) a.toJson()]),
    );
    _activityCtrl.add(list);
  }

  @override
  Future<void> touchUser(AppUser user) async {
    final users = _users;
    final old = users[user.uid];
    users[user.uid] = UserInfo(
      uid: user.uid,
      email: user.email,
      joined: old?.joined ?? DateTime.now(),
      lastSeen: DateTime.now(),
    );
    await _prefs.setString(
      _usersKey,
      jsonEncode({for (final e in users.entries) e.key: e.value.toJson()}),
    );
    _usersCtrl.add(users.values.toList());
    if (old == null) await _log('joined');
  }

  @override
  Stream<List<UserInfo>> users() async* {
    yield _users.values.toList();
    yield* _usersCtrl.stream;
  }

  @override
  Stream<List<Activity>> activity() async* {
    yield _activity;
    yield* _activityCtrl.stream;
  }
}

class AuthError implements Exception {
  final String message;
  AuthError(this.message);
  @override
  String toString() => message;
}
