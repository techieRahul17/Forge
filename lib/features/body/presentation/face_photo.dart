import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../services/avatar/face_colours.dart';

/// A face photo cut to a square, and the colours read from it.
class FaceCrop {
  const FaceCrop(this.png, this.colours);

  final Uint8List png;
  final FaceColours colours;
}

/// Side of the stored face photo, in pixels. Sharp on a large avatar, small
/// enough to keep on the phone without a second thought.
const faceCropSize = 480;

/// Opens the camera or the gallery, then the crop screen. Null when the person
/// backs out at any point.
Future<FaceCrop?> pickFacePhoto(BuildContext context, ImageSource source) async {
  final XFile? file;
  try {
    file = await ImagePicker().pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 92,
      requestFullMetadata: false,
    );
  } catch (e) {
    if (context.mounted) _say(context, 'Could not open the ${source.name}. $e');
    return null;
  }
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return null;
  return cropFacePhoto(context, bytes);
}

/// Fetches the Google account photo at a useful size, then the crop screen.
Future<FaceCrop?> googleFacePhoto(BuildContext context, String photoUrl) async {
  // Google serves its avatars at any size: "=s96-c" asks for 96 px.
  final url = photoUrl.contains(RegExp(r'=s\d+(-c)?$'))
      ? photoUrl.replaceFirst(RegExp(r'=s\d+(-c)?$'), '=s800')
      : photoUrl;
  try {
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
    if (!context.mounted) return null;
    return cropFacePhoto(context, res.bodyBytes);
  } catch (e) {
    if (context.mounted) {
      _say(context, 'Could not download your Google photo. Try a photo instead.');
    }
    return null;
  }
}

Future<FaceCrop?> cropFacePhoto(BuildContext context, Uint8List bytes) =>
    Navigator.of(context).push<FaceCrop>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => _FaceCropScreen(bytes: bytes)),
    );

void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

class _FaceCropScreen extends StatefulWidget {
  const _FaceCropScreen({required this.bytes});

  final Uint8List bytes;

  @override
  State<_FaceCropScreen> createState() => _FaceCropScreenState();
}

class _FaceCropScreenState extends State<_FaceCropScreen> {
  final _view = TransformationController();
  ui.Image? _image;
  bool _failed = false;
  bool _busy = false;

  /// Viewport side and the scale that makes the photo cover it, from the last
  /// layout. Needed to turn what is on screen back into photo pixels.
  double _side = 0;
  double _cover = 1;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final frame = await codec.getNextFrame();
      if (mounted) setState(() => _image = frame.image);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Phones sometimes hand over a photo lying on its side. A quarter turn
  /// fixes it without needing the EXIF data.
  Future<void> _rotate() async {
    final img = _image;
    if (img == null) return;
    final rec = ui.PictureRecorder();
    Canvas(rec)
      ..translate(img.height.toDouble(), 0)
      ..rotate(math.pi / 2)
      ..drawImage(img, Offset.zero, Paint()..filterQuality = FilterQuality.high);
    final turned = await rec.endRecording().toImage(img.height, img.width);
    setState(() {
      _image = turned;
      _view.value = _centred(turned);
    });
  }

  Matrix4 _centred(ui.Image img) {
    final cover = _side / math.min(img.width, img.height);
    return Matrix4.translationValues(
      -(img.width * cover - _side) / 2,
      -(img.height * cover - _side) / 2,
      0,
    );
  }

  Future<void> _done() async {
    final img = _image;
    if (img == null || _side == 0) return;
    setState(() => _busy = true);
    // What the square shows, in the photo's own pixels.
    final a = _view.toScene(Offset.zero) / _cover;
    final b = _view.toScene(Offset(_side, _side)) / _cover;
    final rec = ui.PictureRecorder();
    Canvas(rec).drawImageRect(
      img,
      Rect.fromPoints(a, b),
      Rect.fromLTWH(0, 0, faceCropSize.toDouble(), faceCropSize.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final out = await rec.endRecording().toImage(faceCropSize, faceCropSize);
    final png = await out.toByteData(format: ui.ImageByteFormat.png);
    final rgba = await out.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (!mounted || png == null || rgba == null) return;
    Navigator.of(
      context,
    ).pop(FaceCrop(png.buffer.asUint8List(), sampleFace(rgba.buffer.asUint8List(), faceCropSize)));
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Line up your face'),
        actions: [
          if (img != null)
            IconButton(
              tooltip: 'Turn a quarter',
              icon: const Icon(Icons.rotate_90_degrees_cw_rounded),
              onPressed: _busy ? null : _rotate,
            ),
          Gap.w8,
        ],
      ),
      body: SafeArea(
        child: _failed
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.xl),
                  child: Text(
                    'That file could not be opened as a photo. Try another one.',
                    textAlign: TextAlign.center,
                    style: AppType.body(15, c: AppColors.textMid),
                  ),
                ),
              )
            : img == null
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, box) {
                  final side = math.min(
                    box.maxWidth - Gap.xl * 2,
                    math.min(box.maxHeight - 220, 440.0),
                  );
                  if (side != _side) {
                    final first = _side == 0;
                    _side = side;
                    // The viewer listens to the controller, so after the first
                    // layout a change has to wait until this build is over.
                    if (first) {
                      _view.value = _centred(img);
                    } else {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _view.value = _centred(img);
                      });
                    }
                  }
                  _cover = side / math.min(img.width, img.height);
                  return Column(
                    children: [
                      Gap.h24,
                      Center(
                        child: ClipRRect(
                          borderRadius: Radii.rLg,
                          child: SizedBox.square(
                            dimension: side,
                            child: Stack(
                              children: [
                                InteractiveViewer(
                                  transformationController: _view,
                                  constrained: false,
                                  minScale: 1,
                                  maxScale: 6,
                                  boundaryMargin: EdgeInsets.zero,
                                  child: SizedBox(
                                    width: img.width * _cover,
                                    height: img.height * _cover,
                                    child: RawImage(image: img, fit: BoxFit.fill),
                                  ),
                                ),
                                IgnorePointer(
                                  child: CustomPaint(size: Size.square(side), painter: _Guide()),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Gap.h16,
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                        child: Text(
                          'Drag and pinch until your face fills the oval, chin on the '
                          'bottom edge. Face the light for the truest skin colour.',
                          textAlign: TextAlign.center,
                          style: AppType.body(13.5, h: 1.45, c: AppColors.textMid),
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.all(Gap.xl),
                        child: GdButton(
                          label: 'Use this photo',
                          icon: Icons.check_rounded,
                          expanded: true,
                          loading: _busy,
                          onPressed: _busy ? null : _done,
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// Darkens outside the circle the photo will be shown in, and draws the oval
/// the face should fill. The oval comes from [FaceGuide], which is also where
/// the colours are read.
class _Guide extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final circle = Rect.fromLTWH(0, 0, s, s);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(circle)
        ..addOval(circle),
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
    final oval = Rect.fromCenter(
      center: Offset(FaceGuide.center.dx * s, FaceGuide.center.dy * s),
      width: FaceGuide.width * s,
      height: FaceGuide.height * s,
    );
    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.lime,
    );
  }

  @override
  bool shouldRepaint(covariant _Guide oldDelegate) => false;
}
