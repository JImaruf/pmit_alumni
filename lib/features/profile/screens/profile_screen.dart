import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pmit_alumni/core/helper/pmit_batch_helper.dart';
import '../../../core/theme/app_colors.dart';
import 'package:pmit_alumni/core/theme/app_text_styles.dart';
import '../../../core/utils/toast_utils.dart';
import '../../../core/utils/utils.dart';
import '../../../data/providers/providers.dart';
import '../../../widgets/common_widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _State();
}

class _State extends ConsumerState<ProfileScreen> {
  bool _editing = false;
  bool _saving = false;
  File? _newAvatar;

  late TextEditingController _name;
  late TextEditingController _roll;
  late TextEditingController _mobile;
  late TextEditingController _company;
  late TextEditingController _role;
  late TextEditingController _bio;
  late String _batch;

  @override
  void initState() {
    super.initState();
    final me = ref.read(meProvider)!;
    _name = TextEditingController(text: me.name);
    _roll = TextEditingController(text: me.rollId ?? '');
    _mobile = TextEditingController(text: me.mobile ?? '');
    _company = TextEditingController(text: me.company ?? '');
    _role = TextEditingController(text: me.role ?? '');
    _bio = TextEditingController(text: me.bio ?? '');
    _batch = me.batch;
    _roll.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _roll.dispose();
    _mobile.dispose();
    _company.dispose();
    _role.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked != null) {
      setState(() {
        _editing = true;
        _newAvatar = File(picked.path);
      });
    }
  }

  Future<void> _save() async {
    final me = ref.read(meProvider)!;
    setState(() => _saving = true);
    try {
      String? avatarUrl = me.avatarUrl;
      if (_newAvatar != null) {
        avatarUrl = await ref
            .read(userRepoProvider)
            .uploadAvatar(me.id, _newAvatar!);
      }
      final updated = await ref.read(userRepoProvider).updateProfile(me.id, {
        'name': _name.text.trim(),
        'roll_id': _roll.text.isEmpty ? null : _roll.text.trim(),
        'mobile': _mobile.text.isEmpty ? null : _mobile.text.trim(),
        'batch': _batch,
        'company': _company.text.trim().isEmpty ? null : _company.text.trim(),
        'role': _role.text.trim().isEmpty ? null : _role.text.trim(),
        'bio': _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        'avatar_url': avatarUrl,
      });
      ref.read(meProvider.notifier).state = updated;
      setState(() {
        _editing = false;
        _saving = false;
        _newAvatar = null;
      });
      AppToast.success('Profile updated successfully!');
    } catch (e) {
      setState(() => _saving = false);
      AppToast.error('Failed to save profile: $e');
    }
  }

  /// Shows a confirmation dialog before signing out.
  Future<void> _confirmSignOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  child: const Text('Sign Out'),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    await ref.read(authProvider.notifier).signOut();
  }

  InputDecoration _dropDeco() => InputDecoration(
    filled: true,
    fillColor: AppColors.inputFill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final parsed = RollIdUtils.parse(_roll.text);

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          // ── Header ───────────────────────────────────────
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFDBEAFE), Color(0xFFF0F4FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              child: Column(
                children: [
                  // Avatar + camera overlay
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      _newAvatar != null
                          ? CircleAvatar(
                              radius: 40,
                              backgroundImage: FileImage(_newAvatar!),
                            )
                          : AvatarWidget(
                              initials: me.initials,
                              color: me.color,
                              size: 80,
                              imageUrl: me.avatarUrl,
                            ),
                      GestureDetector(
                        onTap: _pickAvatar,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                            border: Border.fromBorderSide(
                              BorderSide(color: Colors.white, width: 2),
                            ),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(me.name, style: T.h2),
                  Text(
                    me.batch,
                    style: T.small.copyWith(color: AppColors.primaryLight),
                  ),
                  if (parsed != null) Text(parsed.display, style: T.caption),
                ],
              ),
            ),
          ),

          // ── Body ─────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Edit / Save toggle
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('PROFILE INFO', style: T.label),
                    GestureDetector(
                      onTap: _editing
                          ? _save
                          : () => setState(() => _editing = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _editing
                              ? AppColors.primary
                              : AppColors.primaryTint,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.primary.withOpacity(0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_saving)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              Icon(
                                _editing
                                    ? Icons.save_rounded
                                    : Icons.edit_rounded,
                                size: 14,
                                color: _editing
                                    ? Colors.white
                                    : AppColors.primary,
                              ),
                            const SizedBox(width: 4),
                            Text(
                              _editing ? 'Save' : 'Edit',
                              style: T.label.copyWith(
                                color: _editing
                                    ? Colors.white
                                    : AppColors.primary,
                                letterSpacing: 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (_editing) ...[
                  // ── Edit mode ──────────────────────────
                  AppTextField(
                    label: 'Full Name',
                    hint: 'Your name',
                    controller: _name,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Roll ID (Optional)',
                    hint: 'e.g. 251020',
                    controller: _roll,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    helperText: parsed?.display,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Mobile Number (Optional)',
                    hint: '+880 1XXX XXXXXX',
                    controller: _mobile,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 14),

                  Text('BATCH', style: T.label),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _batch,
                    decoration: _dropDeco(),
                    style: T.b1.copyWith(color: AppColors.textDark),
                    dropdownColor: AppColors.surface,
                    items: PmitBatchHelper.batches
                        .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                        .toList(),
                    onChanged: (v) => setState(() => _batch = v!),
                  ),
                  const SizedBox(height: 14),

                  AppTextField(
                    label: 'Current Company',
                    hint: 'Where do you work?',
                    controller: _company,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Job Title / Role',
                    hint: 'e.g. Software Engineer',
                    controller: _role,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Bio',
                    hint: 'Tell others about yourself…',
                    controller: _bio,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 20),

                  AppButton(
                    label: 'Save Changes',
                    onPressed: _save,
                    loading: _saving,
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    label: 'Cancel',
                    outline: true,
                    onPressed: () {
                      setState(() {
                        _editing = false;
                        _newAvatar = null;
                      });
                    },
                  ),
                ] else ...[
                  // ── Read-only view ─────────────────────
                  InfoTile(label: '✉️  Email', value: me.email),
                  if (me.rollId != null)
                    InfoTile(label: '🆔  Roll ID', value: me.rollId!),
                  if (me.mobile != null)
                    InfoTile(label: '📱  Mobile', value: me.mobile!),
                  InfoTile(label: '🎓  Batch', value: me.batch),
                  if (me.company != null)
                    InfoTile(label: '🏢  Company', value: me.company!),
                  if (me.role != null)
                    InfoTile(label: '💼  Role', value: me.role!),
                  if (me.bio != null)
                    InfoTile(label: '📝  Bio', value: me.bio!),

                  if (me.skills.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const SectionHeader(title: 'Skills'),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: me.skills
                          .map((s) => SkillChip(label: s))
                          .toList(),
                    ),
                  ],
                ],

                const SizedBox(height: 24),
                AppButton(
                  label: 'Sign Out',
                  outline: true,
                  icon: Icons.logout_rounded,
                  onPressed: _confirmSignOut,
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

/// Standalone page wrapper around [ProfileScreen] with an AppBar for back navigation.
class MyProfileScreen extends StatelessWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_rounded,
            color: AppColors.primary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('My Profile', style: T.h3),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: const ProfileScreen(),
    );
  }
}
