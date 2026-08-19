import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/social.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../workout/providers/workout_provider.dart';
import '../providers/social_provider.dart';

/// A private 1:1 conversation, with the ability to attach a real session stat
/// so "I hit 8,400 kg today" is backed by the log rather than a claim.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.threadId});

  final String threadId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(chatProvider.notifier).markRead(widget.threadId);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send({String? attachment}) {
    ref
        .read(chatProvider.notifier)
        .send(widget.threadId, _input.text, attachedStat: attachment);
    _input.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final thread = ref.watch(threadProvider(widget.threadId));
    if (thread == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const GdEmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Conversation not found',
          message: 'It may have been deleted.',
        ),
      );
    }

    final lastSession = ref.watch(lastSessionProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            AvatarChip(seed: thread.peerAvatarSeed, size: 36),
            Gap.w12,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(thread.peerName, style: AppType.display(16, w: FontWeight.w700)),
                Text(thread.online ? 'Online' : 'Offline',
                    style: AppType.overline(
                        c: thread.online ? AppColors.volt : AppColors.textLow)),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(Gap.lg),
              itemCount: thread.messages.length,
              itemBuilder: (context, i) => _Bubble(message: thread.messages[i]),
            ),
          ),
          if (lastSession != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(Icons.attach_file_rounded, size: 15),
                  label: Text(
                    'Share ${lastSession.title} · '
                    '${Fmt.kg(lastSession.totalVolume, compactStyle: true)}',
                    style: AppType.body(11.5, w: FontWeight.w600),
                  ),
                  onPressed: () => _send(
                    attachment: '${lastSession.title} · '
                        '${Fmt.kg(lastSession.totalVolume, compactStyle: true)} · '
                        '${lastSession.totalSets} sets',
                  ),
                ),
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
                      decoration: const InputDecoration(hintText: 'Message'),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  Gap.w8,
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: AppColors.volt),
                    icon: const Icon(Icons.send_rounded, color: Color(0xFF0A1400)),
                    onPressed: _send,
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

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.mine;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        margin: const EdgeInsets.only(bottom: Gap.sm),
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
        decoration: BoxDecoration(
          color: mine ? AppColors.volt.withValues(alpha: 0.16) : AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radii.md,
            topRight: Radii.md,
            bottomLeft: mine ? Radii.md : const Radius.circular(4),
            bottomRight: mine ? const Radius.circular(4) : Radii.md,
          ),
          border: Border.all(color: mine ? Colors.transparent : AppColors.stroke),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.attachedStat != null) ...[
              Container(
                padding: const EdgeInsets.all(Gap.sm + 2),
                margin: const EdgeInsets.only(bottom: Gap.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHi,
                  borderRadius: Radii.rSm,
                  border: Border.all(color: AppColors.stroke),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.fitness_center_rounded,
                        size: 14, color: AppColors.volt),
                    Gap.w8,
                    Flexible(
                      child: Text(message.attachedStat!,
                          style: AppType.body(12, w: FontWeight.w700, c: AppColors.textHi)),
                    ),
                  ],
                ),
              ),
            ],
            if (message.text.isNotEmpty)
              Text(message.text, style: AppType.body(14, h: 1.4, c: AppColors.textHi)),
            Gap.h4,
            Text(Dates.clock(message.sentAt),
                style: AppType.body(10, c: AppColors.textLow)),
          ],
        ),
      ),
    );
  }
}
