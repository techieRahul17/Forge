import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/env.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../data/models/activity.dart';

/// The route on a street map.
///
/// Streets come from OpenStreetMap, drained of colour so the lime route is the
/// only thing with any. Without a connection, or with [streets] off, the route
/// still draws on a plain page.
class RouteMap extends StatefulWidget {
  const RouteMap({
    super.key,
    required this.points,
    this.here,
    this.follow = false,
    this.streets = true,
    this.marker,
    this.padding = const EdgeInsets.all(36),
  });

  final List<TrackPoint> points;

  /// Where the person is now, for a live map.
  final GpsFix? here;

  /// Keep [here] in view. Dragging the map takes over until it is recentred.
  final bool follow;
  final bool streets;

  /// A point picked out on a chart below the map.
  final TrackPoint? marker;
  final EdgeInsets padding;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  final _map = MapController();
  bool _ready = false;
  bool _dragged = false;

  /// Rebuilt only when points were added.
  List<List<LatLng>> _lines = const [];
  int _length = -1;

  static const _close = 16.5;

  static LatLng _at(GpsFix f) => LatLng(f.lat, f.lng);

  @override
  void didUpdateWidget(RouteMap old) {
    super.didUpdateWidget(old);
    final h = widget.here;
    if (widget.follow && h != null && !_dragged && _ready && !identical(old.here, h)) {
      _map.move(_at(h), old.here == null ? _close : _map.camera.zoom);
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  void _buildLines() {
    final p = widget.points;
    if (p.length == _length) return;
    _length = p.length;
    final lines = <List<LatLng>>[];
    for (final q in p) {
      if (q.starts || lines.isEmpty) lines.add([]);
      lines.last.add(LatLng(q.lat, q.lng));
    }
    _lines = lines;
  }

  @override
  Widget build(BuildContext context) {
    _buildLines();
    final here = widget.here;
    final all = [for (final l in _lines) ...l];
    if (all.isEmpty && here == null) return ColoredBox(color: AppColors.surface);

    final tail = [
      for (final l in _lines)
        if (l.length > 1) l,
      // The last metres, from the last point that counted to right here.
      if (widget.follow && here != null && all.isNotEmpty) [all.last, _at(here)],
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            backgroundColor: AppColors.surface,
            initialCenter: here != null ? _at(here) : all.first,
            initialZoom: _close,
            initialCameraFit: widget.follow || all.length < 2
                ? null
                : CameraFit.coordinates(
                    coordinates: all,
                    padding: widget.padding,
                    maxZoom: _close + 0.5,
                  ),
            minZoom: 3,
            maxZoom: 19,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onMapReady: () => _ready = true,
            onPositionChanged: (_, byHand) {
              if (byHand && widget.follow && !_dragged) setState(() => _dragged = true);
            },
          ),
          children: [
            if (widget.streets)
              ColorFiltered(
                colorFilter: ColorFilter.matrix(AppColors.isDark ? _night : _day),
                child: TileLayer(
                  urlTemplate: Env.getOr(
                    'MAP_TILES_URL',
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  ),
                  userAgentPackageName: 'com.gymdiet.gymdiet',
                  maxNativeZoom: 19,
                  tileProvider: NetworkTileProvider(silenceExceptions: true),
                ),
              ),
            PolylineLayer(
              polylines: [
                for (final l in tail)
                  Polyline(
                    points: l,
                    strokeWidth: 5,
                    color: AppColors.lime,
                    borderStrokeWidth: 2.5,
                    borderColor: Colors.black,
                  ),
              ],
            ),
            MarkerLayer(
              markers: [
                if (all.isNotEmpty) _dot(all.first, AppColors.lime, 14),
                if (!widget.follow && all.length > 1) _dot(all.last, AppColors.pink, 14),
                if (widget.marker case final m?) _dot(LatLng(m.lat, m.lng), Colors.white, 18),
                if (here != null) _dot(_at(here), AppColors.pink, 22),
              ],
            ),
          ],
        ),
        if (widget.streets)
          Positioned(
            left: Gap.sm,
            bottom: Gap.xs,
            child: IgnorePointer(
              child: Text(
                '© OpenStreetMap contributors',
                style: AppType.body(9.5, c: AppColors.textMid),
              ),
            ),
          ),
        if (_dragged)
          Positioned(
            right: Gap.md,
            bottom: Gap.md,
            child: GdIconButton(
              icon: Icons.my_location_rounded,
              tooltip: 'Follow me',
              size: 48,
              onPressed: () {
                setState(() => _dragged = false);
                if (widget.here case final h?) _map.move(_at(h), _close);
              },
            ),
          ),
      ],
    );
  }

  static Marker _dot(LatLng at, Color color, double size) => Marker(
    point: at,
    width: size,
    height: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.black, width: size > 16 ? 4 : 3),
      ),
    ),
  );

  /// Grey, turned inside out, and dimmed.
  static const _night = <double>[
    -0.18, -0.58, -0.06, 0, 222, //
    -0.18, -0.58, -0.06, 0, 222, //
    -0.18, -0.58, -0.06, 0, 222, //
    0, 0, 0, 1, 0,
  ];

  static const _day = <double>[
    0.21, 0.72, 0.07, 0, 0, //
    0.21, 0.72, 0.07, 0, 0, //
    0.21, 0.72, 0.07, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

/// The route's bare outline, small enough for a list.
class RouteThumb extends StatelessWidget {
  const RouteThumb({super.key, required this.activity, this.size = 72});

  final ActivitySummary activity;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.16),
    decoration: BoxDecoration(color: AppColors.surfaceHi, borderRadius: Radii.rMd),
    child: activity.hasRoute
        ? CustomPaint(painter: OutlinePainter(activity.outline, AppColors.limeInk))
        : Icon(activityIcon(activity.type), size: size * 0.42, color: AppColors.limeInk),
  );
}

class OutlinePainter extends CustomPainter {
  OutlinePainter(this.outline, this.color, {this.width = 3});

  final List<double> outline;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final path = Path();
    var pen = false;
    for (var i = 0; i + 1 < outline.length; i += 2) {
      if (outline[i] < 0) {
        pen = false;
        continue;
      }
      final x = outline[i] * side, y = outline[i + 1] * side;
      pen ? path.lineTo(x, y) : path.moveTo(x, y);
      pen = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(OutlinePainter old) => old.outline != outline || old.color != color;
}

IconData activityIcon(ActivityType t) => switch (t) {
  ActivityType.run => Icons.directions_run_rounded,
  ActivityType.walk => Icons.directions_walk_rounded,
  ActivityType.hike => Icons.terrain_rounded,
  ActivityType.ride => Icons.directions_bike_rounded,
  ActivityType.indoorRun => Icons.directions_run_outlined,
  ActivityType.indoorRide => Icons.pedal_bike_rounded,
};
