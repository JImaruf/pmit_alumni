import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import 'alumni_profile_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _State();
}

class _State extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  String _q = '';

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final resultsAsync = ref.watch(searchResultsProvider(_q));

    return SafeArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Find Alumni', style: T.h3),
            const SizedBox(height: 10),
            TextField(
              controller: _ctrl,
              onChanged: (v) => setState(() => _q = v),
              style: T.b1.copyWith(color: AppColors.textDark),
              decoration: InputDecoration(
                hintText: 'Search name, roll ID, company, role, batch…',
                hintStyle: T.b2.copyWith(color: AppColors.textHint),
                prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted, size: 20),
                suffixIcon: _q.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, color: AppColors.textMuted, size: 18),
                        onPressed: () { _ctrl.clear(); setState(() => _q = ''); },
                      )
                    : null,
                filled: true, fillColor: AppColors.inputFill,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
              ),
            ),
          ]),
        ),
        const Divider(height: 1),

        Expanded(
          child: resultsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e', style: T.small)),
            data: (list) {
              final results = list.where((u) => u.isApproved && u.id != me.id).toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Text('${results.length} ALUMNI FOUND', style: T.label),
                ),
                Expanded(
                  child: results.isEmpty
                      ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.search_off_rounded, color: AppColors.textMuted, size: 48),
                          const SizedBox(height: 8),
                          Text('No alumni found', style: T.small),
                        ]))
                      : RefreshIndicator(
                          onRefresh: () async => ref.refresh(searchResultsProvider(_q)),
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            itemCount: results.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, i) => _AlumniTile(alumni: results[i]),
                          ),
                        ),
                ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _AlumniTile extends StatelessWidget {
  final UserModel alumni;
  const _AlumniTile({required this.alumni});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => Navigator.push(context,
        MaterialPageRoute(builder: (_) => AlumniProfileScreen(alumni: alumni))),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 2))],
      ),
      child: Row(children: [
        AvatarWidget(initials: alumni.initials, color: alumni.color, size: 48, imageUrl: alumni.avatarUrl),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(alumni.name, style: T.t2),
          const SizedBox(height: 2),
          if (alumni.role != null)
            Text(alumni.role!, style: T.small.copyWith(color: AppColors.primaryLight), overflow: TextOverflow.ellipsis),
          Text('${alumni.company ?? ''} · ${alumni.batch}', style: T.caption, overflow: TextOverflow.ellipsis),
        ])),
        const SizedBox(width: 8),
        BatchPill(batch: alumni.batch),
      ]),
    ),
  );
}
