import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Stylised geographic coastlines, projected onto a rotating silver sphere.
const _land = <List<Offset>>[
  [
    Offset(-168, 66),
    Offset(-150, 70),
    Offset(-132, 56),
    Offset(-123, 49),
    Offset(-124, 40),
    Offset(-115, 29),
    Offset(-106, 22),
    Offset(-96, 17),
    Offset(-88, 20),
    Offset(-82, 9),
    Offset(-78, 9),
    Offset(-84, 22),
    Offset(-81, 26),
    Offset(-75, 35),
    Offset(-62, 46),
    Offset(-55, 52),
    Offset(-67, 58),
    Offset(-83, 63),
    Offset(-95, 73),
    Offset(-121, 73),
    Offset(-145, 72),
  ],
  [
    Offset(-80, 10),
    Offset(-70, 12),
    Offset(-59, 7),
    Offset(-51, 1),
    Offset(-35, -7),
    Offset(-40, -21),
    Offset(-49, -29),
    Offset(-54, -35),
    Offset(-63, -43),
    Offset(-68, -55),
    Offset(-74, -49),
    Offset(-73, -30),
    Offset(-80, -5),
  ],
  [
    Offset(-73, 59),
    Offset(-48, 60),
    Offset(-21, 72),
    Offset(-25, 82),
    Offset(-47, 84),
    Offset(-66, 78),
  ],
  [
    Offset(-17, 35),
    Offset(-5, 36),
    Offset(11, 37),
    Offset(32, 31),
    Offset(36, 22),
    Offset(43, 12),
    Offset(51, 11),
    Offset(44, 0),
    Offset(40, -12),
    Offset(33, -26),
    Offset(19, -35),
    Offset(11, -20),
    Offset(9, -3),
    Offset(-1, 5),
    Offset(-14, 9),
    Offset(-17, 22),
  ],
  [
    Offset(-10, 36),
    Offset(-10, 44),
    Offset(-3, 49),
    Offset(8, 55),
    Offset(6, 59),
    Offset(17, 71),
    Offset(29, 70),
    Offset(31, 61),
    Offset(48, 67),
    Offset(69, 72),
    Offset(101, 77),
    Offset(129, 72),
    Offset(159, 68),
    Offset(179, 65),
    Offset(160, 54),
    Offset(144, 46),
    Offset(132, 42),
    Offset(127, 29),
    Offset(111, 20),
    Offset(105, 6),
    Offset(99, 5),
    Offset(94, 21),
    Offset(88, 22),
    Offset(78, 8),
    Offset(71, 23),
    Offset(59, 25),
    Offset(48, 12),
    Offset(43, 13),
    Offset(36, 30),
    Offset(28, 41),
    Offset(25, 37),
    Offset(20, 40),
    Offset(15, 37),
    Offset(9, 43),
    Offset(2, 42),
  ],
  [
    Offset(113, -22),
    Offset(122, -14),
    Offset(135, -12),
    Offset(141, -18),
    Offset(153, -25),
    Offset(153, -35),
    Offset(140, -39),
    Offset(130, -32),
    Offset(115, -34),
  ],
  [Offset(44, -13), Offset(50, -16), Offset(47, -26), Offset(44, -23)],
  [
    Offset(130, 32),
    Offset(135, 35),
    Offset(142, 43),
    Offset(144, 41),
    Offset(139, 34),
    Offset(134, 31),
  ],
  [Offset(-8, 50), Offset(-2, 51), Offset(-3, 59), Offset(-7, 58)],
];

class _Point {
  const _Point(this.x, this.y, this.z);
  final double x, y, z;
  _Point between(_Point other, double t) => _Point(
    x + (other.x - x) * t,
    y + (other.y - y) * t,
    z + (other.z - z) * t,
  );
}

void paintChromeEarth(Canvas canvas, Rect bounds, double turn) {
  final center = bounds.center;
  final radius = bounds.shortestSide / 2;
  final sphere = Path()..addOval(bounds);
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.45, -.5),
        radius: 1.1,
        colors: [Color(0xFF485C6D), Color(0xFF192732), Color(0xFF060B11)],
      ).createShader(bounds),
  );
  canvas.save();
  canvas.clipPath(sphere);
  final land = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF5F8FC), Color(0xFFAFBDCA), Color(0xFF526372)],
    ).createShader(bounds);
  final rotation = turn * math.pi * 2 - .2;
  _Point project(Offset point) {
    final latitude = point.dy * math.pi / 180;
    final longitude = point.dx * math.pi / 180 + rotation;
    final x = math.cos(latitude) * math.sin(longitude);
    final y = -math.sin(latitude), z = math.cos(latitude) * math.cos(longitude);
    return _Point(x, y * .99 - z * .14, y * .14 + z * .99);
  }

  for (final ring in _land) {
    final points = <_Point>[];
    for (var i = 0; i < ring.length; i++) {
      final a = ring[i], b = ring[(i + 1) % ring.length];
      final steps = math.max(1, ((a - b).distance / 5).ceil());
      for (var j = 0; j < steps; j++) {
        points.add(project(Offset.lerp(a, b, j / steps)!));
      }
    }
    final visible = <_Point>[];
    var previous = points.last;
    for (final point in points) {
      if ((point.z >= 0) != (previous.z >= 0)) {
        visible.add(
          previous.between(point, previous.z / (previous.z - point.z)),
        );
      }
      if (point.z >= 0) visible.add(point);
      previous = point;
    }
    if (visible.length < 3) continue;
    final path = Path()
      ..moveTo(
        center.dx + visible.first.x * radius,
        center.dy + visible.first.y * radius,
      );
    for (final point in visible.skip(1)) {
      path.lineTo(center.dx + point.x * radius, center.dy + point.y * radius);
    }
    path.close();
    canvas.drawPath(path, land);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x88F3F7FC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * .014,
    );
  }
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-.7, -.5),
        end: Alignment.bottomRight,
        colors: [Color(0x00FFFFFF), Color(0x00000000), Color(0xAA00040A)],
        stops: [0, .35, 1],
      ).createShader(bounds),
  );
  canvas.restore();
  canvas.drawCircle(
    center,
    radius - .08,
    Paint()
      ..color = const Color(0x99BACBD9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * .035,
  );
}
