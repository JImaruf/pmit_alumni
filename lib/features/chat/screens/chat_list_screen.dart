import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pmit_alumni/core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import 'package:pmit_alumni/data/models/message_model.dart';
import 'package:pmit_alumni/data/providers/providers.dart';
import 'package:pmit_alumni/widgets/common_widgets.dart';
import 'chat_screen.dart';

class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider)!;
    final alumniAsync = ref.watch(alumniListProvider(me.id));
    final threadsAsync = ref.watch(threadsProvider(me.id));

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: AppColors.surface,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Text('Messages', style: T.h3),
          ),
          const Divider(height: 1),

          Expanded(
            child: alumniAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e', style: T.small)),
              data: (alumni) {
                if (alumni.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: AppColors.textMuted,
                          size: 48,
                        ),
                        const SizedBox(height: 8),
                        Text('No alumni to chat with yet', style: T.small),
                      ],
                    ),
                  );
                }

                final threads = threadsAsync.value ?? [];

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: alumni.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final other = alumni[i];
                    ChatThread? thread;
                    for (final t in threads) {
                      if (t.participantIds.contains(me.id) &&
                          t.participantIds.contains(other.id)) {
                        thread = t;
                        break;
                      }
                    }

                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            other: other,
                            me: me,
                            chatId: thread?.id,
                          ),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            AvatarWidget(
                              initials: other.initials,
                              color: other.color,
                              size: 48,
                              imageUrl: other.avatarUrl,
                              dot: false,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(other.name, style: T.t2),
                                      ),
                                      if (thread?.lastMessageAt != null)
                                        Text(
                                          _timeLabel(thread!.lastMessageAt!),
                                          style: T.caption,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    thread?.lastMessage != null
                                        ? (thread!.lastSenderId == me.id
                                              ? 'You: ${thread.lastMessage!}'
                                              : thread.lastMessage!)
                                        : 'Tap to say hello!',
                                    style: T.caption,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textMuted,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _timeLabel(DateTime t) {
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 1) return 'Now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${t.day}/${t.month}';
  }
}
