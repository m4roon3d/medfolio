import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

const kMaxW = 1240.0;

/// Centers content with a max width and side gutters.
class Wrap1240 extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const Wrap1240({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 28, 20, 28)});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kMaxW),
          child: Padding(padding: padding, child: child),
        ),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color bg, fg;
  const Pill(this.text, {super.key, required this.bg, required this.fg});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13)),
      );
}

IconData categoryIcon(String c) => switch (c) {
      'Blood tests' => Icons.bloodtype_outlined,
      'Urine & stool' => Icons.science_outlined,
      'Imaging' => Icons.settings_overscan,
      'Heart' => Icons.favorite_border,
      'Pathology & biopsy' => Icons.biotech_outlined,
      'Endoscopy' => Icons.videocam_outlined,
      'Lung & sleep' => Icons.air,
      'Eye & ENT' => Icons.visibility_outlined,
      'Genetic' => Icons.hub_outlined,
      'Doctor notes' => Icons.description_outlined,
      _ => Icons.folder_outlined,
    };

/// Small outlined pill with the record's category and its icon.
class CategoryPill extends StatelessWidget {
  final String category;
  const CategoryPill(this.category, {super.key});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: b.line, width: 1.5),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(categoryIcon(category), size: 14, color: b.mute),
        const SizedBox(width: 4),
        Text(category, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: b.mute)),
      ]),
    );
  }
}

class StatusChip extends StatelessWidget {
  final Status st;
  const StatusChip(this.st, {super.key});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return st.isOut
        ? Pill(st.label, bg: b.pink, fg: b.bad)
        : st == Status.ok
            ? Pill(st.label, bg: b.field.withValues(alpha: .2), fg: b.ok)
            : Pill(st.label, bg: b.soft, fg: b.mute);
  }
}

class TrendChip extends StatelessWidget {
  final Trend t;
  const TrendChip(this.t, {super.key});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return switch (t) {
      Trend.worse => Pill(t.label, bg: b.pink, fg: b.bad),
      Trend.better => Pill(t.label, bg: b.field.withValues(alpha: .2), fg: b.ok),
      _ => Pill(t.label, bg: b.soft, fg: b.mute),
    };
  }
}

/// Bordered card used across the app.
class BCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const BCard({super.key, required this.child, this.color, this.padding = const EdgeInsets.all(16), this.onTap});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final r = BorderRadius.circular(16);
    return Material(
      color: color ?? b.card,
      shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide(color: b.line, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class SectionHead extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget? action;
  const SectionHead(this.title, {super.key, this.sub, this.action});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 16,
          runSpacing: 12,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.tt.headlineMedium),
                if (sub != null) ...[
                  const SizedBox(height: 6),
                  Text(sub!, style: TextStyle(color: context.bw.mute, fontSize: 16)),
                ],
              ]),
            ),
            if (action != null) action!,
          ],
        ),
      );
}

class EmptyState extends StatelessWidget {
  final String title, body;
  final Widget? action;
  const EmptyState({super.key, required this.title, required this.body, this.action});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.bw.line, width: 2),
        ),
        child: Column(children: [
          Text(title, style: context.tt.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(body, style: TextStyle(color: context.bw.mute), textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

// ---------- range bar ----------
class RangeBar extends StatelessWidget {
  final Marker m;
  const RangeBar(this.m, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 36,
        width: double.infinity,
        child: CustomPaint(painter: _RangePainter(m, context.bw, context.cs.onSurface, context.cs.surface)),
      );
}

class _RangePainter extends CustomPainter {
  final Marker m;
  final Bw b;
  final Color ink, bg;
  _RangePainter(this.m, this.b, this.ink, this.bg);

  @override
  void paint(Canvas c, Size s) {
    final pts = m.pts.length > 4 ? m.pts.sublist(m.pts.length - 4) : m.pts;
    final vs = pts.map((p) => p.v).toList();
    var a = [...vs, if (m.lo != null) m.lo!, if (m.hi != null) m.hi!].reduce(math.min);
    var z = [...vs, if (m.lo != null) m.lo!, if (m.hi != null) m.hi!].reduce(math.max);
    if (a == z) {
      a -= 1;
      z += 1;
    }
    final pad = (z - a) * .12;
    a -= pad;
    z += pad;
    double x(double v) => ((v - a) / (z - a)).clamp(0.0, 1.0) * (s.width - 14) + 7;
    const y = 13.0;
    final track = RRect.fromLTRBR(0, y - 3, s.width, y + 3, const Radius.circular(3));
    c.drawRRect(track, Paint()..color = b.pink);
    final nl = m.lo != null ? x(m.lo!) : 0.0, nh = m.hi != null ? x(m.hi!) : s.width;
    c.drawRRect(RRect.fromLTRBR(nl, y - 5, math.max(nh, nl + 2), y + 5, const Radius.circular(5)),
        Paint()..color = b.field);
    for (var i = 0; i < pts.length; i++) {
      final last = i == pts.length - 1;
      final o = Offset(x(pts[i].v), y);
      c.drawCircle(o, 7, Paint()..color = last ? ink : bg);
      c.drawCircle(
          o,
          6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = ink);
    }
    void label(double v) {
      final tp = TextPainter(
        text: TextSpan(text: fmtNum(v), style: TextStyle(color: b.mute, fontSize: 11)),
        textDirection: TextDirection.ltr,
      )..layout();
      final px = (x(v) - tp.width / 2).clamp(0.0, math.max(0.0, s.width - tp.width));
      tp.paint(c, Offset(px.toDouble(), y + 9));
    }

    if (m.lo != null) label(m.lo!);
    if (m.hi != null) label(m.hi!);
  }

  @override
  bool shouldRepaint(covariant _RangePainter o) => o.m != m || o.b != b;
}

// ---------- sparkline ----------
class Sparkline extends StatelessWidget {
  final Marker m;
  final double width, height;
  const Sparkline(this.m, {super.key, this.width = 86, this.height = 26});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    if (m.pts.length < 2) return Text('—', style: TextStyle(color: b.mute));
    final col = m.trend == Trend.worse
        ? b.bad
        : m.trend == Trend.better
            ? b.ok
            : b.mute;
    return SizedBox(width: width, height: height, child: CustomPaint(painter: _SparkPainter(m.pts, col)));
  }
}

class _SparkPainter extends CustomPainter {
  final List<Point> pts;
  final Color col;
  _SparkPainter(this.pts, this.col);
  @override
  void paint(Canvas c, Size s) {
    final vs = pts.map((p) => p.v).toList();
    final a = vs.reduce(math.min), z = vs.reduce(math.max);
    final r = (z - a) == 0 ? 1.0 : z - a;
    final os = [
      for (var i = 0; i < pts.length; i++)
        Offset(4 + i * (s.width - 8) / (pts.length - 1), s.height - 4 - (pts[i].v - a) / r * (s.height - 8))
    ];
    final path = Path()..moveTo(os.first.dx, os.first.dy);
    for (final o in os.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    c.drawPath(
        path,
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < os.length; i++) {
      c.drawCircle(os[i], i == os.length - 1 ? 3.5 : 2.5, Paint()..color = col);
    }
  }

  @override
  bool shouldRepaint(covariant _SparkPainter o) => o.pts != pts || o.col != col;
}

// ---------- trend chart ----------
class TrendChart extends StatelessWidget {
  final Marker m;
  const TrendChart(this.m, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 250,
        width: double.infinity,
        child: CustomPaint(painter: _TrendPainter(m, context.bw, context.cs.onSurface, context.cs.surface)),
      );
}

class _TrendPainter extends CustomPainter {
  final Marker m;
  final Bw b;
  final Color ink, bg;
  _TrendPainter(this.m, this.b, this.ink, this.bg);

  TextPainter _tp(String t, double size, Color col, {FontWeight w = FontWeight.w500}) => TextPainter(
        text: TextSpan(text: t, style: TextStyle(color: col, fontSize: size, fontWeight: w)),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void paint(Canvas c, Size s) {
    const pl = 46.0, pr = 16.0, pt = 18.0, pb = 34.0;
    final p = m.pts;
    if (p.isEmpty) return;
    final vs = p.map((e) => e.v).toList();
    var a = [...vs, if (m.lo != null) m.lo!].reduce(math.min);
    var z = [...vs, if (m.hi != null) m.hi!].reduce(math.max);
    if (m.lo == null && m.hi != null) a = math.min(a, m.hi! * .6);
    if (m.hi == null && m.lo != null) z = math.max(z, m.lo! * 1.3);
    if (a == z) {
      a -= 1;
      z += 1;
    }
    final pad = (z - a) * .12;
    a -= pad;
    z += pad;
    if (a < 0 && vs.reduce(math.min) >= 0) a = 0;
    double y(double v) => pt + (1 - (v - a) / (z - a)) * (s.height - pt - pb);
    double x(int i) => p.length == 1 ? (s.width + pl - pr) / 2 : pl + i * (s.width - pl - pr) / (p.length - 1);

    final plot = Rect.fromLTRB(pl, pt, s.width - pr, s.height - pb);
    c.drawRect(plot, Paint()..color = b.pink.withValues(alpha: .6));
    final yl = m.lo != null ? y(m.lo!) : plot.bottom, yh = m.hi != null ? y(m.hi!) : plot.top;
    final band = Rect.fromLTRB(pl, math.max(math.min(yh, yl), plot.top), s.width - pr, math.min(math.max(yh, yl), plot.bottom));
    c.drawRect(band, Paint()..color = b.field.withValues(alpha: .4));
    final nr = _tp('Normal range', 12, ink.withValues(alpha: .75));
    nr.paint(c, Offset(s.width - pr - nr.width - 4, band.top + 4));
    for (final t in [a + (z - a) * .1, a + (z - a) * .5, a + (z - a) * .9]) {
      final tp = _tp(fmtNum(t), 11, b.mute);
      tp.paint(c, Offset(pl - 6 - tp.width, y(t) - tp.height / 2));
    }
    if (p.length > 1) {
      final path = Path()..moveTo(x(0), y(p[0].v));
      for (var i = 1; i < p.length; i++) {
        path.lineTo(x(i), y(p[i].v));
      }
      c.drawPath(
          path,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeJoin = StrokeJoin.round);
    }
    for (var i = 0; i < p.length; i++) {
      final st = statusOf(p[i].v, m.lo, m.hi);
      final o = Offset(x(i), y(p[i].v));
      c.drawCircle(o, 8.5, Paint()..color = bg);
      c.drawCircle(o, 7, Paint()..color = st == Status.ok ? b.ok : b.bad);
      final v = _tp(p[i].display, 14, ink, w: FontWeight.w800);
      final d = _tp(shortDate(p[i].date), 12, b.mute);
      double ax(double w) {
        if (p.length > 1 && i == 0) return o.dx - 4;
        if (p.length > 1 && i == p.length - 1) return o.dx - w + 4;
        return o.dx - w / 2;
      }

      final vy = o.dy - 12 - v.height < pt ? o.dy + 12 : o.dy - 12 - v.height;
      v.paint(c, Offset(ax(v.width).clamp(0.0, math.max(0.0, s.width - v.width)), vy));
      d.paint(c, Offset(ax(d.width).clamp(0.0, math.max(0.0, s.width - d.width)), s.height - 22));
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter o) => o.m != m || o.b != b;
}

// ---------- tiny markdown ----------
/// Renders the small subset of Markdown the AI uses: headings, bullets, bold.
class Md extends StatelessWidget {
  final String text;
  final Color? color;
  const Md(this.text, {super.key, this.color});

  List<InlineSpan> _inline(String s, TextStyle base) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*');
    var i = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > i) spans.add(TextSpan(text: s.substring(i, m.start)));
      spans.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w800)));
      i = m.end;
    }
    if (i < s.length) spans.add(TextSpan(text: s.substring(i)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontSize: 16, height: 1.5, color: color ?? context.cs.onSurface);
    final out = <Widget>[];
    for (final raw in text.split('\n')) {
      final l = raw.trimRight();
      if (l.trim().isEmpty) {
        out.add(const SizedBox(height: 6));
        continue;
      }
      final h = RegExp(r'^#{1,4}\s+(.*)').firstMatch(l);
      final bl = RegExp(r'^\s*(?:[-*•]|\d+[.)])\s+(.*)').firstMatch(l);
      if (h != null) {
        out.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Text(h.group(1)!.replaceAll('**', ''),
              style: base.copyWith(fontWeight: FontWeight.w800, fontSize: 17)),
        ));
      } else if (bl != null) {
        out.add(Padding(
          padding: const EdgeInsets.only(left: 4, top: 2, bottom: 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('•  ', style: base.copyWith(fontWeight: FontWeight.w800)),
            Expanded(child: Text.rich(TextSpan(style: base, children: _inline(bl.group(1)!, base)))),
          ]),
        ));
      } else {
        out.add(Text.rich(TextSpan(style: base, children: _inline(l, base))));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: out);
  }
}

class Bullets extends StatelessWidget {
  final String title;
  final List<String> items;
  const Bullets(this.title, this.items, {super.key});
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: title.isEmpty ? 0 : 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title.isNotEmpty) ...[Text(title, style: context.tt.titleMedium), const SizedBox(height: 4)],
        ...items.map((s) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('•  ', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Expanded(child: Text(s, style: const TextStyle(fontSize: 16, height: 1.45))),
              ]),
            )),
      ]),
    );
  }
}

List<String> strList(dynamic v) => v is List ? v.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : [];

class Spinner extends StatelessWidget {
  final String text;
  const Spinner(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 3)),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600))),
      ]);
}

class ErrorText extends StatelessWidget {
  final String text;
  const ErrorText(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: context.bw.bad, fontWeight: FontWeight.w600));
}
