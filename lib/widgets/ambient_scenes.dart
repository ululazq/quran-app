import 'dart:math';

import 'package:flutter/material.dart';

typedef AmbientScene = void Function(Canvas canvas, Size size, double t);

/// Painted scenes for the sounds that have no video. [t] runs from 0 to 1 and
/// every motion repeats a whole number of times, so the loop has no jump.
const Map<String, AmbientScene> ambientScenes = {
  'river': _river,
  'waterfall': _waterfall,
  'tent': _tent,
  'pond': _pond,
  'noise': _noise,
};

/// Stable pseudo-random value in 0..1.
double _rand(int i, [int salt = 0]) {
  final v = sin(i * 127.1 + salt * 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

void _sky(Canvas canvas, Size size, List<Color> colors) {
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(rect),
  );
}

void _glow(Canvas canvas, Offset center, double radius, Color color) {
  final rect = Rect.fromCircle(center: center, radius: radius);
  canvas.drawRect(
    rect,
    Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(rect),
  );
}

void _hills(Canvas canvas, Size size, double top, double height, int salt, Color color) {
  final path = Path()..moveTo(0, size.height);
  for (var i = 0; i <= 48; i++) {
    final x = i / 48;
    final y = sin(x * 5 + salt) * 0.5 + sin(x * 11 + salt * 2.3) * 0.25;
    path.lineTo(x * size.width, size.height * (top - height * y));
  }
  path
    ..lineTo(size.width, size.height)
    ..close();
  canvas.drawPath(path, Paint()..color = color);
}

/// Pine silhouettes standing on a line.
void _pines(Canvas canvas, Size size, double base, double height, int count, int salt, Color color) {
  final path = Path();
  for (var i = 0; i < count; i++) {
    final x = (i + _rand(i, salt)) / count * size.width;
    final h = size.height * height * (0.6 + _rand(i, salt + 1) * 0.6);
    final y = size.height * base + _rand(i, salt + 2) * size.height * 0.015;
    for (var tier = 0; tier < 3; tier++) {
      final top = y - h + h * 0.24 * tier;
      final half = h * (0.1 + 0.05 * tier);
      path
        ..moveTo(x, top)
        ..lineTo(x + half, top + h * 0.45)
        ..lineTo(x - half, top + h * 0.45)
        ..close();
    }
    path.addRect(Rect.fromLTRB(x - h * 0.02, y - h * 0.15, x + h * 0.02, y + 4));
  }
  canvas.drawPath(path, Paint()..color = color);
}

void _river(Canvas canvas, Size size, double t) {
  final w = size.width, h = size.height;
  _sky(canvas, size, const [Color(0xFF12303B), Color(0xFF2B5F63), Color(0xFF7FA88F)]);
  _glow(canvas, Offset(w * 0.62, h * 0.38), w * 0.7, const Color(0x66F6E3B0));
  _hills(canvas, size, 0.42, 0.06, 1, const Color(0xFF2F5E5E));
  _hills(canvas, size, 0.47, 0.05, 4, const Color(0xFF21494A));
  _pines(canvas, size, 0.52, 0.13, 16, 3, const Color(0xFF17383A));
  canvas.drawRect(Rect.fromLTRB(0, h * 0.515, w, h), Paint()..color = const Color(0xFF123032));

  // The river widens and swings toward the viewer.
  double middle(double d) => w * (0.6 - 0.14 * sin(d * 4.2));
  double half(double d) => w * (0.025 + 0.36 * d * d);
  final left = <Offset>[], right = <Offset>[];
  for (var i = 0; i <= 40; i++) {
    final d = i / 40, y = h * (0.515 + 0.485 * d);
    left.add(Offset(middle(d) - half(d), y));
    right.add(Offset(middle(d) + half(d), y));
  }
  final water = Path()..addPolygon([...left, ...right.reversed], true);
  canvas.drawPath(
    water,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFB9D6BF), Color(0xFF4E9096), Color(0xFF1D4E5C)],
      ).createShader(Rect.fromLTRB(0, h * 0.515, w, h)),
  );
  canvas
    ..save()
    ..clipPath(water);
  for (var i = 0; i < 70; i++) {
    final d = (_rand(i) + t * (1 + i % 2)) % 1.0;
    final eased = d * d;
    final y = h * (0.515 + 0.485 * eased);
    final x = middle(eased) + (_rand(i, 1) * 2 - 1) * half(eased) * 0.95;
    final length = w * (0.01 + 0.12 * eased) * (0.5 + _rand(i, 2));
    canvas.drawArc(
      Rect.fromCenter(center: Offset(x, y), width: length * 2, height: length * 0.22),
      pi * 1.1,
      pi * 0.8,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 0.6 + 2 * eased
        ..color = Colors.white.withValues(alpha: 0.45 * sin(d * pi)),
    );
  }
  canvas.restore();
  // Foreground trees frame the river instead of covering it.
  final bank = Size(w * 0.3, h);
  _pines(canvas, bank, 0.76, 0.3, 2, 9, const Color(0xFF0B2224));
  canvas
    ..save()
    ..translate(w * 0.86, 0);
  _pines(canvas, bank, 0.7, 0.34, 2, 4, const Color(0xFF0B2224));
  canvas.restore();
}

void _waterfall(Canvas canvas, Size size, double t) {
  final w = size.width, h = size.height;
  _sky(canvas, size, const [Color(0xFF16323A), Color(0xFF1C3F42), Color(0xFF0C2226)]);
  _glow(canvas, Offset(w * 0.5, h * 0.05), w * 0.8, const Color(0x55CFE8DC));

  final fall = Rect.fromLTRB(w * 0.3, h * 0.12, w * 0.7, h * 0.74);
  canvas.drawRect(
    fall,
    Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF6FA3A8), Color(0xFFD5EAEA), Color(0xFF9CC5C8), Color(0xFFE3F2F1), Color(0xFF6FA3A8)],
      ).createShader(fall),
  );
  canvas
    ..save()
    ..clipRect(fall);
  for (var i = 0; i < 90; i++) {
    final d = (_rand(i) + t * (4 + i % 4)) % 1.0;
    final x = fall.left + fall.width * _rand(i, 1);
    final length = h * (0.05 + 0.12 * _rand(i, 2));
    final y = fall.top - length + (fall.height + length) * d;
    canvas.drawLine(
      Offset(x, y),
      Offset(x, y + length),
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1 + 2.5 * _rand(i, 3)
        ..color = (i.isEven ? Colors.white : const Color(0xFF2E6A72)).withValues(alpha: 0.28),
    );
  }
  canvas.restore();

  // Rock walls on both sides, in three receding layers.
  const rocks = [Color(0xFF27474A), Color(0xFF1A3437), Color(0xFF0E2124)];
  for (var layer = 0; layer < 3; layer++) {
    for (final side in const [0, 1]) {
      final path = Path()..moveTo(side * w, 0);
      for (var i = 0; i <= 14; i++) {
        final inset = 0.36 - layer * 0.1 + (_rand(i, layer * 2 + side) - 0.5) * 0.07;
        path.lineTo(side == 0 ? inset * w : (1 - inset) * w, h * i / 14 * 0.86);
      }
      path
        ..lineTo(side * w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = rocks[layer]);
    }
  }

  final pool = Rect.fromLTRB(0, h * 0.74, w, h);
  canvas.drawRect(
    pool,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF5C979C), Color(0xFF1C4A52), Color(0xFF0B2329)],
      ).createShader(pool),
  );
  for (var i = 0; i < 5; i++) {
    final d = (i / 5 + t) % 1.0;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.77), width: w * (0.4 + 1.1 * d), height: h * (0.02 + 0.16 * d)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.3 * (1 - d)),
    );
  }
  for (var i = 0; i < 9; i++) {
    final sway = sin((t + _rand(i)) * 2 * pi);
    _glow(
      canvas,
      Offset(w * (0.26 + 0.06 * i) + sway * w * 0.02, h * (0.74 - 0.02 * _rand(i, 1)) - sway * h * 0.008),
      w * (0.13 + 0.08 * _rand(i, 2)),
      const Color(0x4DE8F5F4),
    );
  }
}

/// Looking out of a warm tent at a rainy forest.
void _tent(Canvas canvas, Size size, double t) {
  final w = size.width, h = size.height;
  _sky(canvas, size, const [Color(0xFF0D1722), Color(0xFF1B2C38), Color(0xFF22363B)]);
  _pines(canvas, size, 0.6, 0.3, 11, 5, const Color(0xFF14252D));
  _pines(canvas, size, 0.66, 0.36, 7, 8, const Color(0xFF0D1A20));
  canvas.drawRect(Rect.fromLTRB(0, h * 0.6, w, h), Paint()..color = const Color(0xFF0B161A));

  final rain =
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.2;
  for (var i = 0; i < 90; i++) {
    final d = (_rand(i) + t * (5 + i % 4)) % 1.0;
    final length = h * (0.018 + 0.02 * _rand(i, 2));
    final top = Offset(w * _rand(i, 1), d * h * 0.86 - length);
    rain.color = const Color(0xFFB7D3E0).withValues(alpha: 0.12 + 0.25 * _rand(i, 3));
    canvas.drawLine(top, top + Offset(-length * 0.12, length), rain);
  }

  final cloth =
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3A2413), Color(0xFF8A5423), Color(0xFFB87430)],
        ).createShader(Offset.zero & size);
  final flicker = 0.85 + 0.1 * sin(t * 6 * pi) + 0.05 * sin(t * 14 * pi);
  for (final side in const [-1, 1]) {
    double x(double fromCenter) => w * (0.5 + side * fromCenter);
    canvas.drawPath(
      Path()
        ..moveTo(x(0), 0)
        ..lineTo(x(0), h * 0.03)
        ..quadraticBezierTo(x(0.2), h * 0.42, x(0.47), h * 0.9)
        ..lineTo(x(0.6), h)
        ..lineTo(x(0.6), 0)
        ..close(),
      cloth,
    );
    canvas.drawPath(
      Path()
        ..moveTo(x(0), h * 0.03)
        ..quadraticBezierTo(x(0.2), h * 0.42, x(0.47), h * 0.9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFE0A55A).withValues(alpha: 0.7),
    );
  }
  canvas.drawPath(
    Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.9)
      ..quadraticBezierTo(w * 0.5, h * 0.85, w, h * 0.9)
      ..lineTo(w, h)
      ..close(),
    Paint()..color = const Color(0xFF4A2D16),
  );
  _glow(canvas, Offset(w * 0.16, h * 0.86), w * 0.7, const Color(0xFFFFB454).withValues(alpha: 0.42 * flicker));
  _glow(canvas, Offset(w * 0.16, h * 0.86), w * 0.12, const Color(0xFFFFE9B8).withValues(alpha: 0.9 * flicker));
}

void _pond(Canvas canvas, Size size, double t) {
  final w = size.width, h = size.height;
  _sky(canvas, size, const [Color(0xFF07141F), Color(0xFF123240), Color(0xFF1F4A4C)]);
  for (var i = 0; i < 40; i++) {
    final twinkle = 0.5 + 0.5 * sin((t * (1 + i % 3) + _rand(i, 2)) * 2 * pi);
    canvas.drawCircle(
      Offset(w * _rand(i), h * 0.4 * _rand(i, 1)),
      0.6 + _rand(i, 3),
      Paint()..color = Colors.white.withValues(alpha: 0.2 + 0.5 * twinkle),
    );
  }
  final moon = Offset(w * 0.74, h * 0.17);
  _glow(canvas, moon, w * 0.4, const Color(0x55E9F0D0));
  canvas.drawCircle(moon, w * 0.065, Paint()..color = const Color(0xFFF2F0D8));
  _pines(canvas, size, 0.5, 0.13, 20, 6, const Color(0xFF0B2027));

  final water = Rect.fromLTRB(0, h * 0.5, w, h);
  canvas.drawRect(
    water,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1C4549), Color(0xFF0F2C33), Color(0xFF07171C)],
      ).createShader(water),
  );
  for (var i = 0; i < 14; i++) {
    final wobble = sin((t * 2 + i * 0.17) * 2 * pi);
    canvas.drawLine(
      Offset(moon.dx - w * (0.03 + 0.006 * i) + wobble * 4, h * (0.52 + 0.022 * i)),
      Offset(moon.dx + w * (0.03 + 0.006 * i) + wobble * 4, h * (0.52 + 0.022 * i)),
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2
        ..color = const Color(0xFFF2F0D8).withValues(alpha: 0.4 - 0.025 * i),
    );
  }
  for (var i = 0; i < 5; i++) {
    final center = Offset(w * (0.12 + 0.76 * _rand(i, 11)), h * (0.6 + 0.3 * _rand(i, 12)));
    for (var ring = 0; ring < 3; ring++) {
      final d = t + _rand(i, 13) - ring * 0.09;
      final p = d - d.floorToDouble();
      canvas.drawOval(
        Rect.fromCenter(center: center, width: w * 0.42 * p, height: w * 0.12 * p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFFBFE3DC).withValues(alpha: 0.35 * (1 - p)),
      );
    }
  }
  for (var i = 0; i < 9; i++) {
    final depth = 0.58 + 0.38 * _rand(i, 21);
    final scale = w * (0.05 + 0.14 * (depth - 0.55));
    canvas
      ..save()
      ..translate(w * _rand(i, 20), h * depth + sin((t + _rand(i)) * 2 * pi) * 1.5);
    canvas.drawArc(
      Rect.fromCenter(center: Offset.zero, width: scale * 2.4, height: scale * 0.8),
      0.35 + _rand(i, 22) * 5,
      5.7,
      true,
      Paint()..color = Color.lerp(const Color(0xFF2F6B4A), const Color(0xFF1B4634), _rand(i, 23))!,
    );
    canvas.restore();
  }
  for (var i = 0; i < 16; i++) {
    final a = (t + _rand(i, 31)) * 2 * pi;
    final at = Offset(w * _rand(i, 32) + cos(a) * w * 0.04, h * (0.4 + 0.3 * _rand(i, 33)) + sin(a * 2) * h * 0.01);
    final blink = pow(0.5 + 0.5 * sin(a * 2), 2).toDouble();
    _glow(canvas, at, 12, const Color(0xFFD9F27E).withValues(alpha: 0.5 * blink));
    canvas.drawCircle(at, 1.6, Paint()..color = const Color(0xFFF1FFC2).withValues(alpha: blink));
  }
}

/// Slow drifting light, as neutral as the sound itself.
void _noise(Canvas canvas, Size size, double t) {
  final w = size.width, h = size.height;
  _sky(canvas, size, const [Color(0xFF14110F), Color(0xFF2A211C), Color(0xFF15110F)]);
  const colors = [Color(0x66B08968), Color(0x597F5539), Color(0x4DDDB892), Color(0x4D9C6644), Color(0x40E6CCB2)];
  for (var i = 0; i < 10; i++) {
    final a = (t + _rand(i)) * 2 * pi;
    _glow(
      canvas,
      Offset(w * (_rand(i, 1) + 0.14 * cos(a)), h * (_rand(i, 2) + 0.05 * sin(a))),
      w * (0.45 + 0.35 * _rand(i, 3)),
      colors[i % colors.length],
    );
  }
}
