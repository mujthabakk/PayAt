import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../models/payment.dart';
import '../services/report_service.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';

enum _Period { all, today, week, month, custom }

class ReportsView extends StatefulWidget {
  final List<Payment> items;
  final PaymentActions actions;
  const ReportsView({super.key, required this.items, required this.actions});

  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  _Period _period = _Period.all;
  DateTimeRange? _range;
  String? _mode;

  /// Admin only: limit the report to one collector (their uid).
  String? _collector;
  String? _busy;

  static final _d = DateFormat('d MMM yyyy');

  DateTimeRange? get _activeRange {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_period) {
      case _Period.all:
        return null;
      case _Period.today:
        return DateTimeRange(start: today, end: today);
      case _Period.week:
        return DateTimeRange(
          start: today.subtract(Duration(days: today.weekday - 1)),
          end: today,
        );
      case _Period.month:
        return DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: today,
        );
      case _Period.custom:
        return _range;
    }
  }

  String get _periodLabel {
    final r = _activeRange;
    final base = r == null
        ? 'All time'
        : r.start == r.end
        ? _d.format(r.start)
        : '${_d.format(r.start)} – ${_d.format(r.end)}';
    final withMode = _mode == null ? base : '$base · $_mode only';
    return _collector == null
        ? withMode
        : '$withMode · by ${_collectors[_collector] ?? 'unknown'}';
  }

  bool get _admin => widget.actions.user.isAdmin;

  /// uid → email of everyone who has recorded an entry.
  Map<String, String> get _collectors => {
    for (final p in widget.items)
      p.createdBy: p.createdByEmail.isEmpty ? 'unknown' : p.createdByEmail,
  };

  List<Payment> get _filtered {
    final r = _activeRange;
    return widget.items.where((p) {
      if (_mode != null && p.mode != _mode) return false;
      if (_collector != null && p.createdBy != _collector) return false;
      if (r == null) return true;
      final d = DateTime(p.createdAt.year, p.createdAt.month, p.createdAt.day);
      return !d.isBefore(r.start) && !d.isAfter(r.end);
    }).toList();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _range,
    );
    if (r != null) {
      setState(() {
        _range = r;
        _period = _Period.custom;
      });
    }
  }

  Future<Uint8List> _pdf(List<Payment> list) => ReportService.buildPdf(
    payments: list,
    period: _periodLabel,
    generatedBy: widget.actions.user.email,
    byCollector: _admin && _collector == null,
  );

  Future<void> _run(
    String key,
    Future<void> Function(List<Payment>) job, {
    String? done,
  }) async {
    final list = _filtered;
    if (list.isEmpty) {
      toast(
        context,
        'There are no entries in this period to export.',
        error: true,
      );
      return;
    }
    setState(() => _busy = key);
    try {
      await job(list);
      if (mounted && done != null) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, 'Export failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _downloadPdf() =>
      _run('pdf', (l) async => ReportService.downloadPdf(await _pdf(l)));
  void _sharePdf() => _run(
    'share',
    (l) async => ReportService.sharePdf(
      await _pdf(l),
      'Payment report ($_periodLabel): ${l.length} entries, '
      'total ${money(PaymentStats.from(l).total)}',
    ),
  );
  void _print() =>
      _run('print', (l) async => ReportService.printPdf(await _pdf(l)));
  void _csv() => _run('csv', ReportService.shareCsv);
  void _text() => _run('text', (l) => ReportService.shareText(l, _periodLabel));
  void _copy() => _run(
    'copy',
    (l) => Clipboard.setData(
      ClipboardData(text: ReportService.text(l, _periodLabel)),
    ),
    done: 'Report copied',
  );

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    final s = PaymentStats.from(list);

    return LayoutBuilder(
      builder: (context, c) {
        final pad = sidePad(c.maxWidth);
        return ListView(
          padding: EdgeInsets.fromLTRB(
            pad,
            c.maxWidth >= 900 ? 40 : 24,
            pad,
            120,
          ),
          children: [
            const PageHeader(
              'Reports',
              caption:
                  'Choose a period and payment mode, then export. '
                  'Every format lists number, name, phone, amount, mode '
                  'and date.',
            ),
            _filters(),
            const SizedBox(height: 16),
            FigureStrip([
              Figure(label: 'Total', value: money(s.total)),
              Figure(label: 'People', value: '${s.persons}'),
              Figure(label: 'Entries', value: '${s.entries}'),
              Figure(label: 'Average', value: money(s.average)),
            ]),
            if (_admin && _collector == null && list.isNotEmpty) ...[
              const SizedBox(height: 16),
              _byCollector(list, s.total),
            ],
            const SizedBox(height: 16),
            _exports(),
            const SizedBox(height: 16),
            Panel(
              title: 'Preview',
              trailing: Text(
                _periodLabel,
                style: AppType.sans(size: 13, color: AppColors.ink2),
              ),
              padding: EdgeInsets.zero,
              child: list.isEmpty
                  ? const EmptyState(
                      title: 'Nothing in this period',
                      message: 'Pick a longer period or another payment mode.',
                    )
                  : _Preview(list: list, total: s.total),
            ),
          ],
        );
      },
    );
  }

  Widget _filters() => Panel(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('Period'),
        Segmented<_Period>(
          value: _period,
          onChanged: (p) {
            if (p == _Period.custom) {
              _pickRange();
            } else {
              setState(() => _period = p);
            }
          },
          options: [
            (_Period.all, 'All time'),
            (_Period.today, 'Today'),
            (_Period.week, 'This week'),
            (_Period.month, 'This month'),
            (
              _Period.custom,
              _period == _Period.custom && _range != null
                  ? '${_d.format(_range!.start)} – ${_d.format(_range!.end)}'
                  : 'Choose dates…',
            ),
          ],
        ),
        const SizedBox(height: 18),
        const FieldLabel('Payment mode'),
        Segmented<String?>(
          value: _mode,
          onChanged: (m) => setState(() => _mode = m),
          options: [
            (null, 'All modes'),
            for (final m in AppConfig.paymentModes) (m, m),
          ],
        ),
        if (_admin) ...[
          const SizedBox(height: 18),
          const FieldLabel('Collector'),
          _collectorPicker(),
        ],
      ],
    ),
  );

  Widget _collectorPicker() {
    final all = _collectors.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return PopupMenuButton<String>(
      tooltip: 'Collector',
      position: PopupMenuPosition.under,
      onSelected: (v) => setState(() => _collector = v.isEmpty ? null : v),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: '',
          height: 40,
          child: Text('All collectors', style: AppType.sans()),
        ),
        for (final e in all)
          PopupMenuItem(
            value: e.key,
            height: 40,
            child: Text(e.value, style: AppType.sans()),
          ),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.lineStrong),
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _collector == null
                  ? 'All collectors'
                  : _collectors[_collector] ?? 'unknown',
              style: AppType.sans(size: 13, weight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.expand_more, size: 18, color: AppColors.ink2),
          ],
        ),
      ),
    );
  }

  /// Admin: totals per collector for the current period and mode.
  Widget _byCollector(List<Payment> list, double total) {
    final rows = <String, (String, double, int)>{};
    for (final p in list) {
      final cur =
          rows[p.createdBy] ??
          (p.createdByEmail.isEmpty ? 'unknown' : p.createdByEmail, 0.0, 0);
      rows[p.createdBy] = (cur.$1, cur.$2 + p.amount, cur.$3 + 1);
    }
    final sorted = rows.entries.toList()
      ..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    return Panel(
      title: 'By collector',
      trailing: Text(
        'Click a name for their own report',
        style: AppType.sans(size: 12.5, color: AppColors.muted),
      ),
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        children: [
          for (final e in sorted) ...[
            const Divider(),
            InkWell(
              onTap: () => setState(() => _collector = e.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Initials(e.value.$1, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        e.value.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.sans(weight: FontWeight.w600),
                      ),
                    ),
                    SizedBox(
                      width: 90,
                      child: Text(
                        '${e.value.$3} ${e.value.$3 == 1 ? 'entry' : 'entries'}',
                        textAlign: TextAlign.right,
                        style: AppType.sans(size: 13, color: AppColors.muted),
                      ),
                    ),
                    SizedBox(
                      width: 56,
                      child: Text(
                        total == 0
                            ? ''
                            : '${(e.value.$2 / total * 100).round()}%',
                        textAlign: TextAlign.right,
                        style: AppType.figures(
                          size: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 140,
                      child: Text(
                        money(e.value.$2),
                        textAlign: TextAlign.right,
                        style: AppType.figures(weight: FontWeight.w600),
                      ),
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

  Widget _spinnerOr(String key, Widget child, {Color color = Colors.white}) =>
      _busy == key
      ? SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        )
      : child;

  Widget _exports() => Panel(
    title: 'Export',
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton(
              onPressed: _busy == null ? _downloadPdf : null,
              child: _spinnerOr('pdf', const Text('Download PDF')),
            ),
            OutlinedButton(
              onPressed: _busy == null ? _sharePdf : null,
              child: _spinnerOr(
                'share',
                const Text('Share PDF'),
                color: AppColors.ink,
              ),
            ),
            OutlinedButton(
              onPressed: _busy == null ? _print : null,
              child: _spinnerOr(
                'print',
                const Text('Print'),
                color: AppColors.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(),
        _ExportRow(
          title: 'Spreadsheet (CSV)',
          sub: 'Opens in Excel, Numbers or Google Sheets',
          busy: _busy == 'csv',
          onTap: _busy == null ? _csv : null,
        ),
        const Divider(),
        _ExportRow(
          title: 'Share as text',
          sub: 'A plain summary for WhatsApp or SMS',
          busy: _busy == 'text',
          onTap: _busy == null ? _text : null,
        ),
        const Divider(),
        _ExportRow(
          title: 'Copy text',
          sub: 'The same summary, on your clipboard',
          busy: _busy == 'copy',
          onTap: _busy == null ? _copy : null,
        ),
      ],
    ),
  );
}

class _ExportRow extends StatelessWidget {
  final String title;
  final String sub;
  final bool busy;
  final VoidCallback? onTap;
  const _ExportRow({
    required this.title,
    required this.sub,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(Radii.sm),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppType.sans(weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: AppType.sans(size: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
          busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(
                  Icons.arrow_forward,
                  size: 18,
                  color: AppColors.muted,
                ),
        ],
      ),
    ),
  );
}

class _Preview extends StatelessWidget {
  final List<Payment> list;
  final double total;
  const _Preview({required this.list, required this.total});

  @override
  Widget build(BuildContext context) {
    final rows = [...list]..sort((a, b) => a.sn.compareTo(b.sn));
    const widths = [56.0, 200.0, 140.0, 140.0, 120.0, 130.0];
    Widget cell(int i, Widget child, {bool right = false}) => SizedBox(
      width: widths[i],
      child: Align(
        alignment: right ? Alignment.centerRight : Alignment.centerLeft,
        child: child,
      ),
    );
    Widget line(List<Widget> cells, {double h = 44, Color? bg}) => Container(
      height: h,
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(children: cells),
    );
    final body = AppType.sans(size: 13);
    final fig = AppType.figures(size: 13, weight: FontWeight.w400);
    final tableWidth = widths.reduce((a, b) => a + b) + 40;

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth > tableWidth ? c.maxWidth : tableWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: w,
            child: Column(
              children: [
                const Divider(),
                line(h: 36, bg: AppColors.sunken, [
                  cell(0, Text('NO.', style: AppType.eyebrow())),
                  cell(1, Text('NAME', style: AppType.eyebrow())),
                  cell(2, Text('PHONE', style: AppType.eyebrow())),
                  cell(3, Text('MODE', style: AppType.eyebrow())),
                  cell(4, Text('DATE', style: AppType.eyebrow())),
                  const Spacer(),
                  cell(
                    5,
                    Text('AMOUNT', style: AppType.eyebrow()),
                    right: true,
                  ),
                ]),
                for (final p in rows) ...[
                  const Divider(),
                  line([
                    cell(
                      0,
                      Text(
                        '${p.sn}',
                        style: fig.copyWith(color: AppColors.muted),
                      ),
                    ),
                    cell(
                      1,
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: body,
                      ),
                    ),
                    cell(2, Text(p.phone, style: fig)),
                    cell(3, ModeTag(p.mode)),
                    cell(4, Text(fmtDate(p.createdAt), style: fig)),
                    const Spacer(),
                    cell(
                      5,
                      Text(money(p.amount), style: AppType.figures(size: 13)),
                      right: true,
                    ),
                  ]),
                ],
                const Divider(),
                Container(
                  color: AppColors.sunken,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                  child: Row(
                    children: [
                      Text(
                        'Grand total',
                        style: AppType.serif(size: 22, height: 1),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: widths[5],
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              money(total),
                              textAlign: TextAlign.right,
                              style: AppType.figures(
                                size: 15,
                                weight: FontWeight.w700,
                                color: AppColors.accent,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const DoubleRule(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
