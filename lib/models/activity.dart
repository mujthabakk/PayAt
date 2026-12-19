import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _date(Object? v) => v is Timestamp
    ? v.toDate()
    : v is String
    ? DateTime.tryParse(v)
    : null;

/// Something a user did: added, edited or deleted an entry, or joined.
class Activity {
  final String id;
  final String type; // added | edited | deleted | joined
  final String uid;
  final String email;
  final int sn;
  final String name;
  final double amount;
  final DateTime at;

  const Activity({
    required this.id,
    required this.type,
    required this.uid,
    required this.email,
    this.sn = 0,
    this.name = '',
    this.amount = 0,
    required this.at,
  });

  /// Short sentence for the activity feed, without the actor.
  String get summary => switch (type) {
    'added' => 'added No. $sn, $name',
    'edited' => 'edited No. $sn, $name',
    'deleted' => 'deleted No. $sn, $name',
    'joined' => 'created an account',
    _ => type,
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'uid': uid,
    'email': email,
    'sn': sn,
    'name': name,
    'amount': amount,
    'at': at.toIso8601String(),
  };

  factory Activity.fromMap(String id, Map<String, dynamic> d) => Activity(
    id: id,
    type: (d['type'] ?? '') as String,
    uid: (d['uid'] ?? '') as String,
    email: (d['email'] ?? '') as String,
    sn: (d['sn'] as num?)?.toInt() ?? 0,
    name: (d['name'] ?? '') as String,
    amount: (d['amount'] as num?)?.toDouble() ?? 0,
    // A just-written server timestamp reads as null until it syncs.
    at: _date(d['at']) ?? DateTime.now(),
  );
}

/// A registered user, as the admin sees them.
class UserInfo {
  final String uid;
  final String email;
  final DateTime? joined;
  final DateTime? lastSeen;

  const UserInfo({
    required this.uid,
    required this.email,
    this.joined,
    this.lastSeen,
  });

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'email': email,
    'joined': joined?.toIso8601String(),
    'lastSeen': lastSeen?.toIso8601String(),
  };

  factory UserInfo.fromMap(String uid, Map<String, dynamic> d) => UserInfo(
    uid: uid,
    email: (d['email'] ?? '') as String,
    joined: _date(d['joined']),
    lastSeen: _date(d['lastSeen']) ?? DateTime.now(),
  );
}
