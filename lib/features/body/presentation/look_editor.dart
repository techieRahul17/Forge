import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../data/models/avatar.dart';
import '../../../data/models/user_profile.dart';
import '../../../services/avatar/face_colours.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/body_provider.dart';
import 'face_photo.dart';

/// Colours read from the face photo this session, so the "from your photo"
/// swatches stay on offer after picking something else.
final faceColoursProvider = StateProvider<FaceColours?>((ref) => null);

/// Skin swatches: the six palette tones with a step between each pair, so
/// most people find a close match without a photo.
List<Color> get skinChoices => [
  for (var i = 0; i < AvatarLook.skins.length; i++) ...[
    AvatarLook.skins[i],
    if (i < AvatarLook.skins.length - 1)
      Color.lerp(AvatarLook.skins[i], AvatarLook.skins[i + 1], 0.5)!,
  ],
];

/// Face photo, skin, hair, facial hair and glasses. Used by onboarding and by
/// the Profile appearance sheet, so both edit the avatar the same way.
class LookEditor extends ConsumerWidget {
  const LookEditor({
    super.key,
    required this.look,
    required this.onChanged,
    required this.useFace,
    required this.onUseFace,
  });

  /// Only the look fields are read and written.
  final UserProfile look;
  final ValueChanged<UserProfile> onChanged;

  /// Whether the face photo is the display picture.
  final bool useFace;
  final ValueChanged<bool> onUseFace;

  Future<void> _photo(BuildContext context, WidgetRef ref, Future<FaceCrop?> pending) async {
    final crop = await pending;
    if (crop == null) return;
    await ref.read(facePhotoProvider.notifier).save(crop.png);
    ref.read(faceColoursProvider.notifier).state = crop.colours;
    final skin = crop.colours.skin, hair = crop.colours.hair;
    onChanged(
      look.copyWith(
        skinColor: skin?.toARGB32(),
        skinTone: skin == null ? null : _nearestTone(skin),
        hairColor: hair?.toARGB32(),
      ),
    );
    onUseFace(true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            skin == null
                ? 'Photo saved. Pick your skin tone below.'
                : hair == null
                ? 'Skin tone matched to your photo. Pick your hair colour below.'
                : 'Skin and hair matched to your photo. Adjust them below if they look off.',
          ),
        ),
      );
  }

  static int _nearestTone(Color c) {
    var best = 0;
    var bestD = double.infinity;
    for (var i = 0; i < AvatarLook.skins.length; i++) {
      final s = AvatarLook.skins[i];
      final d = (s.r - c.r) * (s.r - c.r) + (s.g - c.g) * (s.g - c.g) + (s.b - c.b) * (s.b - c.b);
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final face = ref.watch(facePhotoProvider);
    final sampled = ref.watch(faceColoursProvider);
    final account = ref.watch(authProvider);
    final googlePhoto = account != null && !account.isGuest && account.hasPhoto
        ? account.photoUrl
        : null;

    // Skin: palette, steps between, and the photo's colour if there is one.
    final skins = skinChoices;
    final photoSkin = sampled?.skin ?? (look.skinColor == null ? null : Color(look.skinColor!));
    final skinOffList =
        photoSkin != null && !skins.any((c) => c.toARGB32() == photoSkin.toARGB32());
    bool skinSelected(Color c) => look.skinColor == null
        ? c == AvatarLook.skins[look.skinTone.abs() % AvatarLook.skins.length]
        : c.toARGB32() == look.skinColor;

    final photoHair = sampled?.hair ?? (look.hairColor == null ? null : Color(look.hairColor!));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ------------------------------------------------------------- face
        Container(
          padding: const EdgeInsets.all(Gap.lg),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: Radii.rLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surfaceHi,
                      border: Border.all(
                        color: face != null && useFace ? AppColors.lime : AppColors.stroke,
                        width: face != null && useFace ? 2.5 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: face == null
                        ? Icon(Icons.face_rounded, size: 34, color: AppColors.textLow)
                        : Image.memory(face, fit: BoxFit.cover, gaplessPlayback: true),
                  ),
                  Gap.w16,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          face == null ? 'Match it to a photo' : 'Your face photo',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          face == null
                              ? 'A selfie in daylight sets your exact skin and hair '
                                    'colour. It stays on this phone.'
                              : 'Colours were read from it. It stays on this phone.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Gap.h16,
              Wrap(
                spacing: Gap.sm,
                runSpacing: Gap.sm,
                children: [
                  if (!kIsWeb)
                    GdButton(
                      label: 'Take a selfie',
                      icon: Icons.photo_camera_rounded,
                      compact: true,
                      onPressed: () =>
                          _photo(context, ref, pickFacePhoto(context, ImageSource.camera)),
                    ),
                  GdButton(
                    label: kIsWeb ? 'Choose a photo' : 'From gallery',
                    icon: Icons.photo_library_rounded,
                    compact: true,
                    style: kIsWeb ? GdButtonStyle.primary : GdButtonStyle.secondary,
                    onPressed: () =>
                        _photo(context, ref, pickFacePhoto(context, ImageSource.gallery)),
                  ),
                  if (googlePhoto != null)
                    GdButton(
                      label: 'Google photo',
                      icon: Icons.account_circle_rounded,
                      compact: true,
                      style: GdButtonStyle.secondary,
                      onPressed: () => _photo(context, ref, googleFacePhoto(context, googlePhoto)),
                    ),
                ],
              ),
              if (face != null) ...[
                Gap.h12,
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Use it as my picture',
                        style: AppType.body(14, w: FontWeight.w600, c: AppColors.textHi),
                      ),
                    ),
                    Switch(value: useFace, onChanged: onUseFace),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      onUseFace(false);
                      ref.read(faceColoursProvider.notifier).state = null;
                      await ref.read(facePhotoProvider.notifier).clear();
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Remove photo'),
                  ),
                ),
              ],
            ],
          ),
        ),

        // ------------------------------------------------------------- skin
        Gap.h24,
        Text('Skin tone', style: AppType.label()),
        Gap.h12,
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            if (skinOffList)
              _Swatch(
                color: photoSkin,
                fromPhoto: true,
                selected: look.skinColor == photoSkin.toARGB32(),
                onTap: () => onChanged(
                  look.copyWith(skinColor: photoSkin.toARGB32(), skinTone: _nearestTone(photoSkin)),
                ),
              ),
            for (final (i, c) in skins.indexed)
              _Swatch(
                color: c,
                selected: skinSelected(c),
                onTap: () => onChanged(
                  i.isEven
                      ? look.copyWith(skinTone: i ~/ 2, clearSkinColor: true)
                      : look.copyWith(skinColor: c.toARGB32(), skinTone: _nearestTone(c)),
                ),
              ),
          ],
        ),

        // ------------------------------------------------------------- hair
        Gap.h24,
        Text('Hair', style: AppType.label()),
        Gap.h12,
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (var i = 0; i < AvatarLook.hairStyles.length; i++)
              GdPill(
                label: AvatarLook.hairStyles[i],
                selected: look.hairStyle == i,
                accent: AppColors.pink,
                onTap: () => onChanged(look.copyWith(hairStyle: i)),
              ),
          ],
        ),
        Gap.h12,
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            if (photoHair != null)
              _Swatch(
                color: photoHair,
                fromPhoto: true,
                selected: look.hairColor == photoHair.toARGB32(),
                onTap: () => onChanged(look.copyWith(hairColor: photoHair.toARGB32())),
              ),
            for (var i = 0; i < AvatarLook.hairs.length; i++)
              _Swatch(
                color: AvatarLook.hairs[i],
                selected: look.hairColor == null && look.avatarSeed % AvatarLook.hairs.length == i,
                onTap: () => onChanged(look.copyWith(avatarSeed: i, clearHairColor: true)),
              ),
          ],
        ),

        // ------------------------------------------------------------- face
        Gap.h24,
        Text('Face', style: AppType.label()),
        Gap.h12,
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (var i = 0; i < AvatarLook.facialHair.length; i++)
              GdPill(
                label: i == 0 ? 'No beard' : AvatarLook.facialHair[i],
                selected: look.facialHair == i,
                accent: AppColors.pink,
                onTap: () => onChanged(look.copyWith(facialHair: i)),
              ),
            GdPill(
              label: 'Glasses',
              icon: Icons.visibility_rounded,
              selected: look.glasses,
              onTap: () => onChanged(look.copyWith(glasses: !look.glasses)),
            ),
          ],
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
    this.fromPhoto = false,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final bool fromPhoto;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: fromPhoto ? 'Colour from your photo' : 'Colour',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? AppColors.lime : AppColors.stroke,
              width: selected ? 3 : 1,
            ),
          ),
          child: selected
              ? Icon(Icons.check_rounded, size: 18, color: AppColors.on(color))
              : fromPhoto
              ? Icon(Icons.photo_camera_rounded, size: 16, color: AppColors.on(color))
              : null,
        ),
      ),
    );
  }
}
