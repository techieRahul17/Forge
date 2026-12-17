import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/meal_scan.dart';
import '../../../data/models/nutrition.dart';
import '../../../services/ai/ai_client.dart';
import '../providers/diet_provider.dart';
import '../../../core/feedback/fx.dart';

/// Log a meal from a photo: snap it, check what was found, log it.
class MealScanScreen extends ConsumerStatefulWidget {
  const MealScanScreen({super.key, required this.slot});

  final MealSlot slot;

  @override
  ConsumerState<MealScanScreen> createState() => _MealScanScreenState();
}

enum _Phase { pick, reading, result, failed }

class _MealScanScreenState extends ConsumerState<MealScanScreen> {
  late MealSlot _slot = widget.slot;
  final _note = TextEditingController();
  Uint8List? _photo;
  String _mediaType = 'image/jpeg';
  _Phase _phase = _Phase.pick;
  List<ScannedFood> _items = [];
  String _modelNote = '';
  String _error = '';
  bool _logging = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      // Big enough to tell rice from quinoa, small enough to send quickly.
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 82,
      requestFullMetadata: false,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _photo = bytes;
      _mediaType = _typeOf(bytes);
    });
    await _read();
  }

  static String _typeOf(Uint8List b) {
    if (b.length > 4 && b[0] == 0x89 && b[1] == 0x50) return 'image/png';
    if (b.length > 12 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _read() async {
    final photo = _photo;
    if (photo == null) return;
    setState(() {
      _phase = _Phase.reading;
      _error = '';
    });
    try {
      final scan = await ref
          .read(mealScannerProvider)
          .scan(photo, mediaType: _mediaType, hint: _note.text);
      if (!mounted) return;
      setState(() {
        if (!scan.isFood) {
          Fx.error();
          _phase = _Phase.failed;
          _error = 'No food found in this photo. Try again with the plate filling the frame.';
        } else {
          Fx.success();
          _phase = _Phase.result;
          _items = scan.items;
          _modelNote = scan.note;
        }
      });
    } on AiException catch (e) {
      if (!mounted) return;
      Fx.error();
      setState(() {
        _phase = _Phase.failed;
        _error = e.kind == AiFailure.refused
            ? 'This photo could not be read. Try another one, or search for the food.'
            : 'Could not read the photo because ${e.reason}. Try again, or search for the food.';
      });
    }
  }

  Future<void> _log() async {
    setState(() => _logging = true);
    await ref.read(dietDayProvider.notifier).logMeal([
      for (final f in _items) (f.toFood('photo:${const Uuid().v4()}'), f.grams),
    ], _slot);
    if (!mounted) return;
    Fx.success();
    final kcal = _items.fold<double>(0, (s, f) => s + f.kcal);
    context.pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Logged ${Fmt.int0(kcal)} kcal to ${_slot.label.toLowerCase()}.')),
    );
  }

  void _setGrams(int i, double g) => setState(() => _items[i] = _items[i].withGrams(g));

  @override
  Widget build(BuildContext context) {
    final scanner = ref.watch(mealScannerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Snap a meal')),
      body: !scanner.available
          ? _Unavailable(slot: _slot)
          : ListView(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.huge),
              children: [if (_photo == null) ..._pickView() else ..._photoView()],
            ),
    );
  }

  List<Widget> _pickView() => [
    GdCard(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.photo_camera_rounded, size: 40, color: AppColors.limeInk),
          Gap.h16,
          Text('Photo your plate', style: AppType.display(28)),
          Gap.h8,
          Text(
            'FORGE finds each food, estimates how much is there and works out calories, '
            'protein, carbs and fat. You check it before anything is logged.',
            style: AppType.body(14.5, h: 1.45, c: AppColors.textMid),
          ),
          Gap.h24,
          if (!kIsWeb) ...[
            GdButton(
              label: 'Take a photo',
              icon: Icons.photo_camera_rounded,
              expanded: true,
              onPressed: () => _pick(ImageSource.camera),
            ),
            Gap.h12,
          ],
          GdButton(
            label: 'Choose from gallery',
            icon: Icons.photo_library_rounded,
            style: kIsWeb ? GdButtonStyle.primary : GdButtonStyle.secondary,
            expanded: true,
            onPressed: () => _pick(ImageSource.gallery),
          ),
        ],
      ),
    ),
    Gap.h16,
    TextField(
      controller: _note,
      maxLength: 120,
      decoration: const InputDecoration(
        labelText: 'Anything the photo cannot show? (optional)',
        hintText: 'Cooked in 2 tsp ghee, 3 rotis under the dal',
      ),
    ),
    Gap.h8,
    Text('For the best estimate', style: AppType.body(14, w: FontWeight.w700)),
    Gap.h8,
    for (final tip in const [
      'Shoot from above with the whole plate in the frame.',
      'Use daylight or a bright room, no flash.',
      'Keep a spoon or your hand in view for scale.',
      'Photo it before you start eating.',
    ])
      Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_rounded, size: 18, color: AppColors.limeInk),
            Gap.w8,
            Expanded(
              child: Text(tip, style: AppType.body(14, c: AppColors.textMid)),
            ),
          ],
        ),
      ),
  ];

  List<Widget> _photoView() {
    final kcal = _items.fold<double>(0, (s, f) => s + f.kcal);
    final p = _items.fold<double>(0, (s, f) => s + f.proteinG);
    final c = _items.fold<double>(0, (s, f) => s + f.carbsG);
    final f = _items.fold<double>(0, (s, x) => s + x.fatG);
    return [
      ClipRRect(
        borderRadius: Radii.rLg,
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(_photo!, fit: BoxFit.cover, gaplessPlayback: true),
              if (_phase == _Phase.reading)
                ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 34,
                          height: 34,
                          child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime),
                        ),
                        Gap.h16,
                        Text(
                          'Reading your plate',
                          style: AppType.body(15, w: FontWeight.w700, c: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      Gap.h12,
      Row(
        children: [
          if (!kIsWeb)
            TextButton.icon(
              onPressed: _phase == _Phase.reading ? null : () => _pick(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_rounded, size: 18),
              label: const Text('Retake'),
            ),
          TextButton.icon(
            onPressed: _phase == _Phase.reading ? null : () => _pick(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_rounded, size: 18),
            label: const Text('Another photo'),
          ),
        ],
      ),
      if (_phase == _Phase.failed) ...[
        Gap.h8,
        Text(_error, style: AppType.body(14.5, h: 1.45, c: AppColors.pinkInk)),
        Gap.h16,
        Row(
          children: [
            Expanded(
              child: GdButton(label: 'Try again', icon: Icons.refresh_rounded, onPressed: _read),
            ),
            Gap.w12,
            Expanded(
              child: GdButton(
                label: 'Search',
                icon: Icons.search_rounded,
                style: GdButtonStyle.secondary,
                onPressed: () => context.pushReplacement(Routes.foodSearch, extra: _slot),
              ),
            ),
          ],
        ),
      ],
      if (_phase == _Phase.result) ...[
        Gap.h8,
        // ---- totals ----
        GdCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(Fmt.int0(kcal), style: AppType.metric(44, c: AppColors.limeInk)),
                    Text('kcal in this meal', style: AppType.label()),
                  ],
                ),
              ),
              _Macro('Protein', p),
              Gap.w16,
              _Macro('Carbs', c),
              Gap.w16,
              _Macro('Fat', f),
            ],
          ),
        ),
        if (_modelNote.isNotEmpty) ...[
          Gap.h12,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: AppColors.pinkInk),
              Gap.w8,
              Expanded(
                child: Text(_modelNote, style: AppType.body(13.5, h: 1.4, c: AppColors.textMid)),
              ),
            ],
          ),
        ],
        Gap.h16,
        Text(
          'Check each portion. Calories follow as you change them.',
          style: AppType.body(13.5, c: AppColors.textMid),
        ),
        Gap.h12,
        for (final (i, item) in _items.indexed) ...[
          _ItemCard(
            item: item,
            onGrams: (g) => _setGrams(i, g),
            onRemove: () => setState(() => _items.removeAt(i)),
          ),
          Gap.h12,
        ],
        TextButton.icon(
          onPressed: () => context.push(Routes.foodSearch, extra: _slot),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add something it missed'),
        ),
        Gap.h16,
        Text('Log to', style: AppType.label()),
        Gap.h8,
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (final s in MealSlot.values)
              GdPill(label: s.label, selected: s == _slot, onTap: () => setState(() => _slot = s)),
          ],
        ),
        Gap.h24,
        GdButton(
          label: _items.isEmpty
              ? 'Nothing to log'
              : 'Log ${_items.length == 1 ? '1 food' : '${_items.length} foods'}, '
                    '${Fmt.int0(kcal)} kcal',
          icon: Icons.check_rounded,
          expanded: true,
          loading: _logging,
          onPressed: _items.isEmpty || _logging ? null : _log,
        ),
      ],
    ];
  }
}

class _Macro extends StatelessWidget {
  const _Macro(this.label, this.grams);

  final String label;
  final double grams;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text('${gramsLabel(grams)} g', style: AppType.metric(18)),
      Text(label, style: AppType.label()),
    ],
  );
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.onGrams, required this.onRemove});

  final ScannedFood item;
  final ValueChanged<double> onGrams;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final step = portionStep(item.grams);
    return GdCard(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.sm, Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: AppType.body(16, w: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(item.portion, style: AppType.body(13, c: AppColors.textMid)),
                  ],
                ),
              ),
              if (item.confidence == ScanConfidence.low)
                GdBadge('Check this', color: AppColors.pinkInk)
              else if (item.matchedFoodId != null)
                GdBadge('Verified values', color: AppColors.limeInk),
              IconButton(
                tooltip: 'Remove',
                onPressed: onRemove,
                icon: Icon(Icons.close_rounded, size: 20, color: AppColors.textLow),
              ),
            ],
          ),
          Gap.h8,
          Row(
            children: [
              GdIconButton(
                icon: Icons.remove_rounded,
                size: 36,
                tooltip: 'Less',
                onPressed: item.grams > step ? () => onGrams(item.grams - step) : null,
              ),
              SizedBox(
                width: 76,
                child: Text(
                  '${item.grams.round()} g',
                  textAlign: TextAlign.center,
                  style: AppType.metric(18),
                ),
              ),
              GdIconButton(
                icon: Icons.add_rounded,
                size: 36,
                tooltip: 'More',
                onPressed: () => onGrams(item.grams + step),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${Fmt.int0(item.kcal)} kcal',
                    style: AppType.body(15, w: FontWeight.w700, c: AppColors.limeInk),
                  ),
                  Text(
                    'P ${gramsLabel(item.proteinG)}  C ${gramsLabel(item.carbsG)}  '
                    'F ${gramsLabel(item.fatG)}',
                    style: AppType.body(12, c: AppColors.textMid),
                  ),
                ],
              ),
              Gap.w8,
            ],
          ),
        ],
      ),
    );
  }
}

/// Shown when the build has no cloud model, so photos cannot be read.
class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.slot});

  final MealSlot slot;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(Gap.lg),
    children: [
      GdCard(
        padding: const EdgeInsets.all(Gap.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.no_photography_rounded, size: 36, color: AppColors.textMid),
            Gap.h16,
            Text('Photo logging is off in this build', style: AppType.display(22)),
            Gap.h8,
            Text(
              kDebugMode
                  ? 'Reading photos uses Claude. Add ANTHROPIC_API_KEY to .env and restart '
                        'the app to turn it on.'
                  : 'You can still log this meal by searching for each food.',
              style: AppType.body(14.5, h: 1.45, c: AppColors.textMid),
            ),
            Gap.h24,
            GdButton(
              label: 'Search for food',
              icon: Icons.search_rounded,
              expanded: true,
              onPressed: () => context.pushReplacement(Routes.foodSearch, extra: slot),
            ),
          ],
        ),
      ),
    ],
  );
}
