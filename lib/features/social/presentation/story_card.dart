import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/brand/forge_logo.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/avatar.dart';
import '../../../data/models/social.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../../core/feedback/fx.dart';

/// Accents a story can use, in [Story.accentIndex] order.
const storyAccents = [AppColors.lime, AppColors.pink, Colors.white];

Color storyAccent(int i) => storyAccents[i.abs() % storyAccents.length];

String storyKindLabel(StoryKind kind) => switch (kind) {
  StoryKind.workout => 'Workout',
  StoryKind.meal => 'Nutrition',
  StoryKind.pr => 'Personal record',
  StoryKind.weighIn => 'Weigh-in',
  StoryKind.text => 'Update',
};

/// The story itself, drawn at 360 by 640 and scaled to fit. The composer
/// preview, the full-screen viewer and the shared image are all this widget,
/// so what you post is exactly what people see.
class StoryCard extends StatelessWidget {
  const StoryCard({
    super.key,
    required this.story,
    this.photo,
    this.spec,
    this.placeholder = false,
  });

  final Story story;

  /// The photo behind a [StoryBackground.photo] story.
  final Uint8List? photo;

  /// The body behind a [StoryBackground.avatar] story.
  final AvatarSpec? spec;

  /// Show hint text where fields are empty, for the composer.
  final bool placeholder;

  static const width = 360.0;
  static const height = 640.0;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: width,
        height: height,
        child: ColoredBox(color: Colors.black, child: _content()),
      ),
    );
  }

  Widget _content() {
    final accent = storyAccent(story.accentIndex);
    final bg = switch (story.background) {
      StoryBackground.photo when photo != null => StoryBackground.photo,
      StoryBackground.avatar when spec != null => StoryBackground.avatar,
      _ => StoryBackground.plain,
    };
    String or(String v, String hint) => v.isEmpty && placeholder ? hint : v;
    final faint = placeholder ? AppColors.textLow : Colors.white;

    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          storyKindLabel(story.kind),
          style: AppType.body(15, w: FontWeight.w700, c: AppColors.ink(accent)),
        ),
        const SizedBox(height: 10),
        Text(
          or(story.headline, 'Your headline'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.display(
            bg == StoryBackground.avatar ? 26 : 30,
            w: FontWeight.w800,
            h: 1.05,
            c: story.headline.isEmpty ? faint : Colors.white,
          ),
        ),
        const SizedBox(height: 14),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            or(story.stat, '0'),
            style: AppType.metric(
              bg == StoryBackground.plain ? 104 : 76,
              c: story.stat.isEmpty && placeholder ? AppColors.textLow : accent,
            ),
          ),
        ),
        Text(
          or(story.statLabel, 'Caption'),
          style: AppType.body(18, w: FontWeight.w600, c: AppColors.textMid),
        ),
        if (story.body.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            story.body,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(16, h: 1.45, c: Colors.white),
          ),
        ],
      ],
    );

    final footer = Row(
      children: [
        Expanded(
          child: Text(
            '${story.authorName}, ${_when(story.createdAt)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(13, w: FontWeight.w600, c: AppColors.textMid),
          ),
        ),
        const ForgeWordmark(size: 15, color: Colors.white),
      ],
    );

    return switch (bg) {
      StoryBackground.photo => Column(
        children: [
          SizedBox(
            height: 330,
            width: width,
            child: Image.memory(photo!, fit: BoxFit.cover, gaplessPlayback: true),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 22, 28, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Align(alignment: Alignment.topLeft, child: words),
                  ),
                  footer,
                ],
              ),
            ),
          ),
        ],
      ),
      StoryBackground.avatar => Stack(
        children: [
          Positioned(
            right: -40,
            bottom: 56,
            child: AvatarView(spec: spec!, size: 470, aspect: 0.6, animated: false),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 72, 28, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 190, child: words),
                  const Spacer(),
                  footer,
                ],
              ),
            ),
          ),
        ],
      ),
      StoryBackground.plain => Padding(
        padding: const EdgeInsets.fromLTRB(28, 72, 28, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [const Spacer(), words, const Spacer(flex: 2), footer],
        ),
      ),
    };
  }
}

String _when(DateTime at) {
  final day = Dates.friendly(at);
  return day == 'Today' || day == 'Yesterday' ? day.toLowerCase() : day;
}

/// Renders the [StoryCard] under [boundary] to a 1080 px wide PNG and opens
/// the phone's share sheet, so a story can go to any other app.
Future<void> shareStoryImage(BuildContext context, GlobalKey boundary, Story story) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final box = boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (box == null) throw 'not on screen';
    final image = await box.toImage(pixelRatio: 1080 / box.size.width);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw 'could not encode';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(png.buffer.asUint8List(), mimeType: 'image/png', name: 'forge-story.png'),
        ],
        text: story.headline,
      ),
    );
  } catch (e) {
    Fx.error();
    messenger.showSnackBar(SnackBar(content: Text('Could not share the story. $e')));
  }
}
