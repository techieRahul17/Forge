import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/settings.dart';
import '../../../services/ai/coach_markup.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/coach_provider.dart';
import 'coach_reply.dart';

/// The coach. The same screen whether Claude or the phone is answering.
class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key});

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();

  /// Follow the reply as it grows, until the person scrolls up to read.
  bool _follow = true;

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
    _toEnd(animate: false);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _ask(String text) {
    if (text.trim().isEmpty || ref.read(coachChatProvider).busy) return;
    _follow = true;
    ref.read(coachChatProvider.notifier).ask(text);
    _input.clear();
  }

  void _toEnd({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if ((end - _scroll.offset).abs() < 1) return;
      animate
          ? _scroll.animateTo(
              end,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
            )
          : _scroll.jumpTo(end);
    });
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear this conversation?'),
        content: const Text('Your logs stay. Only the messages are deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Clear', style: TextStyle(color: AppColors.pinkInk)),
          ),
        ],
      ),
    );
    if (ok == true) ref.read(coachChatProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(coachChatProvider);
    ref.listen(coachChatProvider, (_, _) {
      if (_follow) _toEnd();
    });

    return Scaffold(
      appBar: AppBar(
        titleSpacing: Navigator.canPop(context) ? 0 : Gap.lg,
        title: Row(
          children: [
            const _CoachMark(size: 36),
            Gap.w12,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Coach', style: AppType.display(16, w: FontWeight.w700)),
                Text(ref.watch(aiClientProvider).displayName, style: AppType.label()),
              ],
            ),
          ],
        ),
        actions: [
          if (chat.messages.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Clear conversation',
              onPressed: _clear,
            ),
          Gap.w8,
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: chat.messages.isEmpty
                ? _Welcome(onAsk: _ask)
                : NotificationListener<UserScrollNotification>(
                    onNotification: (n) {
                      _follow = n.metrics.extentAfter < 80;
                      return false;
                    },
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.xl),
                      itemCount: chat.messages.length,
                      itemBuilder: (context, i) {
                        final m = chat.messages[i];
                        if (!m.fromCoach) return _Question(text: m.text);
                        return _Answer(
                          key: ValueKey(m.id),
                          message: m,
                          last: i == chat.messages.length - 1,
                          onAsk: _ask,
                        );
                      },
                    ),
                  ),
          ),
          _Composer(
            input: _input,
            focus: _focus,
            busy: chat.busy,
            onSend: () => _ask(_input.text),
            onStop: ref.read(coachChatProvider.notifier).stop,
          ),
        ],
      ),
    );
  }
}

class _CoachMark extends StatelessWidget {
  const _CoachMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(color: AppColors.pink, shape: BoxShape.circle),
    child: Icon(Icons.sports_rounded, size: size * 0.55, color: AppColors.onAccent),
  );
}

/// Before the first question: what the coach can see, and what to ask.
class _Welcome extends ConsumerWidget {
  const _Welcome({required this.onAsk});

  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(profileProvider.select((p) => p?.name)) ?? '';
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.lg, Gap.xl),
      children: [
        Text(
          name.isEmpty ? 'What do you need?' : 'What do you need, $name?',
          style: AppType.display(28, w: FontWeight.w800),
        ),
        Gap.h8,
        Text(
          'I can see your workouts, meals, weight and plans, so ask about yours.',
          style: AppType.body(15, h: 1.5, c: AppColors.textMid),
        ),
        Gap.h24,
        for (final q in ref.watch(coachSuggestionsProvider))
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: GdCard(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md + 2),
              onTap: () => onAsk(q),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      q,
                      style: AppType.body(15, w: FontWeight.w600, c: AppColors.textHi),
                    ),
                  ),
                  Gap.w12,
                  Icon(Icons.north_east_rounded, size: 18, color: AppColors.pinkInk),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        margin: const EdgeInsets.only(bottom: Gap.xl, left: Gap.xxl),
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm + 2),
        decoration: const BoxDecoration(
          color: AppColors.lime,
          borderRadius: BorderRadius.only(
            topLeft: Radii.lg,
            topRight: Radii.lg,
            bottomLeft: Radii.lg,
            bottomRight: Radius.circular(5),
          ),
        ),
        child: Text(
          text,
          style: AppType.body(15, h: 1.4, w: FontWeight.w600, c: AppColors.onAccent),
        ),
      ),
    );
  }
}

class _Answer extends ConsumerWidget {
  const _Answer({super.key, required this.message, required this.last, required this.onAsk});

  final CoachMessage message;
  final bool last;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (message.pending && message.text.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(bottom: Gap.xl),
        child: _Thinking(),
      );
    }
    final parsed = CoachText.parse(message.text);
    final follow = [
      if (last && !message.pending)
        for (final a in parsed.actions)
          if (a.kind == CoachActionKind.ask) a.value,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CoachReply(text: message.text, finished: !message.pending),
          if (message.note.isNotEmpty) ...[
            Gap.h12,
            Text(message.note, style: AppType.body(12.5, c: AppColors.textMid)),
          ],
          if (!message.pending)
            Padding(
              padding: const EdgeInsets.only(top: Gap.xs),
              child: Row(
                children: [
                  _SmallAction(
                    icon: Icons.copy_rounded,
                    label: 'Copy',
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: parsed.body.replaceAll('**', '')));
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(const SnackBar(content: Text('Copied')));
                    },
                  ),
                  if (last)
                    _SmallAction(
                      icon: Icons.refresh_rounded,
                      label: 'Ask again',
                      onTap: ref.read(coachChatProvider.notifier).retry,
                    ),
                ],
              ),
            ),
          if (follow.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: Gap.md),
              child: Wrap(
                spacing: Gap.sm,
                runSpacing: Gap.sm,
                children: [
                  for (final q in follow) GdPill(label: q, selected: false, onTap: () => onAsk(q)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: label,
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.only(right: Gap.md),
    constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
    alignment: Alignment.centerLeft,
    icon: Icon(icon, size: 17, color: AppColors.textMid),
  );
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.input,
    required this.focus,
    required this.busy,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController input;
  final FocusNode focus;
  final bool busy;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final ready = input.text.trim().isNotEmpty;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              // Stays open while an answer arrives, to write the next question.
              child: TextField(
                controller: input,
                focusNode: focus,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                decoration: const InputDecoration(hintText: 'Ask your coach'),
                onSubmitted: (_) {
                  onSend();
                  focus.requestFocus();
                },
              ),
            ),
            Gap.w8,
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: GdIconButton(
                icon: busy ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                tooltip: busy ? 'Stop' : 'Send',
                accent: AppColors.pink,
                filled: true,
                size: 46,
                onPressed: busy
                    ? onStop
                    : ready
                    ? onSend
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thinking extends StatefulWidget {
  const _Thinking();

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.4, end: 1.0).animate(_c),
    child: Text('Looking at your logs', style: AppType.body(15, c: AppColors.textMid)),
  );
}
