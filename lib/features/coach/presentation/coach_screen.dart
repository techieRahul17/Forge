import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/settings.dart';
import '../providers/coach_provider.dart';

/// The AI coach. Same chat surface whether it is backed by Claude or the
/// offline rule engine — the client behind [aiClientProvider] decides.
class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key});

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  static const _prompts = [
    'Am I training my legs enough?',
    'What should I eat tonight?',
    'How do I break my bench plateau?',
    'Is my protein target right?',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(coachChatProvider.notifier).seed();
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _ask(String text) {
    if (text.trim().isEmpty) return;
    ref.read(coachChatProvider.notifier).ask(text);
    _input.clear();
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 200,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(coachChatProvider);
    final client = ref.watch(aiClientProvider);

    // Follow the stream as chunks land.
    ref.listen(coachChatProvider, (_, _) => _scrollToEnd());

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                gradient: AppColors.gPlasma,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome_rounded, size: 17, color: Colors.white),
            ),
            Gap.w12,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Coach', style: AppType.display(16, w: FontWeight.w700)),
                Text(client.displayName.toUpperCase(), style: AppType.overline()),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Clear conversation',
            onPressed: () {
              ref.read(coachChatProvider.notifier).clear();
              ref.read(coachChatProvider.notifier).seed();
            },
          ),
          Gap.w8,
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(Gap.lg),
              itemCount: chat.messages.length,
              itemBuilder: (context, i) => _Message(message: chat.messages[i]),
            ),
          ),
          if (chat.messages.length <= 1)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                children: [
                  for (final p in _prompts)
                    Padding(
                      padding: const EdgeInsets.only(right: Gap.sm),
                      child: ActionChip(
                        label: Text(p, style: AppType.body(12, w: FontWeight.w600)),
                        onPressed: () => _ask(p),
                      ),
                    ),
                ],
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Gap.md),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textCapitalization: TextCapitalization.sentences,
                      enabled: !chat.busy,
                      decoration: InputDecoration(
                        hintText: chat.busy ? 'Thinking…' : 'Ask your coach',
                      ),
                      onSubmitted: _ask,
                    ),
                  ),
                  Gap.w8,
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: AppColors.plasma),
                    icon: chat.busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white),
                    onPressed: chat.busy ? null : () => _ask(_input.text),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.message});

  final CoachMessage message;

  @override
  Widget build(BuildContext context) {
    final fromCoach = message.fromCoach;

    if (!fromCoach) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints:
              BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          margin: const EdgeInsets.only(bottom: Gap.md),
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          decoration: BoxDecoration(
            color: AppColors.volt.withValues(alpha: 0.16),
            borderRadius: const BorderRadius.only(
              topLeft: Radii.md,
              topRight: Radii.md,
              bottomLeft: Radii.md,
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(message.text, style: AppType.body(14, h: 1.45, c: AppColors.textHi)),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              gradient: AppColors.gPlasma,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome_rounded, size: 15, color: Colors.white),
          ),
          Gap.w12,
          Expanded(
            child: message.text.isEmpty && message.pending
                ? const _TypingDots()
                : GdCard(
                    padding: const EdgeInsets.all(Gap.md),
                    child: Text(
                      message.text,
                      style: AppType.body(14, h: 1.55, c: AppColors.textHi),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
        ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GdCard(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.lg),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Opacity(
                  opacity: 0.35 +
                      0.65 * (((_c.value * 3 - i) % 3).clamp(0.0, 1.0)),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.plasma,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
