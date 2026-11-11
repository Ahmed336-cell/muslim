import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/quran.dart';
import '../theme.dart';
import 'star_pattern.dart';

/// Colours used by the alquran.cloud tajweed edition.
const tajweedColors = <String, Color>{
  'h': Color(0xFFA19C94),
  's': Color(0xFFA19C94),
  'l': Color(0xFFA19C94),
  'n': Color(0xFF537FFF),
  'p': Color(0xFF4050FF),
  'm': Color(0xFF000EBC),
  'o': Color(0xFF2144C1),
  'q': Color(0xFFDD0008),
  'c': Color(0xFFD500B7),
  'f': Color(0xFF9400A8),
  'w': Color(0xFF58B800),
  'i': Color(0xFF26BFFD),
  'a': Color(0xFF169777),
  'u': Color(0xFF169200),
  'd': Color(0xFFA19C94),
  'b': Color(0xFFA19C94),
  'g': Color(0xFFFF7E1E),
};

/// Spans for one ayah's text, coloured when [mushaf] is tajweed.
///
/// [overlineWord] is the word index that takes the sajda overline (Madinah).
List<InlineSpan> ayahSpans(
  String text,
  Mushaf mushaf, {
  GestureRecognizer? recognizer,
  Color? background,
  int? overlineWord,
  Color? overlineColor,
}) {
  text = stripSajdaMark(text);
  if (overlineWord == null) {
    final bg = background == null
        ? null
        : TextStyle(backgroundColor: background);
    if (mushaf != Mushaf.tajweed) {
      return [TextSpan(text: text, style: bg, recognizer: recognizer)];
    }
    return [
      for (final (run, rule) in tajweedRuns(text))
        TextSpan(
          text: run,
          style: rule == null
              ? bg
              : TextStyle(
                  color: tajweedColors[rule],
                  backgroundColor: background,
                ),
          recognizer: recognizer,
        ),
    ];
  }
  return _sajdaSpans(
    text,
    mushaf,
    target: overlineWord,
    recognizer: recognizer,
    background: background,
    overline: overlineColor ?? Palette.brass,
  );
}

List<InlineSpan> _sajdaSpans(
  String text,
  Mushaf mushaf, {
  required int target,
  GestureRecognizer? recognizer,
  Color? background,
  required Color overline,
}) {
  TextStyle styleFor(int word, {Color? color}) => TextStyle(
    color: color,
    backgroundColor: background,
    decoration: word == target ? TextDecoration.overline : TextDecoration.none,
    decorationColor: overline,
    decorationThickness: 1.6,
  );

  if (mushaf != Mushaf.tajweed) {
    final words = text.split(' ');
    return [
      for (final (i, w) in words.indexed)
        TextSpan(
          text: i < words.length - 1 ? '$w ' : w,
          style: styleFor(i),
          recognizer: recognizer,
        ),
    ];
  }

  final spans = <InlineSpan>[];
  var word = 0;
  var sawLetter = false;
  for (final (run, rule) in tajweedRuns(text)) {
    final color = rule == null ? null : tajweedColors[rule];
    final buf = StringBuffer();
    void flush() {
      if (buf.isEmpty) return;
      spans.add(
        TextSpan(
          text: buf.toString(),
          style: styleFor(word, color: color),
          recognizer: recognizer,
        ),
      );
      buf.clear();
    }

    for (final unit in run.runes) {
      if (unit == 0x20) {
        flush();
        spans.add(
          TextSpan(text: ' ', style: styleFor(-1), recognizer: recognizer),
        );
        if (sawLetter) {
          word++;
          sawLetter = false;
        }
      } else {
        if (unit >= 0x0621 && unit <= 0x064A) sawLetter = true;
        buf.writeCharCode(unit);
      }
    }
    flush();
  }
  return spans;
}

/// End-of-ayah rosette with the ayah number.
class AyahMarker extends StatelessWidget {
  const AyahMarker(
    this.number, {
    super.key,
    required this.size,
    this.color,
    this.numberColor,
  });

  final int number;
  final double size;
  final Color? color;
  final Color? numberColor;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? Palette.brass;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          StarMark(size: size, color: color, filled: false),
          Text(
            arabicDigits('$number'),
            textScaler: TextScaler.noScaling,
            style: Fonts.arabic(
              size * (number > 99 ? .3 : .38),
              color: numberColor ?? Palette.ink,
            ).copyWith(height: 1),
          ),
        ],
      ),
    );
  }
}

/// Madinah-style mihrab mark drawn after the ayah number. Same on every
/// script — mushaf fonts often lack ۩.
class SajdaMark extends StatelessWidget {
  const SajdaMark({super.key, required this.size, this.color});

  final double size;
  final Color? color;

  static Size box(double fontSize) => Size(fontSize * 0.55, fontSize * 0.95);

  @override
  Widget build(BuildContext context) {
    final box = SajdaMark.box(size);
    return SizedBox(
      width: box.width,
      height: box.height,
      child: CustomPaint(
        painter: _SajdaPainter(color ?? Palette.brass),
      ),
    );
  }
}

class _SajdaPainter extends CustomPainter {
  _SajdaPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final w = size.width;
    final h = size.height;
    // Pointed mihrab: arched top, straight sides — matches print mushafs.
    final path = Path()
      ..moveTo(w * 0.14, h)
      ..lineTo(w * 0.14, h * 0.40)
      ..cubicTo(w * 0.14, h * 0.18, w * 0.30, h * 0.05, w * 0.5, 0)
      ..cubicTo(w * 0.70, h * 0.05, w * 0.86, h * 0.18, w * 0.86, h * 0.40)
      ..lineTo(w * 0.86, h)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SajdaPainter old) => old.color != color;
}

/// Small legend for the tajweed colours.
class TajweedKey extends StatelessWidget {
  const TajweedKey({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final entries = [
      ('h', l.tjSilent),
      ('n', l.tjMadd),
      ('g', l.tjGhunnah),
      ('f', l.tjIkhfa),
      ('a', l.tjIdgham),
      ('i', l.tjIqlab),
      ('q', l.tjQalqalah),
    ];
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final (rule, label) in entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: tajweedColors[rule],
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(label, style: Fonts.body(12.5, color: Palette.inkSoft)),
            ],
          ),
      ],
    );
  }
}
