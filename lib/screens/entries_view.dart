import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../models/payment.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';

enum _Sort { snDesc, snAsc, amountDesc, amountAsc, name }

const _sortLabels = {
  _Sort.snAsc: 'No. 1 first',
  _Sort.snDesc: 'Newest number first',
  _Sort.amountDesc: 'Largest amount',
  _Sort.amountAsc: 'Smallest amount',
  _Sort.name: 'Name, A to Z',
};

/// One grid column. [grow] columns share any spare width.
class _Col {
  final String key;
  final String label;
  final double width;
  final bool right;
  final bool grow;
  const _Col(
    this.key,
    this.label,
    this.width, {
    this.right = false,
    this.grow = false,
  });
}

/// The row being typed into: a new entry, or an existing one being edited.
class _Draft {
  final Payment? original;
  final TextEditingController sn;
  final TextEditingController name;
  final TextEditingController phone;
  final TextEditingController amount;
  final TextEditingController note;
  String mode;
  DateTime date;
  Map<String, String> errors = {};
  bool saving = false;
  final focus = FocusNode();

  _Draft.blank(int nextSn)
    : original = null,
      sn = TextEditingController(text: '$nextSn'),
      name = TextEditingController(),
      phone = TextEditingController(),
      amount = TextEditingController(),
      note = TextEditingController(),
      mode = AppConfig.paymentModes.first,
      date = DateTime.now();

  _Draft.from(Payment p)
    : original = p,
      sn = TextEditingController(text: '${p.sn}'),
      name = TextEditingController(text: p.name),
      phone = TextEditingController(text: p.phone),
      amount = TextEditingController(
        text: p.amount == p.amount.roundToDouble()
            ? p.amount.toStringAsFixed(0)
            : p.amount.toString(),
      ),
      note = TextEditingController(text: p.note),
      mode = p.mode,
      date = p.createdAt;

  bool get isNew => original == null;

  void dispose() {
    for (final c in [sn, name, phone, amount, note]) {
      c.dispose();
    }
    focus.dispose();
  }
}

class EntriesView extends StatefulWidget {
  final List<Payment> items;
  final PaymentActions actions;
  const EntriesView({super.key, required this.items, required this.actions});

  @override
  State<EntriesView> createState() => _EntriesViewState();
}

class _EntriesViewState extends State<EntriesView> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  String? _mode;
  _Sort _sort = _Sort.snAsc;
  _Draft? _draft;

  static const _rowH = 46.0;
  static const _editH = 54.0;

  @override
  void initState() {
    super.initState();
    widget.actions.requests.addListener(_onRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRequest());
  }

  @override
  void dispose() {
    widget.actions.requests.removeListener(_onRequest);
    _draft?.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- requests

  void _onRequest() {
    final r = widget.actions.requests.value;
    if (r == null || !mounted) return;
    scheduleMicrotask(() => widget.actions.requests.value = null);
    final p = r.payment;
    if (p == null) {
      _openNew();
    } else {
      _openEdit(p);
    }
  }

  int get _nextSn => widget.items.isEmpty
      ? 1
      : widget.items.map((e) => e.sn).reduce((a, b) => a > b ? a : b) + 1;

  void _focusDraft() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _draft?.focus.requestFocus();
  });

  void _openNew({int? sn}) {
    if (!widget.actions.canAdd) return;
    if (_draft?.isNew == true) return _focusDraft();
    _draft?.dispose();
    setState(() => _draft = _Draft.blank(sn ?? _nextSn));
    _focusDraft();
    _scrollToEnd();
  }

  /// Bring the bottom of the grid (where new rows open) into view.
  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  });

  void _openEdit(Payment p) {
    if (!widget.actions.canModify(p)) return;
    if (_draft?.original?.id == p.id) return _focusDraft();
    _draft?.dispose();
    setState(() => _draft = _Draft.from(p));
    _focusDraft();
  }

  void _cancel() {
    _draft?.dispose();
    setState(() => _draft = null);
  }

  bool _validate(_Draft d) {
    final e = <String, String>{};
    final sn = int.tryParse(d.sn.text.trim());
    if (sn == null || sn <= 0) {
      e['sn'] = 'Enter a number';
    } else if (sn != d.original?.sn && widget.items.any((p) => p.sn == sn)) {
      e['sn'] = 'No. $sn is already used';
    }
    if (d.name.text.trim().isEmpty) e['name'] = 'Enter a name';
    final digits = d.phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      e['phone'] = 'Enter a phone number';
    } else if (digits.length < 7 || digits.length > 15) {
      e['phone'] = 'A phone number has 7 to 15 digits';
    }
    final amt = double.tryParse(d.amount.text.trim());
    if (amt == null || amt <= 0) e['amount'] = 'Enter an amount above 0';
    setState(() => d.errors = e);
    return e.isEmpty;
  }

  Future<void> _save() async {
    final d = _draft;
    if (d == null || d.saving || !_validate(d)) return;
    final user = widget.actions.user;
    final p = Payment(
      id: d.original?.id ?? '',
      sn: int.parse(d.sn.text.trim()),
      name: d.name.text.trim(),
      phone: d.phone.text.trim(),
      amount: double.parse(d.amount.text.trim()),
      mode: d.mode,
      note: d.note.text.trim(),
      createdAt: d.date,
      createdBy: d.original?.createdBy ?? user.uid,
      createdByEmail: d.original?.createdByEmail ?? user.email,
    );
    setState(() => d.saving = true);
    final ok = await widget.actions.save(p, isNew: d.isNew);
    if (!mounted || _draft != d) return;
    if (!ok) {
      setState(() => d.saving = false);
      return;
    }
    d.dispose();
    if (d.isNew) {
      // Keep going: open the next blank row, like a spreadsheet.
      final next = _nextSn > p.sn ? _nextSn : p.sn + 1;
      setState(() => _draft = _Draft.blank(next));
      _focusDraft();
      _scrollToEnd();
    } else {
      setState(() => _draft = null);
    }
  }

  Future<void> _pickDate(_Draft d) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: d.date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(
        () => d.date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          d.date.hour,
          d.date.minute,
        ),
      );
    }
  }

  // ------------------------------------------------------------------ data

  List<Payment> get _filtered {
    final q = _search.text.trim().toLowerCase();
    final list = widget.items.where((p) {
      if (_mode != null && p.mode != _mode) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.phone.contains(q) ||
          '${p.sn}' == q ||
          p.note.toLowerCase().contains(q);
    }).toList();
    switch (_sort) {
      case _Sort.snDesc:
        list.sort((a, b) => b.sn.compareTo(a.sn));
      case _Sort.snAsc:
        list.sort((a, b) => a.sn.compareTo(b.sn));
      case _Sort.amountDesc:
        list.sort((a, b) => b.amount.compareTo(a.amount));
      case _Sort.amountAsc:
        list.sort((a, b) => a.amount.compareTo(b.amount));
      case _Sort.name:
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
    }
    return list;
  }

  void _shareOne(Payment p) {
    SharePlus.instance.share(
      ShareParams(
        subject: 'Payment receipt No. ${p.sn}',
        text:
            '*${AppConfig.appName} — Payment receipt*\n'
            'No.: ${p.sn}\n'
            'Name: ${p.name}\n'
            'Phone: ${p.phone}\n'
            'Amount: ${money(p.amount)}\n'
            'Paid by: ${p.mode}\n'
            'Date: ${fmtDateTime(p.createdAt)}'
            '${p.note.isNotEmpty ? '\nNote: ${p.note}' : ''}',
      ),
    );
  }

  void _onMenu(String action, Payment p) {
    switch (action) {
      case 'edit':
        _openEdit(p);
      case 'delete':
        widget.actions.delete(p);
      case 'share':
        _shareOne(p);
      case 'copy':
        Clipboard.setData(ClipboardData(text: p.phone));
        toast(context, 'Phone number copied');
    }
  }

  Widget _menu(Payment p) {
    PopupMenuItem<String> item(String v, String label, {bool danger = false}) =>
        PopupMenuItem(
          value: v,
          height: 40,
          child: Text(
            label,
            style: AppType.sans(
              color: danger ? AppColors.danger : AppColors.ink,
            ),
          ),
        );
    return PopupMenuButton<String>(
      tooltip: 'Actions',
      icon: const Icon(Icons.more_horiz, color: AppColors.muted, size: 20),
      position: PopupMenuPosition.under,
      onSelected: (a) => _onMenu(a, p),
      itemBuilder: (_) => [
        if (widget.actions.canModify(p)) item('edit', 'Edit'),
        item('share', 'Share receipt'),
        item('copy', 'Copy phone number'),
        if (widget.actions.canModify(p)) ...[
          const PopupMenuDivider(),
          item('delete', 'Delete', danger: true),
        ],
      ],
    );
  }

  // ------------------------------------------------------------------- page

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    final total = list.fold<double>(0, (s, p) => s + p.amount);
    final filtering = _mode != null || _search.text.trim().isNotEmpty;

    return LayoutBuilder(
      builder: (context, c) {
        final pad = sidePad(c.maxWidth);
        return ListView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(
            pad,
            c.maxWidth >= 900 ? 40 : 24,
            pad,
            120,
          ),
          children: [
            PageHeader(
              'Entries',
              caption: widget.items.isEmpty
                  ? (widget.actions.canAdd
                        ? 'Type straight into the grid. Enter saves the row, '
                              'Esc cancels.'
                        : 'Entries from every user appear here.')
                  : filtering
                  ? '${list.length} of ${widget.items.length} shown'
                  : widget.actions.canAdd
                  ? '${widget.items.length} recorded · click a row to edit'
                  : '${widget.items.length} recorded · view only',
              trailing: c.maxWidth >= 600 && widget.actions.canAdd
                  ? FilledButton.icon(
                      onPressed: () => _openNew(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('New entry'),
                    )
                  : null,
            ),
            _toolbar(c.maxWidth >= 760),
            const SizedBox(height: 16),
            Card(
              clipBehavior: Clip.antiAlias,
              child: _grid(list, total, filtering),
            ),
          ],
        );
      },
    );
  }

  Widget _toolbar(bool wide) {
    final search = TextField(
      controller: _search,
      onChanged: (_) => setState(() {}),
      style: AppType.sans(),
      decoration: InputDecoration(
        hintText: 'Search name, phone or number',
        prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.muted),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => _search.clear()),
              ),
      ),
    );
    final sort = PopupMenuButton<_Sort>(
      tooltip: 'Sort',
      initialValue: _sort,
      position: PopupMenuPosition.under,
      onSelected: (s) => setState(() => _sort = s),
      itemBuilder: (_) => [
        for (final e in _sortLabels.entries)
          PopupMenuItem(
            value: e.key,
            height: 40,
            child: Text(e.value, style: AppType.sans()),
          ),
      ],
      child: Container(
        height: 44,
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
              'Sort  ',
              style: AppType.sans(size: 13, color: AppColors.muted),
            ),
            Text(
              _sortLabels[_sort]!,
              style: AppType.sans(size: 13, weight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more, size: 18, color: AppColors.ink2),
          ],
        ),
      ),
    );
    final modes = Segmented<String?>(
      value: _mode,
      onChanged: (m) => setState(() => _mode = m),
      options: [(null, 'All'), for (final m in AppConfig.paymentModes) (m, m)],
    );
    if (wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: search),
              const SizedBox(width: 10),
              sort,
            ],
          ),
          const SizedBox(height: 12),
          modes,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        search,
        const SizedBox(height: 10),
        Row(children: [Expanded(child: modes)]),
        const SizedBox(height: 10),
        Align(alignment: Alignment.centerLeft, child: sort),
      ],
    );
  }

  // ------------------------------------------------------------------- grid

  List<_Col> get _cols => [
    const _Col('sn', 'NO.', 60),
    const _Col('name', 'RECEIVED FROM', 180, grow: true),
    const _Col('phone', 'PHONE', 136),
    const _Col('amount', 'AMOUNT', 124, right: true),
    const _Col('mode', 'MODE', 152),
    const _Col('date', 'DATE', 130),
    const _Col('note', 'NOTE', 140, grow: true),
    if (widget.actions.user.isAdmin) const _Col('by', 'ADDED BY', 104),
    const _Col('act', '', 84),
  ];

  Widget _grid(List<Payment> list, double total, bool filtering) {
    final cols = _cols;
    final fixed = cols.fold<double>(0, (s, c) => s + c.width);
    final growCount = cols.where((c) => c.grow).length;
    final d = _draft;

    return LayoutBuilder(
      builder: (context, c) {
        final extra = c.maxWidth > fixed ? c.maxWidth - fixed : 0.0;
        double w(_Col col) => col.width + (col.grow ? extra / growCount : 0);
        final tableW = fixed + extra;

        Widget cell(
          _Col col,
          Widget child, {
          double? height,
          EdgeInsets? padding,
          Color? border,
        }) => Container(
          width: w(col),
          height: height,
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 12),
          alignment: col.right ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            border: col == cols.last
                ? null
                : Border(right: BorderSide(color: border ?? AppColors.line)),
          ),
          child: child,
        );

        final rows = <Widget>[
          // Header
          Container(
            color: AppColors.sunken,
            child: Row(
              children: [
                for (final col in cols)
                  cell(
                    col,
                    Text(
                      col.label,
                      style: AppType.eyebrow(),
                      textAlign: TextAlign.right,
                    ),
                    height: 38,
                  ),
              ],
            ),
          ),
          const Divider(),
        ];

        for (final p in list) {
          if (d != null && d.original?.id == p.id) {
            rows.addAll(_editorRow(d, cols, w));
            continue;
          }
          final canEdit = widget.actions.canModify(p);
          rows.add(
            InkWell(
              onTap: canEdit ? () => _openEdit(p) : null,
              mouseCursor: canEdit
                  ? SystemMouseCursors.text
                  : SystemMouseCursors.basic,
              child: Row(
                children: [
                  for (final col in cols)
                    cell(col, _display(col, p), height: _rowH),
                ],
              ),
            ),
          );
          rows.add(const Divider());
        }

        // New rows are typed in at the bottom, like the next line in a sheet.
        if (d != null && d.isNew) {
          rows.addAll(_editorRow(d, cols, w));
        }

        if (list.isEmpty && d == null) {
          rows.add(
            SizedBox(
              width: tableW,
              child: EmptyState(
                title: widget.items.isEmpty ? 'No entries yet' : 'No matches',
                message: widget.items.isEmpty
                    ? (widget.actions.canAdd
                          ? 'Add a row and type the first payment straight '
                                'into the grid.'
                          : 'Nothing has been recorded yet.')
                    : 'Nothing matches this search and mode.',
                action: widget.items.isEmpty
                    ? !widget.actions.canAdd
                          ? null
                          : FilledButton(
                              onPressed: () => _openNew(),
                              child: const Text('Add the first row'),
                            )
                    : OutlinedButton(
                        onPressed: () => setState(() {
                          _search.clear();
                          _mode = null;
                        }),
                        child: const Text('Clear filters'),
                      ),
              ),
            ),
          );
          rows.add(const Divider());
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableW,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows,
                ),
              ),
            ),
            _footer(
              list.length,
              total,
              showAdd: widget.actions.canAdd && d?.isNew != true,
              editing: d != null,
            ),
          ],
        );
      },
    );
  }

  Widget _display(_Col col, Payment p) {
    final muted = AppType.figures(
      size: 13,
      weight: FontWeight.w400,
      color: AppColors.ink2,
    );
    return switch (col.key) {
      'sn' => Text(
        '${p.sn}',
        style: AppType.figures(size: 13, color: AppColors.muted),
      ),
      'name' => Text(
        p.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.sans(weight: FontWeight.w600),
      ),
      'phone' => Text(p.phone, style: muted),
      'amount' => Text(
        money(p.amount),
        style: AppType.figures(weight: FontWeight.w600),
      ),
      'mode' => ModeTag(p.mode),
      'date' => Text(fmtDate(p.createdAt), style: muted),
      'note' => Text(
        p.note,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.sans(size: 13, color: AppColors.muted),
      ),
      'by' => Text(
        p.createdByEmail.split('@').first,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.sans(size: 13, color: AppColors.muted),
      ),
      _ => Align(alignment: Alignment.centerRight, child: _menu(p)),
    };
  }

  InputDecoration _cellDeco(String key, _Draft d, {String? hint}) {
    final err = d.errors.containsKey(key);
    OutlineInputBorder b(Color c, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radii.sm),
      borderSide: BorderSide(color: c, width: width),
    );
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: AppType.sans(size: 13, color: AppColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      border: b(err ? AppColors.danger : AppColors.lineStrong),
      enabledBorder: b(err ? AppColors.danger : AppColors.lineStrong),
      focusedBorder: b(err ? AppColors.danger : AppColors.accent, 1.5),
    );
  }

  List<Widget> _editorRow(_Draft d, List<_Col> cols, double Function(_Col) w) {
    TextField field(
      String key,
      TextEditingController ctl, {
      String? hint,
      TextInputType? type,
      List<TextInputFormatter>? fmt,
      TextAlign align = TextAlign.start,
      TextStyle? style,
      FocusNode? focus,
    }) => TextField(
      controller: ctl,
      focusNode: focus,
      keyboardType: type,
      inputFormatters: fmt,
      textAlign: align,
      enabled: !d.saving,
      style: style ?? AppType.sans(size: 13.5),
      textCapitalization: key == 'name'
          ? TextCapitalization.words
          : TextCapitalization.none,
      decoration: _cellDeco(key, d, hint: hint),
      onChanged: (_) {
        if (d.errors.containsKey(key)) {
          setState(() => d.errors.remove(key));
        }
      },
      onSubmitted: (_) => _save(),
    );

    Widget edit(_Col col) => switch (col.key) {
      'sn' => field(
        'sn',
        d.sn,
        type: TextInputType.number,
        fmt: [FilteringTextInputFormatter.digitsOnly],
        style: AppType.figures(size: 13.5),
      ),
      'name' => field('name', d.name, hint: 'Full name', focus: d.focus),
      'phone' => field(
        'phone',
        d.phone,
        hint: 'Phone',
        type: TextInputType.phone,
        fmt: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-]')),
          LengthLimitingTextInputFormatter(16),
        ],
        style: AppType.figures(size: 13.5, weight: FontWeight.w400),
      ),
      'amount' => field(
        'amount',
        d.amount,
        hint: '0.00',
        type: const TextInputType.numberWithOptions(decimal: true),
        fmt: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
        align: TextAlign.right,
        style: AppType.figures(size: 13.5, weight: FontWeight.w600),
      ),
      'mode' => _modePicker(d),
      'date' => _datePicker(d),
      'note' => field('note', d.note, hint: 'Optional'),
      'by' => Text(
        d.isNew ? 'you' : d.original!.createdByEmail.split('@').first,
        style: AppType.sans(size: 13, color: AppColors.muted),
      ),
      _ =>
        d.saving
            ? const Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton.filled(
                    tooltip: 'Save (Enter)',
                    onPressed: _save,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(32, 32),
                      fixedSize: const Size(32, 32),
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.check, size: 18),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Cancel (Esc)',
                    onPressed: _cancel,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(32, 32),
                      fixedSize: const Size(32, 32),
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
    };

    final row = CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: FocusTraversalGroup(
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.accentSoft,
            border: Border(left: BorderSide(color: AppColors.accent, width: 3)),
          ),
          child: Row(
            children: [
              for (final col in cols)
                Container(
                  width: col == cols.first ? w(col) - 3 : w(col),
                  height: _editH,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: col.right
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: edit(col),
                ),
            ],
          ),
        ),
      ),
    );

    return [
      row,
      if (d.errors.isNotEmpty)
        Container(
          color: AppColors.dangerSoft,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Text(
            d.errors.values.join('  ·  '),
            style: AppType.sans(size: 12.5, color: AppColors.danger),
          ),
        ),
      const Divider(),
    ];
  }

  Widget _modePicker(_Draft d) => Container(
    height: 38,
    padding: const EdgeInsets.only(left: 10, right: 4),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.lineStrong),
      borderRadius: BorderRadius.circular(Radii.sm),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: d.mode,
        isExpanded: true,
        borderRadius: BorderRadius.circular(Radii.md),
        dropdownColor: AppColors.surface,
        icon: const Icon(Icons.expand_more, size: 18),
        focusColor: Colors.transparent,
        items: [
          for (final m in AppConfig.paymentModes)
            DropdownMenuItem(value: m, child: ModeTag(m)),
        ],
        onChanged: d.saving
            ? null
            : (m) => setState(() => d.mode = m ?? d.mode),
      ),
    ),
  );

  Widget _datePicker(_Draft d) => InkWell(
    onTap: d.saving ? null : () => _pickDate(d),
    borderRadius: BorderRadius.circular(Radii.sm),
    child: Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.lineStrong),
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              fmtDate(d.date),
              style: AppType.figures(size: 13, weight: FontWeight.w400),
            ),
          ),
          const Icon(
            Icons.calendar_today_outlined,
            size: 14,
            color: AppColors.muted,
          ),
        ],
      ),
    ),
  );

  Widget _footer(
    int count,
    double total, {
    required bool showAdd,
    required bool editing,
  }) => Container(
    color: AppColors.sunken,
    padding: const EdgeInsets.fromLTRB(8, 10, 12, 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (showAdd)
          TextButton.icon(
            onPressed: () => _openNew(),
            icon: const Icon(Icons.add, size: 18, color: AppColors.accent),
            label: Text(
              'Add row',
              style: AppType.sans(
                weight: FontWeight.w600,
                color: AppColors.accent,
              ),
            ),
          )
        else if (editing)
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 4),
            child: Text(
              'Enter saves the row · Esc cancels',
              style: AppType.sans(size: 12.5, color: AppColors.muted),
            ),
          ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(bottom: 4, right: 20),
          child: Text(
            '$count ${count == 1 ? 'entry' : 'entries'}'
            '${_mode == null ? '' : ' · $_mode'}',
            style: AppType.sans(size: 13, color: AppColors.ink2),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('TOTAL', style: AppType.eyebrow()),
            const SizedBox(height: 4),
            Text(
              money(total),
              maxLines: 1,
              softWrap: false,
              style: AppType.figures(
                size: 17,
                weight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 6),
            const SizedBox(width: 120, child: DoubleRule()),
          ],
        ),
      ],
    ),
  );
}
