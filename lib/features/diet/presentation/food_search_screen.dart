import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/nutrition.dart';
import '../providers/diet_provider.dart';

/// Food search + portion sheet. Frequently logged foods sit at the top so the
/// common case is two taps.
class FoodSearchScreen extends ConsumerStatefulWidget {
  const FoodSearchScreen({super.key, required this.slot});

  final MealSlot slot;

  @override
  ConsumerState<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends ConsumerState<FoodSearchScreen> {
  String _query = '';
  String _category = 'All';

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(foodCategoriesProvider);
    final results =
        ref.watch(foodSearchProvider((query: _query, category: _category)));
    final frequent = ref.watch(frequentFoodsProvider);

    return Scaffold(
      appBar: AppBar(title: Text('Add to ${widget.slot.label.toLowerCase()}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search roti, paneer, chicken…',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              children: [
                for (final c in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: Gap.sm),
                    child: GestureDetector(
                      onTap: () => setState(() => _category = c),
                      child: Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
                        decoration: BoxDecoration(
                          color: _category == c
                              ? AppColors.ember.withValues(alpha: 0.16)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: _category == c ? AppColors.ember : AppColors.stroke,
                          ),
                        ),
                        child: Text(
                          c,
                          style: AppType.body(12.5,
                              w: FontWeight.w600,
                              c: _category == c ? AppColors.ember : AppColors.textMid),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Gap.h12,
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
              children: [
                if (_query.isEmpty && _category == 'All') ...[
                  Text('QUICK ADD', style: AppType.overline()),
                  Gap.h8,
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      for (final f in frequent)
                        GestureDetector(
                          onTap: () => _openPortion(f),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: Gap.md, vertical: Gap.sm),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceHi,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: AppColors.stroke),
                            ),
                            child: Text(f.name,
                                style: AppType.body(12.5,
                                    w: FontWeight.w600, c: AppColors.textHi)),
                          ),
                        ),
                    ],
                  ),
                  Gap.h24,
                ],
                if (results.isEmpty)
                  const GdEmptyState(
                    icon: Icons.no_food_rounded,
                    title: 'Nothing matched',
                    message: 'Try another name, or clear the category filter.',
                  )
                else
                  for (final f in results) ...[
                    GdCard(
                      padding: const EdgeInsets.all(Gap.md),
                      onTap: () => _openPortion(f),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 34,
                            decoration: BoxDecoration(
                              color: f.isVeg ? AppColors.volt : AppColors.rose,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          Gap.w12,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(f.name,
                                    style: Theme.of(context).textTheme.titleMedium),
                                Text(
                                  '${f.kcal.round()} kcal · P ${f.proteinG.round()} '
                                  'C ${f.carbsG.round()} F ${f.fatG.round()} per 100 g',
                                  style: AppType.overline(),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.add_circle_outline_rounded,
                              color: AppColors.ember),
                        ],
                      ),
                    ),
                    Gap.h8,
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openPortion(FoodItem food) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PortionSheet(
        food: food,
        slot: widget.slot,
        onConfirm: (grams) async {
          await ref.read(dietDayProvider.notifier).log(food, widget.slot, grams);
          if (mounted) {
            Navigator.of(context).pop();
            context.pop();
          }
        },
      ),
    );
  }
}

/// Portion picker. Defaults to the food's normal serving, with a slider for
/// anything else — nobody wants to type grams.
class _PortionSheet extends StatefulWidget {
  const _PortionSheet({
    required this.food,
    required this.slot,
    required this.onConfirm,
  });

  final FoodItem food;
  final MealSlot slot;
  final ValueChanged<double> onConfirm;

  @override
  State<_PortionSheet> createState() => _PortionSheetState();
}

class _PortionSheetState extends State<_PortionSheet> {
  late double _grams = widget.food.servingG;

  double get _factor => _grams / 100;

  @override
  Widget build(BuildContext context) {
    final f = widget.food;
    return Padding(
      padding: EdgeInsets.only(
        left: Gap.xl,
        right: Gap.xl,
        top: Gap.xl,
        bottom: MediaQuery.of(context).viewInsets.bottom + Gap.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(f.name, style: Theme.of(context).textTheme.headlineMedium),
          Gap.h4,
          Text('Default portion: ${f.servingLabel}',
              style: Theme.of(context).textTheme.bodySmall),
          Gap.h24,
          Center(
            child: Column(
              children: [
                Text('${_grams.round()} g', style: AppType.metric(38, c: AppColors.emberInk)),
                Text('${(f.kcal * _factor).round()} kcal', style: AppType.overline()),
              ],
            ),
          ),
          Gap.h16,
          Slider(
            value: _grams.clamp(5, 600),
            min: 5,
            max: 600,
            onChanged: (v) => setState(() => _grams = v),
          ),
          Row(
            children: [
              for (final mult in [0.5, 1.0, 1.5, 2.0]) ...[
                Expanded(
                  child: GdButton(
                    label: '${mult}x',
                    style: GdButtonStyle.secondary,
                    compact: true,
                    expanded: true,
                    onPressed: () => setState(() => _grams = f.servingG * mult),
                  ),
                ),
                if (mult != 2.0) Gap.w8,
              ],
            ],
          ),
          Gap.h24,
          Row(
            children: [
              Expanded(
                child: _MacroPill(
                    label: 'Protein',
                    value: Fmt.grams(f.proteinG * _factor),
                    color: AppColors.protein),
              ),
              Gap.w8,
              Expanded(
                child: _MacroPill(
                    label: 'Carbs',
                    value: Fmt.grams(f.carbsG * _factor),
                    color: AppColors.carbs),
              ),
              Gap.w8,
              Expanded(
                child: _MacroPill(
                    label: 'Fat',
                    value: Fmt.grams(f.fatG * _factor),
                    color: AppColors.fat),
              ),
            ],
          ),
          Gap.h24,
          GdButton(
            label: 'Add to ${widget.slot.label.toLowerCase()}',
            icon: Icons.check_rounded,
            accent: AppColors.ember,
            expanded: true,
            onPressed: () => widget.onConfirm(_grams),
          ),
        ],
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Gap.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: Radii.rSm,
      ),
      child: Column(
        children: [
          Text(label.toUpperCase(), style: AppType.overline()),
          Gap.h4,
          Text(value, style: AppType.body(14, w: FontWeight.w800, c: color)),
        ],
      ),
    );
  }
}
