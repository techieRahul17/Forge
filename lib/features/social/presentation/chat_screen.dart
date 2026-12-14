import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// A private 1:1 conversation.
///
/// Laid out the way a DM thread is expected to behave: consecutive messages
/// from the same person are grouped into one visual block with a single avatar
/// and one timestamp, days are separated, double-tap sticks a reaction on a
/// bubble, and the last message you sent carries a "Seen" marker. You can also
/// attach a real logged session, so "I hit 8,400 kg" arrives as evidence rather
/// than a claim.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.threadId});

  final String threadId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _input.addListener(() {
      final has = _input.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(chatProvider.notifier).markRead(widget.threadId);
      _jumpToEnd(animated: false);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _jumpToEnd({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final target = _scroll.position.maxScrollExtent;
      animated
          ? _scroll.animateTo(
              target,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
            )
          : _scroll.jumpTo(target);
    });
  }

  void _send({String? attachment}) {
    if (_input.text.trim().isEmpty && attachment == null) return;
    ref.read(chatProvider.notifier).send(widget.threadId, _input.text, attachedStat: attachment);
    _input.clear();
    _jumpToEnd();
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
    final rows = _buildRows(thread.messages);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Stack(
              children: [
                AvatarChip(seed: thread.peerAvatarSeed, size: 38),
                if (thread.online)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.volt,
                        border: Border.all(color: AppColors.void0, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    thread.peerName,
                    style: AppType.display(16, w: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    thread.online ? 'Active now' : 'Offline',
                    style: AppType.overline(
                      c: thread.online ? AppColors.voltInk : AppColors.textLow,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: thread.messages.isEmpty
                ? _EmptyThread(name: thread.peerName)
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(Gap.md, Gap.lg, Gap.md, Gap.sm),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      return switch (row) {
                        _DaySeparator(:final day) => _DayChip(day: day),
                        _MessageRow(
                          :final message,
                          :final isLastOfGroup,
                          :final isFirstOfGroup,
                          :final showSeen,
                        ) =>
                          _Bubble(
                            message: message,
                            peerSeed: thread.peerAvatarSeed,
                            isFirstOfGroup: isFirstOfGroup,
                            isLastOfGroup: isLastOfGroup,
                            showSeen: showSeen,
                            onReact: (emoji) => ref
                                .read(chatProvider.notifier)
                                .react(widget.threadId, message.id, emoji),
                          ),
                      };
                    },
                  ),
          ),

          if (lastSession != null && !_hasText)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.md),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: Icon(Icons.fitness_center_rounded, size: 15, color: AppColors.voltInk),
                  label: Text(
                    'Share ${lastSession.title} · '
                    '${Fmt.kg(lastSession.totalVolume, compactStyle: true)}',
                    style: AppType.body(11.5, w: FontWeight.w600),
                  ),
                  onPressed: () => _send(
                    attachment:
                        '${lastSession.title} · '
                        '${Fmt.kg(lastSession.totalVolume, compactStyle: true)} · '
                        '${lastSession.totalSets} sets',
                  ),
                ),
              ),
            ),

          _Composer(controller: _input, hasText: _hasText, onSend: _send),
        ],
      ),
    );
  }

  /// Flattens messages into rendered rows, inserting day separators and
  /// tagging each message with its position in a same-sender run.
  List<_Row> _buildRows(List<ChatMessage> messages) {
    final rows = <_Row>[];
    // The last message I sent that the peer has seen carries the marker.
    final lastMineIndex = messages.lastIndexWhere((m) => m.mine);

    for (var i = 0; i < messages.length; i++) {
      final m = messages[i];
      final prev = i > 0 ? messages[i - 1] : null;
      final next = i < messages.length - 1 ? messages[i + 1] : null;

      if (prev == null || !prev.sentAt.isSameDay(m.sentAt)) {
        rows.add(_DaySeparator(m.sentAt));
      }

      // A run breaks on sender change or a gap of more than five minutes.
      bool breaks(ChatMessage? other) =>
          other == null ||
          other.mine != m.mine ||
          other.sentAt.difference(m.sentAt).abs() > const Duration(minutes: 5) ||
          !other.sentAt.isSameDay(m.sentAt);

      rows.add(
        _MessageRow(
          message: m,
          isFirstOfGroup: breaks(prev),
          isLastOfGroup: breaks(next),
          showSeen: i == lastMineIndex && m.mine,
        ),
      );
    }
    return rows;
  }
}

// -------------------------------------------------------------------- rows

sealed class _Row {
  const _Row();
}

class _DaySeparator extends _Row {
  const _DaySeparator(this.day);
  final DateTime day;
}

class _MessageRow extends _Row {
  const _MessageRow({
    required this.message,
    required this.isFirstOfGroup,
    required this.isLastOfGroup,
    required this.showSeen,
  });

  final ChatMessage message;
  final bool isFirstOfGroup;
  final bool isLastOfGroup;
  final bool showSeen;
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.lg),
      child: Center(child: Text(Dates.friendly(day).toUpperCase(), style: AppType.overline())),
    );
  }
}

// ------------------------------------------------------------------ bubble

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.peerSeed,
    required this.isFirstOfGroup,
    required this.isLastOfGroup,
    required this.showSeen,
    required this.onReact,
  });

  final ChatMessage message;
  final int peerSeed;
  final bool isFirstOfGroup;
  final bool isLastOfGroup;
  final bool showSeen;
  final ValueChanged<String> onReact;

  static const _emojis = ['🔥', '💪', '👏', '😂', '😮', '❤️'];

  @override
  Widget build(BuildContext context) {
    final mine = message.mine;
    // Tight radius on the inner corner of a run, round on the outer edges —
    // that is what makes a group read as one block.
    final radius = BorderRadius.only(
      topLeft: Radius.circular(mine || isFirstOfGroup ? 18 : 6),
      topRight: Radius.circular(!mine || isFirstOfGroup ? 18 : 6),
      bottomLeft: Radius.circular(mine || isLastOfGroup ? 18 : 6),
      bottomRight: Radius.circular(!mine || isLastOfGroup ? 18 : 6),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: isLastOfGroup ? Gap.md : 2),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!mine)
                SizedBox(
                  width: 34,
                  child: isLastOfGroup
                      ? AvatarChip(seed: peerSeed, size: 28)
                      : const SizedBox.shrink(),
                ),
              if (!mine) Gap.w8,
              Flexible(
                child: GestureDetector(
                  // Double-tap for the default reaction, long-press to choose —
                  // the gestures people already have muscle memory for.
                  onDoubleTap: () {
                    HapticFeedback.lightImpact();
                    onReact('🔥');
                  },
                  onLongPress: () => _pickReaction(context),
                  child: Container(
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                    padding: const EdgeInsets.symmetric(
                      horizontal: Gap.lg - 2,
                      vertical: Gap.md - 2,
                    ),
                    decoration: BoxDecoration(
                      color: mine
                          ? AppColors.volt.withValues(alpha: AppColors.isDark ? 0.18 : 0.20)
                          : AppColors.surfaceHi,
                      borderRadius: radius,
                      border: Border.all(
                        color: mine ? AppColors.volt.withValues(alpha: 0.28) : AppColors.stroke,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (message.replyToStory != null) ...[
                          _ReplyContext(headline: message.replyToStory!, mine: mine),
                          Gap.h8,
                        ],
                        if (message.attachedStat != null) ...[
                          _StatAttachment(stat: message.attachedStat!),
                          if (message.text.isNotEmpty) Gap.h8,
                        ],
                        if (message.text.isNotEmpty)
                          Text(
                            message.text,
                            style: AppType.body(14.5, h: 1.35, c: AppColors.textHi),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Reaction sticker, overlapping the bubble's lower edge.
          if (message.reaction != null)
            Transform.translate(
              offset: Offset(mine ? -8 : 42, -8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: AppColors.stroke),
                ),
                child: Text(message.reaction!, style: const TextStyle(fontSize: 13)),
              ),
            ),

          if (isLastOfGroup)
            Padding(
              padding: EdgeInsets.only(
                top: message.reaction != null ? 0 : 3,
                left: mine ? 0 : 42,
                right: mine ? 2 : 0,
              ),
              child: Text(
                showSeen && message.read
                    ? 'Seen · ${Dates.clock(message.sentAt)}'
                    : Dates.clock(message.sentAt),
                style: AppType.body(10, c: AppColors.textLow),
              ),
            ),
        ],
      ),
    );
  }

  void _pickReaction(BuildContext context) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Gap.xl),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final e in _emojis)
                GestureDetector(
                  onTap: () {
                    onReact(e);
                    Navigator.pop(sheetContext);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(Gap.sm),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: message.reaction == e
                          ? AppColors.volt.withValues(alpha: 0.18)
                          : Colors.transparent,
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 28)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplyContext extends StatelessWidget {
  const _ReplyContext({required this.headline, required this.mine});

  final String headline;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          mine ? 'Replied to their story' : 'Replied to your story',
          style: AppType.body(10.5, w: FontWeight.w700, c: AppColors.textLow),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: Radii.rSm,
            border: Border(left: BorderSide(color: AppColors.plasma, width: 2.5)),
            color: AppColors.surface.withValues(alpha: 0.6),
          ),
          child: Text(
            headline.toUpperCase(),
            style: AppType.body(11, w: FontWeight.w700, c: AppColors.textMid),
          ),
        ),
      ],
    );
  }
}

class _StatAttachment extends StatelessWidget {
  const _StatAttachment({required this.stat});

  final String stat;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Gap.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: Radii.rSm,
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fitness_center_rounded, size: 14, color: AppColors.voltInk),
          Gap.w8,
          Flexible(
            child: Text(
              stat,
              style: AppType.body(12, w: FontWeight.w700, c: AppColors.textHi),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- composer

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.hasText, required this.onSend});

  final TextEditingController controller;
  final bool hasText;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.md, Gap.sm),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.stroke)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 5,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Message',
                  contentPadding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: BorderSide(color: AppColors.stroke),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: BorderSide(color: AppColors.stroke),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: const BorderSide(color: AppColors.volt, width: 1.6),
                  ),
                ),
              ),
            ),
            Gap.w8,
            // The send button only lights up when there is something to send.
            AnimatedScale(
              scale: hasText ? 1 : 0.85,
              duration: const Duration(milliseconds: 150),
              child: Material(
                color: hasText ? AppColors.volt : AppColors.surfaceHi,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: hasText ? onSend : null,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      Icons.send_rounded,
                      size: 19,
                      color: hasText ? const Color(0xFF0A1400) : AppColors.textLow,
                    ),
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

class _EmptyThread extends StatelessWidget {
  const _EmptyThread({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return GdEmptyState(
      icon: Icons.waving_hand_rounded,
      title: 'Say hello to $name',
      message:
          'You are connected. Send the first message, or share a session '
          'from your log.',
    );
  }
}
