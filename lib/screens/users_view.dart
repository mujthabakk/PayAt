import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../models/activity.dart';
import '../models/payment.dart';
import '../services/report_service.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';
import 'overview_view.dart';

/// "5 min ago", "3 h ago", "2 d ago", then a date.
String ago(DateTime? t) {
  if (t == null) return '—';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  if (d.inDays < 7) return '${d.inDays} d ago';
  return fmtDate(t);
}

/// One row of the users table: profile plus what they recorded.
class _UserRow {
  final String uid;
  final String email;
  final DateTime? joined;
  final DateTime? lastSeen;
  final List<Payment> entries;
  _UserRow(this.uid, this.email, this.joined, this.lastSeen, this.entries);

  double get total => entries.fold(0, (s, p) => s + p.amount);
  bool get isAdmin => email.toLowerCase() == AppConfig.adminEmail.toLowerCase();
  DateTime? get lastEntry => entries.isEmpty
      ? null
      : entries.map((e) => e.createdAt).reduce((a, b) => a.isAfter(b) ? a : b);
  DateTime? get lastActive {
    final a = lastSeen, b = lastEntry;
    if (a == null) return b;
    if (b == null) return a;
    return a.isAfter(b) ? a : b;
  }
}

/// Admin only: every user, their activity, and a report per user.
class UsersView extends StatefulWidget {
  final List<Payment> items;
  final List<UserInfo> users;
  final List<Activity> activity;
  final PaymentActions actions;
  const UsersView({
    super.key,
    required this.items,
    required this.users,
    required this.activity,
    required this.actions,
  });

  @override
  State<UsersView> createState() => _UsersViewState();
}

class _UsersViewState extends State<UsersView> {
  String? _selected;
  String? _busy;

  /// Registered users, plus anyone who recorded entries before profiles
  /// were tracked. Most collected first.
  List<_UserRow> get _rows {
    final byUid = <String, List<Payment>>{};
    for (final p in widget.items) {
      byUid.putIfAbsent(p.createdBy, () => []).add(p);
    }
    final rows = <String, _UserRow>{
      for (final u in widget.users)
        u.uid: _UserRow(
          u.uid,
          u.email,
          u.joined,
          u.lastSeen,
          byUid[u.uid] ?? const [],
        ),
    };
    for (final e in byUid.entries) {
      rows.putIfAbsent(
        e.key,
        () =>
            _UserRow(e.key, e.value.first.createdByEmail, null, null, e.value),
      );
    }
    return rows.values.toList()..sort((a, b) {
      final t = b.total.compareTo(a.total);
      return t != 0 ? t : a.email.compareTo(b.email);
    });
  }

  Future<void> _export(String key, _UserRow u) async {
    if (u.entries.isEmpty) {
      toast(context, '${u.email} has no entries to export yet.', error: true);
      return;
    }
    setState(() => _busy = key);
    try {
      final label = 'All time · by ${u.email}';
      if (key == 'csv') {
        await ReportService.shareCsv(u.entries);
      } else {
        final pdf = await ReportService.buildPdf(
          payments: u.entries,
          period: label,
          generatedBy: widget.actions.user.email,
        );
        if (key == 'pdf') {
          await ReportService.downloadPdf(pdf);
        } else {
          await ReportService.sharePdf(
            pdf,
            'Payment report ($label): ${u.entries.length} entries, '
            'total ${money(u.total)}',
          );
        }
      }
    } catch (e) {
      if (mounted) toast(context, 'Export failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final selected = _selected == null
        ? null
        : rows.where((r) => r.uid == _selected).firstOrNull;
    return LayoutBuilder(
      builder: (context, c) {
        final pad = sidePad(c.maxWidth);
        final wide = c.maxWidth >= 900;
        return ListView(
          padding: EdgeInsets.fromLTRB(pad, wide ? 40 : 24, pad, 120),
          children: selected == null
              ? _overview(rows, wide)
              : _detail(selected, wide),
        );
      },
    );
  }

  // ------------------------------------------------------------ all users

  List<Widget> _overview(List<_UserRow> rows, bool wide) {
    final today = DateTime.now();
    bool isToday(DateTime? t) =>
        t != null &&
        t.year == today.year &&
        t.month == today.month &&
        t.day == today.day;
    final activeToday = rows.where((r) => isToday(r.lastActive)).length;
    final s = PaymentStats.from(widget.items);
    return [
      PageHeader(
        'Users',
        caption:
            '${rows.length} ${rows.length == 1 ? 'person' : 'people'} '
            'use ${AppConfig.appName} · $activeToday active today',
      ),
      FigureStrip([
        Figure(label: 'Users', value: '${rows.length}'),
        Figure(label: 'Active today', value: '$activeToday'),
        Figure(label: 'Entries', value: '${s.entries}'),
        Figure(label: 'Collected', value: money(s.total)),
      ]),
      const SizedBox(height: 16),
      Panel(
        title: 'All users',
        trailing: Text(
          'Click a user for their report',
          style: AppType.sans(size: 12.5, color: AppColors.muted),
        ),
        padding: const EdgeInsets.only(bottom: 6),
        child: rows.isEmpty
            ? const EmptyState(
                title: 'No users yet',
                message: 'People appear here once they sign in.',
              )
            : Column(
                children: [
                  if (wide) _usersHead(),
                  for (final r in rows) ...[const Divider(), _userRow(r, wide)],
                ],
              ),
      ),
      const SizedBox(height: 16),
      _activityPanel(widget.activity, 'Recent activity', showActor: true),
    ];
  }

  Widget _usersHead() => Container(
    color: AppColors.sunken,
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
    child: Row(
      children: [
        Expanded(flex: 5, child: Text('USER', style: AppType.eyebrow())),
        Expanded(flex: 2, child: Text('JOINED', style: AppType.eyebrow())),
        Expanded(flex: 2, child: Text('LAST ACTIVE', style: AppType.eyebrow())),
        Expanded(
          flex: 2,
          child: Text(
            'ENTRIES',
            textAlign: TextAlign.right,
            style: AppType.eyebrow(),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            'COLLECTED',
            textAlign: TextAlign.right,
            style: AppType.eyebrow(),
          ),
        ),
      ],
    ),
  );

  Widget _userRow(_UserRow r, bool wide) {
    final name = Row(
      children: [
        Initials(r.email, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.sans(weight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                wide
                    ? (r.isAdmin ? 'Administrator' : 'Collector')
                    : '${r.entries.length} entries · active ${ago(r.lastActive)}',
                style: AppType.sans(size: 12.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
    final muted = AppType.sans(size: 13, color: AppColors.ink2);
    return InkWell(
      onTap: () => setState(() => _selected = r.uid),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: wide
            ? Row(
                children: [
                  Expanded(flex: 5, child: name),
                  Expanded(
                    flex: 2,
                    child: Text(
                      r.joined == null ? '—' : fmtDate(r.joined!),
                      style: muted,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(ago(r.lastActive), style: muted),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${r.entries.length}',
                      textAlign: TextAlign.right,
                      style: AppType.figures(size: 13),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      money(r.total),
                      textAlign: TextAlign.right,
                      style: AppType.figures(weight: FontWeight.w600),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: name),
                  const SizedBox(width: 12),
                  Text(
                    money(r.total),
                    style: AppType.figures(weight: FontWeight.w600),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _activityPanel(
    List<Activity> list,
    String title, {
    required bool showActor,
  }) {
    final shown = list.take(40).toList();
    return Panel(
      title: title,
      padding: const EdgeInsets.only(bottom: 6),
      child: shown.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Text(
                'Adds, edits, deletes and new accounts will be listed here.',
                style: AppType.sans(color: AppColors.muted),
              ),
            )
          : Column(
              children: [
                for (final a in shown) ...[
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 84,
                          child: Text(
                            ago(a.at),
                            style: AppType.sans(
                              size: 12.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: switch (a.type) {
                              'deleted' => AppColors.danger,
                              'added' => AppColors.accent,
                              _ => AppColors.lineStrong,
                            },
                          ),
                        ),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                if (showActor)
                                  TextSpan(
                                    text: '${a.email.split('@').first} ',
                                    style: AppType.sans(
                                      size: 13.5,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                TextSpan(
                                  text: a.summary,
                                  style: AppType.sans(
                                    size: 13.5,
                                    color: AppColors.ink2,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (a.type != 'joined') ...[
                          const SizedBox(width: 12),
                          Text(
                            money(a.amount),
                            style:
                                AppType.figures(
                                  size: 13,
                                  color: a.type == 'deleted'
                                      ? AppColors.muted
                                      : AppColors.ink,
                                ).copyWith(
                                  decoration: a.type == 'deleted'
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  // ------------------------------------------------------------ one user

  List<Widget> _detail(_UserRow u, bool wide) {
    final s = PaymentStats.from(u.entries);
    final mine = widget.activity.where((a) => a.uid == u.uid).toList();
    final entries = [...u.entries]..sort((a, b) => a.sn.compareTo(b.sn));

    Widget busyOr(String key, Widget child, {Color color = Colors.white}) =>
        _busy == key
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: color),
          )
        : child;

    return [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _selected = null),
          icon: const Icon(Icons.arrow_back, size: 16),
          label: const Text('All users'),
        ),
      ),
      const SizedBox(height: 8),
      PageHeader(
        u.email,
        caption:
            '${u.isAdmin ? 'Administrator' : 'Collector'}'
            ' · joined ${u.joined == null ? '—' : fmtDate(u.joined!)}'
            ' · last active ${ago(u.lastActive)}',
      ),
      FigureStrip([
        Figure(label: 'Collected', value: money(s.total)),
        Figure(label: 'Entries', value: '${s.entries}'),
        Figure(label: 'People', value: '${s.persons}'),
        Figure(label: 'Average', value: money(s.average)),
      ]),
      const SizedBox(height: 16),
      Panel(
        title: 'Report for this user',
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton(
              onPressed: _busy == null ? () => _export('pdf', u) : null,
              child: busyOr('pdf', const Text('Download PDF')),
            ),
            OutlinedButton(
              onPressed: _busy == null ? () => _export('share', u) : null,
              child: busyOr(
                'share',
                const Text('Share PDF'),
                color: AppColors.ink,
              ),
            ),
            OutlinedButton(
              onPressed: _busy == null ? () => _export('csv', u) : null,
              child: busyOr(
                'csv',
                const Text('Spreadsheet (CSV)'),
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (wide)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: ModeBreakdown(stats: s)),
            const SizedBox(width: 16),
            Expanded(
              flex: 7,
              child: _activityPanel(mine, 'Activity', showActor: false),
            ),
          ],
        )
      else ...[
        ModeBreakdown(stats: s),
        const SizedBox(height: 16),
        _activityPanel(mine, 'Activity', showActor: false),
      ],
      const SizedBox(height: 16),
      Panel(
        title: 'Entries',
        trailing: Text(
          entries.isEmpty ? '' : 'Click to edit',
          style: AppType.sans(size: 12.5, color: AppColors.muted),
        ),
        padding: const EdgeInsets.only(bottom: 6),
        child: entries.isEmpty
            ? const EmptyState(
                title: 'No entries yet',
                message: 'This user has not recorded a payment.',
              )
            : Column(
                children: [
                  for (final p in entries) ...[
                    const Divider(),
                    InkWell(
                      onTap: () => widget.actions.edit(p),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 44,
                              child: Text(
                                '${p.sn}',
                                style: AppType.figures(
                                  size: 13,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.sans(
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: ModeTag(p.mode, size: 12.5),
                                      ),
                                      Text(
                                        '  ·  ${p.phone}  ·  ${fmtDate(p.createdAt)}',
                                        style: AppType.sans(
                                          size: 12.5,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              money(p.amount),
                              style: AppType.figures(weight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    ];
  }
}
