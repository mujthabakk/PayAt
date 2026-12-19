import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../models/payment.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';

class OverviewView extends StatelessWidget {
  final List<Payment> items;
  final PaymentActions actions;
  const OverviewView({super.key, required this.items, required this.actions});

  @override
  Widget build(BuildContext context) {
    final s = PaymentStats.from(items);
    return LayoutBuilder(
      builder: (context, c) {
        final pad = sidePad(c.maxWidth);
        final wide = c.maxWidth >= 900;
        return ListView(
          padding: EdgeInsets.fromLTRB(pad, wide ? 40 : 24, pad, 120),
          children: [
            PageHeader(
              'Overview',
              caption:
                  '${DateFormat('EEEE, d MMMM').format(DateTime.now())}'
                  ' · ${actions.user.isAdmin ? 'All collectors' : 'Your entries'}',
            ),
            _Hero(stats: s),
            const SizedBox(height: 16),
            FigureStrip([
              Figure(label: 'People', value: '${s.persons}'),
              Figure(label: 'Entries', value: '${s.entries}'),
              Figure(label: 'Largest', value: money(s.highest)),
            ]),
            const SizedBox(height: 16),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: ModeBreakdown(stats: s)),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 7,
                    child: _Recent(items: items, actions: actions),
                  ),
                ],
              )
            else ...[
              _Recent(items: items, actions: actions),
              const SizedBox(height: 16),
              ModeBreakdown(stats: s),
            ],
          ],
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  final PaymentStats stats;
  const _Hero({required this.stats});

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final total = Figure(
      label: 'Total collected',
      value: money(s.total),
      note: s.entries == 0
          ? 'Nothing recorded yet.'
          : 'From ${s.persons} ${s.persons == 1 ? 'person' : 'people'} '
                'across ${s.entries} ${s.entries == 1 ? 'entry' : 'entries'}.',
      hero: true,
    );
    final today = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('TODAY', style: AppType.eyebrow()),
        const SizedBox(height: 10),
        Text(
          money(s.todayTotal),
          style: AppType.serif(size: 32, color: AppColors.accent, height: 1),
        ),
        const SizedBox(height: 8),
        Text(
          s.todayEntries == 0
              ? 'No entries yet today'
              : '${s.todayEntries} ${s.todayEntries == 1 ? 'entry' : 'entries'}',
          style: AppType.sans(size: 13, color: AppColors.muted),
        ),
      ],
    );
    return Card(
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < 620) {
            return Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  total,
                  const SizedBox(height: 22),
                  const Divider(),
                  const SizedBox(height: 18),
                  today,
                ],
              ),
            );
          }
          // The sunken "today" panel is painted behind the row instead of
          // stretching it with IntrinsicHeight, which can overflow by 1px.
          final rightW = c.maxWidth * 2 / 5;
          return Stack(
            children: [
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: rightW,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.sunken,
                    border: Border(left: BorderSide(color: AppColors.line)),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 28, 24, 28),
                      child: total,
                    ),
                  ),
                  SizedBox(
                    width: rightW,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 32, 24, 28),
                      child: today,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Totals per payment mode: a split bar, then one row per mode.
class ModeBreakdown extends StatelessWidget {
  final PaymentStats stats;
  const ModeBreakdown({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final entries = stats.byMode.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Panel(
      title: 'By payment mode',
      child: entries.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Totals per mode appear after the first entry.',
                style: AppType.sans(color: AppColors.muted),
              ),
            )
          : Column(
              children: [
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                    height: 8,
                    child: Row(
                      children: [
                        for (var i = 0; i < entries.length; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            flex: (entries[i].value / stats.total * 1000)
                                .round()
                                .clamp(1, 1000),
                            child: Container(
                              color: AppColors.forMode(entries[i].key),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        Expanded(child: ModeTag(entries[i].key, size: 14)),
                        SizedBox(
                          width: 52,
                          child: Text(
                            '${(entries[i].value / stats.total * 100).round()}%',
                            textAlign: TextAlign.right,
                            style: AppType.figures(
                              size: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 120,
                          child: Text(
                            money(entries[i].value),
                            textAlign: TextAlign.right,
                            style: AppType.figures(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _Recent extends StatelessWidget {
  final List<Payment> items;
  final PaymentActions actions;
  const _Recent({required this.items, required this.actions});

  @override
  Widget build(BuildContext context) {
    final recent = [...items]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return Panel(
      title: 'Latest entries',
      padding: const EdgeInsets.only(bottom: 6),
      trailing: recent.isEmpty
          ? null
          : TextButton(
              onPressed: () => actions.goTo(1),
              child: Text(
                'See all ${recent.length}',
                style: AppType.sans(
                  size: 13,
                  weight: FontWeight.w600,
                  color: AppColors.accent,
                ),
              ),
            ),
      child: recent.isEmpty
          ? EmptyState(
              title: 'No entries yet',
              message: 'Record the first payment and it will show up here.',
              action: actions.canAdd
                  ? FilledButton(
                      onPressed: actions.add,
                      child: const Text('New entry'),
                    )
                  : null,
            )
          : Column(
              children: [
                for (final p in recent.take(6)) ...[
                  const Divider(),
                  InkWell(
                    onTap: actions.canModify(p) ? () => actions.edit(p) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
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
                                  style: AppType.sans(weight: FontWeight.w600),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    Flexible(
                                      child: ModeTag(p.mode, size: 12.5),
                                    ),
                                    Text(
                                      '  ·  ${fmtDate(p.createdAt)}',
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
    );
  }
}
