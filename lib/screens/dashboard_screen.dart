import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/repository.dart';
import '../models/activity.dart';
import '../models/payment.dart';
import '../widgets/common.dart';
import 'entries_view.dart';
import 'overview_view.dart';
import 'reports_view.dart';
import 'users_view.dart';

/// Ask the Entries grid to open a row for typing: a blank new row when
/// [payment] is null, otherwise that entry in edit mode.
class EditRequest {
  final Payment? payment;
  const EditRequest([this.payment]);
}

/// Actions the pages share. Kept in one place so every page behaves the same.
class PaymentActions {
  final AppUser user;

  /// Opens a blank row in the Entries grid.
  final VoidCallback add;

  /// Opens [Payment] for inline editing in the Entries grid.
  final void Function(Payment) edit;

  /// Writes a new or changed entry. Returns false (and shows why) on failure.
  final Future<bool> Function(Payment p, {required bool isNew}) save;
  final Future<void> Function(Payment) delete;
  final void Function(int tab) goTo;

  /// Pending [EditRequest] for the Entries grid to pick up.
  final ValueNotifier<EditRequest?> requests;
  const PaymentActions({
    required this.user,
    required this.add,
    required this.edit,
    required this.save,
    required this.delete,
    required this.goTo,
    required this.requests,
  });

  /// The super admin only views. Users add, edit and delete their own.
  bool get canAdd => !user.isAdmin;
  bool canModify(Payment p) => !user.isAdmin && p.createdBy == user.uid;
}

class DashboardScreen extends StatefulWidget {
  final Repository repo;
  final AppUser user;
  final int initialTab;
  const DashboardScreen({
    super.key,
    required this.repo,
    required this.user,
    this.initialTab = 0,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late int _tab = widget.initialTab;
  List<Payment> _items = [];
  bool _loading = true;
  String? _error;
  StreamSubscription<List<Payment>>? _sub;
  final _requests = ValueNotifier<EditRequest?>(null);

  // Admin only: registered users and the activity log.
  List<UserInfo> _users = [];
  List<Activity> _activity = [];
  StreamSubscription<List<UserInfo>>? _usersSub;
  StreamSubscription<List<Activity>>? _activitySub;

  List<(IconData, IconData, String)> get _tabs => [
    (Icons.space_dashboard_outlined, Icons.space_dashboard, 'Overview'),
    (Icons.format_list_bulleted, Icons.format_list_bulleted, 'Entries'),
    (Icons.description_outlined, Icons.description, 'Reports'),
    if (widget.user.isAdmin) (Icons.group_outlined, Icons.group, 'Users'),
  ];

  @override
  void initState() {
    super.initState();
    _sub = widget.repo
        .payments(widget.user)
        .listen(
          (list) => setState(() {
            _items = list;
            _loading = false;
            _error = null;
          }),
          onError: (Object e) => setState(() {
            _loading = false;
            _error = e.toString().contains('permission-denied')
                ? 'Firestore refused the request. Check the security rules '
                      'for the payments collection (see SETUP.md).'
                : 'The entries could not be loaded. Check your connection and '
                      'try again.\n\n$e';
          }),
        );
    widget.repo.touchUser(widget.user);
    if (widget.user.isAdmin) {
      _usersSub = widget.repo.users().listen(
        (u) => setState(() => _users = u),
        onError: (_) {},
      );
      _activitySub = widget.repo.activity().listen(
        (a) => setState(() => _activity = a),
        onError: (_) {},
      );
    }
  }

  @override
  void dispose() {
    _usersSub?.cancel();
    _activitySub?.cancel();
    _sub?.cancel();
    _requests.dispose();
    super.dispose();
  }

  void _add() {
    _go(1);
    _requests.value = const EditRequest();
  }

  void _edit(Payment p) {
    _go(1);
    _requests.value = EditRequest(p);
  }

  Future<bool> _save(Payment p, {required bool isNew}) async {
    try {
      if (isNew) {
        await widget.repo.add(p);
      } else {
        await widget.repo.update(p);
      }
      if (mounted) {
        toast(
          context,
          isNew
              ? 'No. ${p.sn} saved · ${money(p.amount)}'
              : 'No. ${p.sn} updated',
        );
      }
      return true;
    } catch (e) {
      if (mounted) toast(context, 'Not saved: $e', error: true);
      return false;
    }
  }

  Future<void> _delete(Payment p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete No. ${p.sn}?'),
        content: Text(
          '${p.name}, ${money(p.amount)} by ${p.mode}. This removes the '
          'entry for everyone and cannot be undone.',
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete entry'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.repo.delete(p);
      if (mounted) toast(context, 'No. ${p.sn} deleted');
    } catch (e) {
      if (mounted) toast(context, 'Not deleted: $e', error: true);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text('You are signed in as ${widget.user.email}.'),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.repo.signOut();
  }

  void _go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1000;
    final actions = PaymentActions(
      user: widget.user,
      add: _add,
      edit: _edit,
      save: _save,
      delete: _delete,
      goTo: _go,
      requests: _requests,
    );

    Widget page;
    if (_loading) {
      page = const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(minHeight: 2),
      );
    } else if (_error != null) {
      page = Center(
        child: SingleChildScrollView(
          child: EmptyState(title: 'Nothing to show', message: _error!),
        ),
      );
    } else {
      page = switch (_tab) {
        0 => OverviewView(items: _items, actions: actions),
        1 => EntriesView(items: _items, actions: actions),
        2 => ReportsView(items: _items, actions: actions),
        _ => UsersView(
          items: _items,
          users: _users,
          activity: _activity,
          actions: actions,
        ),
      };
    }

    final body = Column(
      children: [
        if (widget.repo.isDemo)
          Container(
            width: double.infinity,
            color: AppColors.noticeSoft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'Demo mode: entries stay on this device. Connect Firebase to sync '
              '(SETUP.md).',
              style: AppType.sans(size: 12.5, color: AppColors.notice),
            ),
          ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            switchInCurve: Curves.easeOut,
            child: KeyedSubtree(key: ValueKey(_tab), child: page),
          ),
        ),
      ],
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            _Sidebar(
              tab: _tab,
              tabs: _tabs,
              user: widget.user,
              onSelect: _go,
              onAdd: widget.user.isAdmin ? null : _add,
              onSignOut: _logout,
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Wordmark(size: 22),
        actions: [
          _AccountMenu(user: widget.user, onSignOut: _logout),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(),
        ),
      ),
      body: body,
      floatingActionButton: widget.user.isAdmin
          ? null
          : FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add, size: 20),
              label: const Text('New entry'),
            ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _go,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            for (final t in _tabs)
              NavigationDestination(
                icon: Icon(t.$1),
                selectedIcon: Icon(t.$2),
                label: t.$3,
              ),
          ],
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final int tab;
  final List<(IconData, IconData, String)> tabs;
  final AppUser user;
  final ValueChanged<int> onSelect;
  final VoidCallback? onAdd;
  final VoidCallback onSignOut;
  const _Sidebar({
    required this.tab,
    required this.tabs,
    required this.user,
    required this.onSelect,
    this.onAdd,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: 240,
    decoration: const BoxDecoration(
      color: AppColors.surface,
      border: Border(right: BorderSide(color: AppColors.line)),
    ),
    padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wordmark(size: 24),
          ),
        ),
        const SizedBox(height: 32),
        if (onAdd != null) ...[
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('New entry'),
          ),
          const SizedBox(height: 24),
        ],
        for (var i = 0; i < tabs.length; i++)
          _NavItem(
            icon: tab == i ? tabs[i].$2 : tabs[i].$1,
            label: tabs[i].$3,
            selected: tab == i,
            onTap: () => onSelect(i),
          ),
        const Spacer(),
        const Divider(),
        const SizedBox(height: 14),
        Row(
          children: [
            Initials(user.email, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.sans(size: 13, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.isAdmin ? 'Administrator' : 'Collector',
                    style: AppType.sans(size: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Sign out',
              onPressed: onSignOut,
              icon: const Icon(Icons.logout, size: 18),
            ),
          ],
        ),
      ],
    ),
  );
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Material(
      color: selected ? AppColors.paper : Colors.transparent,
      borderRadius: BorderRadius.circular(Radii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? AppColors.accent : AppColors.muted,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: AppType.sans(
                  weight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? AppColors.ink : AppColors.ink2,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AccountMenu extends StatelessWidget {
  final AppUser user;
  final VoidCallback onSignOut;
  const _AccountMenu({required this.user, required this.onSignOut});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Account',
    position: PopupMenuPosition.under,
    onSelected: (_) => onSignOut(),
    itemBuilder: (_) => [
      PopupMenuItem(
        enabled: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user.email,
              style: AppType.sans(size: 13, weight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              user.isAdmin ? 'Administrator' : 'Collector',
              style: AppType.sans(size: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'out',
        child: Text('Sign out', style: AppType.sans()),
      ),
    ],
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Initials(user.email, size: 32),
    ),
  );
}
