import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../core/theme.dart';

/// The PayAt wordmark: serif name with a small ledger mark.
class Wordmark extends StatelessWidget {
  final double size;
  final Color color;
  const Wordmark({super.key, this.size = 24, this.color = AppColors.ink});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      _LedgerMark(size: size * 0.8, color: color),
      SizedBox(width: size * 0.35),
      Text(
        AppConfig.appName,
        style: AppType.serif(size: size, color: color, height: 1),
      ),
    ],
  );
}

/// Three ruled lines with a tick: a small ledger page.
class _LedgerMark extends StatelessWidget {
  final double size;
  final Color color;
  const _LedgerMark({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _LedgerPainter(color)),
  );
}

class _LedgerPainter extends CustomPainter {
  final Color color;
  _LedgerPainter(this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final frame = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.08;
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, s.width, s.height).deflate(s.width * 0.04),
      Radius.circular(s.width * 0.14),
    );
    canvas.drawRRect(r, frame);
    final rule = Paint()
      ..color = color
      ..strokeWidth = s.width * 0.07;
    for (final y in [0.36, 0.54, 0.72]) {
      canvas.drawLine(
        Offset(s.width * 0.24, s.height * y),
        Offset(s.width * (y == 0.72 ? 0.52 : 0.76), s.height * y),
        rule,
      );
    }
    canvas.drawCircle(
      Offset(s.width * 0.72, s.height * 0.72),
      s.width * 0.07,
      Paint()..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(_LedgerPainter old) => old.color != color;
}

/// Page title (serif) with an optional one-line caption and trailing action.
class PageHeader extends StatelessWidget {
  final String title;
  final String? caption;
  final Widget? trailing;
  const PageHeader(this.title, {super.key, this.caption, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppType.serif(size: 34)),
              if (caption != null) ...[
                const SizedBox(height: 6),
                Text(
                  caption!,
                  style: AppType.sans(color: AppColors.ink2, height: 1.4),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A bordered panel with an optional small heading row.
class Panel extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  const Panel({
    super.key,
    this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 4, 20, 20),
  });

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
            child: SizedBox(
              height: 32,
              child: Row(
                children: [
                  Expanded(
                    child: Text(title!.toUpperCase(), style: AppType.eyebrow()),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ),
        Padding(padding: padding, child: child),
      ],
    ),
  );
}

/// A labelled figure: small uppercase label, then the number.
class Figure extends StatelessWidget {
  final String label;
  final String value;
  final String? note;
  final bool hero;
  const Figure({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.hero = false,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label.toUpperCase(), style: AppType.eyebrow()),
      SizedBox(height: hero ? 10 : 6),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: hero
              ? AppType.serif(size: 52, height: 1)
              : AppType.figures(size: 22, weight: FontWeight.w500),
        ),
      ),
      if (note != null) ...[
        SizedBox(height: hero ? 10 : 4),
        Text(
          note!,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.sans(size: 13, color: AppColors.muted),
        ),
      ],
    ],
  );
}

/// A row of figures separated by thin vertical rules. Wraps to a 2-col grid
/// on narrow screens.
class FigureStrip extends StatelessWidget {
  final List<Figure> figures;
  const FigureStrip(this.figures, {super.key});

  @override
  Widget build(BuildContext context) => Card(
    child: LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 640 ? figures.length : 2;
        final rows = <Widget>[];
        for (var i = 0; i < figures.length; i += cols) {
          final slice = figures.sublist(i, (i + cols).clamp(0, figures.length));
          if (rows.isNotEmpty) rows.add(const Divider());
          // No IntrinsicHeight here: measuring text twice can disagree by a
          // pixel and trigger an overflow. Cells hold the same kind of
          // content, so their natural heights already match.
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = 0; j < cols; j++)
                  Expanded(
                    child: Container(
                      decoration: j == 0
                          ? null
                          : const BoxDecoration(
                              border: Border(
                                left: BorderSide(color: AppColors.line),
                              ),
                            ),
                      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
                      child: j < slice.length ? slice[j] : const SizedBox(),
                    ),
                  ),
              ],
            ),
          );
        }
        return Column(children: rows);
      },
    ),
  );
}

/// Payment mode: a small coloured dot and the name.
class ModeTag extends StatelessWidget {
  final String mode;
  final double size;
  const ModeTag(this.mode, {super.key, this.size = 13});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: AppColors.forMode(mode),
          shape: BoxShape.circle,
        ),
      ),
      const SizedBox(width: 7),
      Flexible(
        child: Text(
          mode,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.sans(size: size, color: AppColors.ink2),
        ),
      ),
    ],
  );
}

/// Neutral initials, ink on paper.
class Initials extends StatelessWidget {
  final String name;
  final double size;
  const Initials(this.name, {super.key, this.size = 34});

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final text = parts.isEmpty || parts.first.isEmpty
        ? '?'
        : (parts.first[0] + (parts.length > 1 ? parts.last[0] : ''))
              .toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.paper,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.line),
      ),
      child: Text(
        text,
        style: AppType.sans(
          size: size * 0.36,
          weight: FontWeight.w600,
          color: AppColors.ink2,
        ),
      ),
    );
  }
}

/// Plain empty state: a serif line and one sentence.
class EmptyState extends StatelessWidget {
  final String title;
  final String message;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppType.serif(size: 26),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: AppType.sans(color: AppColors.ink2, height: 1.45),
          ),
        ),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ],
    ),
  );
}

/// Label shown above an input.
class FieldLabel extends StatelessWidget {
  final String text;
  final String? hint;
  const FieldLabel(this.text, {super.key, this.hint});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Text(text, style: AppType.sans(size: 13, weight: FontWeight.w600)),
        if (hint != null) ...[
          const SizedBox(width: 6),
          Text(hint!, style: AppType.sans(size: 13, color: AppColors.muted)),
        ],
      ],
    ),
  );
}

/// A row of options in one bordered strip. Scrolls sideways if it must.
class Segmented<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const Segmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.sunken,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (v, label) in options)
            _Segment(
              label: label,
              selected: v == value,
              onTap: () => onChanged(v),
            ),
        ],
      ),
    ),
  );
}

class _Segment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.surface : Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.sm),
      side: BorderSide(color: selected ? AppColors.line : Colors.transparent),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(Radii.sm),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(
          label,
          style: AppType.sans(
            size: 13,
            weight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppColors.ink : AppColors.ink2,
          ),
        ),
      ),
    ),
  );
}

/// A thin inline message: notice (amber) or error (red).
class InlineNotice extends StatelessWidget {
  final String text;
  final bool error;
  const InlineNotice(this.text, {super.key, this.error = false});

  @override
  Widget build(BuildContext context) {
    final fg = error ? AppColors.danger : AppColors.notice;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: error ? AppColors.dangerSoft : AppColors.noticeSoft,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border(left: BorderSide(color: fg, width: 3)),
      ),
      child: Text(text, style: AppType.sans(size: 13, color: fg, height: 1.4)),
    );
  }
}

/// Two thin rules close together: the ledger mark above a total.
class DoubleRule extends StatelessWidget {
  const DoubleRule({super.key});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(height: 1, color: AppColors.ink),
      const SizedBox(height: 2),
      Container(height: 1, color: AppColors.ink),
    ],
  );
}

/// Horizontal page padding for a content area [width] wide: 16 on phones,
/// 32 on wide screens, and centred at 1120 max on very wide ones.
double sidePad(double width) {
  if (width < 600) return 16;
  const maxContent = 1120.0;
  final centred = (width - maxContent) / 2;
  return centred > 32 ? centred : 32;
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? AppColors.danger : AppColors.ink,
        width: MediaQuery.sizeOf(context).width > 600 ? 420 : null,
      ),
    );
}
