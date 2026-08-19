import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Bottom sheet that renders a streaming AI response as it arrives.
///
/// Used anywhere the coach answers outside the chat screen — split reviews,
/// meal suggestions, form notes.
class AiStreamSheet extends StatelessWidget {
  const AiStreamSheet({super.key, required this.title, required this.stream});

  final String title;
  final Stream<String> stream;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required Stream<String> stream,
  }) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => AiStreamSheet(title: title, stream: stream),
      );

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      builder: (context, controller) => Padding(
        padding: const EdgeInsets.all(Gap.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: AppColors.plasmaInk, size: 18),
                Gap.w8,
                Expanded(
                  child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Gap.h8,
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                child: StreamBuilder<String>(
                  stream: stream.transform(_accumulate()),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Text(
                        'Could not reach the coach: ${snapshot.error}',
                        style: AppType.body(14, c: AppColors.roseInk),
                      );
                    }
                    if (!snapshot.hasData &&
                        snapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: Gap.xxl),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return Text(
                      snapshot.data ?? 'No response.',
                      style: AppType.body(14.5, h: 1.6, c: AppColors.textHi),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Chunks in, running total out — the sheet only has to render the latest.
  static StreamTransformer<String, String> _accumulate() {
    final buffer = StringBuffer();
    return StreamTransformer<String, String>.fromHandlers(
      handleData: (chunk, sink) {
        buffer.write(chunk);
        sink.add(buffer.toString());
      },
    );
  }
}
