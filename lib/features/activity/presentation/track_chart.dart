import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/activity.dart';

/// Speed along the route, with height behind it. Dragging picks a [spot],
/// which the map above shows as well.
class TrackChart extends StatefulWidget {
  const TrackChart({super.key, required this.track, required this.type, required this.spot});

  final List<TrackPoint> track;
  final ActivityType type;
  final ValueNotifier<TrackPoint?> spot;

  @override
  State<TrackChart> createState() => _TrackChartState();
}

class _TrackChartState extends State<TrackChart> {
  late final List<double> _speeds = smoothSpeeds(widget.track);
  int? _at;

  void _touch(double x, double width) {
    final want = (x / width).clamp(0.0, 1.0) * widget.track.last.distance;
    var i = widget.track.indexWhere((p) => p.distance >= want);
    if (i < 0) i = widget.track.length - 1;
    if (i == _at) return;
    setState(() => _at = i);
    widget.spot.value = widget.track[i];
  }

  String _rate(double v) =>
      widget.type.onWheels ? '${Fmt.kmh(v)} km/h' : '${Fmt.pace(v <= 0.3 ? 0 : 1000 / v)} /km';

  @override
  Widget build(BuildContext context) {
    final p = widget.track;
    final i = _at;
    final caption = i == null
        ? 'Fastest stretch ${_rate(_speeds.reduce(math.max))}'
        : [
            '${_rate(_speeds[i])} at ${Fmt.km(p[i].distance)} km',
            if (p[i].altitude case final h?) '${h.round()} m high',
            if (p[i].bpm case final b?) '$b bpm',
          ].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          caption,
          style: AppType.body(
            14,
            w: FontWeight.w700,
            c: i == null ? AppColors.textMid : AppColors.textHi,
          ),
        ),
        Gap.h12,
        LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _touch(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) => _touch(d.localPosition.dx, box.maxWidth),
            child: CustomPaint(
              size: Size(box.maxWidth, 150),
              painter: _ChartPainter(
                track: p,
                speeds: _speeds,
                at: i,
                line: AppColors.limeInk,
                ground: AppColors.surfaceHi,
                cursor: AppColors.textHi,
              ),
            ),
          ),
        ),
        Gap.h8,
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Start', style: AppType.label()),
            Text('${Fmt.km(p.last.distance)} km', style: AppType.label()),
          ],
        ),
      ],
    );
  }
}

/// Speed at each point, averaged over about half a minute around it.
List<double> smoothSpeeds(List<TrackPoint> p) {
  final out = List<double>.filled(p.length, 0);
  var lo = 0, hi = 0;
  for (var i = 0; i < p.length; i++) {
    while (p[i].moving - p[lo].moving > 15) {
      lo++;
    }
    while (hi < p.length - 1 && p[hi].moving - p[i].moving < 15) {
      hi++;
    }
    final t = p[hi].moving - p[lo].moving;
    out[i] = t <= 0 ? 0 : (p[hi].distance - p[lo].distance) / t;
  }
  return out;
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.track,
    required this.speeds,
    required this.at,
    required this.line,
    required this.ground,
    required this.cursor,
  });

  final List<TrackPoint> track;
  final List<double> speeds;
  final int? at;
  final Color line;
  final Color ground;
  final Color cursor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = math.max(1.0, track.last.distance);
    double x(int i) => track[i].distance / total * size.width;

    final heights = [for (final p in track) ?p.altitude];
    if (heights.length == track.length) {
      final low = heights.reduce(math.min);
      // Flat ground should look flat, not like the Alps.
      final span = math.max(40.0, heights.reduce(math.max) - low);
      final hill = Path()..moveTo(0, size.height);
      for (var i = 0; i < track.length; i++) {
        hill.lineTo(x(i), size.height - 8 - (heights[i] - low) / span * size.height * 0.5);
      }
      hill
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(hill, Paint()..color = ground);
    }

    final top = math.max(0.5, speeds.reduce(math.max)) * 1.08;
    double y(int i) => size.height - speeds[i] / top * (size.height - 6);
    final path = Path()..moveTo(x(0), y(0));
    for (var i = 1; i < track.length; i++) {
      path.lineTo(x(i), y(i));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );

    if (at case final i?) {
      canvas
        ..drawLine(
          Offset(x(i), 0),
          Offset(x(i), size.height),
          Paint()
            ..color = cursor
            ..strokeWidth = 1.5,
        )
        ..drawCircle(Offset(x(i), y(i)), 5, Paint()..color = cursor);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.at != at || old.track != track || old.line != line || old.ground != ground;
}
