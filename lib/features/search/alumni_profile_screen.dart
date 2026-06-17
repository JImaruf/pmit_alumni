import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/utils.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import '../chat/screens/chat_screen.dart';

class AlumniProfileScreen extends ConsumerWidget {
  final UserModel alumni;
  const AlumniProfileScreen({super.key, required this.alumni});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me     = ref.watch(meProvider)!;
    final parsed = alumni.rollId != null ? RollIdUtils.parse(alumni.rollId!) : null;
    final isSelf = alumni.id == me.id;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFDBEAFE), Color(0xFFF0F4FF)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const SizedBox(height: 40),
                  AvatarWidget(initials: alumni.initials, color: alumni.color, size: 78, imageUrl: alumni.avatarUrl),
                  const SizedBox(height: 10),
                  Text(alumni.name, style: T.h2),
                  if (alumni.role != null)
                    Text(alumni.role!, style: T.small.copyWith(color: AppColors.primaryLight)),
                  Text('${alumni.batch} · PMIT, JU', style: T.caption),
                  if (parsed != null) Text(parsed.display, style: T.caption),
                ])),
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (alumni.company != null) InfoTile(label: '🏢 Company', value: alumni.company!),
                if (alumni.role != null)    InfoTile(label: '💼 Role',    value: alumni.role!),
                InfoTile(label: '🎓 Batch', value: alumni.batch),
                if (alumni.mobile != null)  InfoTile(label: '📱 Mobile',  value: alumni.mobile!),
                if (alumni.bio != null)     InfoTile(label: '📝 Bio',     value: alumni.bio!),

                if (alumni.skills.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const SectionHeader(title: 'Skills'),
                  Wrap(spacing: 6, runSpacing: 6,
                      children: alumni.skills.map((s) => SkillChip(label: s)).toList()),
                ],

                const SizedBox(height: 20),
                if (!isSelf)
                  AppButton(
                    label: 'Send Message',
                    icon: Icons.chat_bubble_rounded,
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => ChatScreen(other: alumni, me: me))),
                  ),
                const SizedBox(height: 24),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
