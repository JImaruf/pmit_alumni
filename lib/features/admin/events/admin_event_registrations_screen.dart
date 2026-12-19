import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/event_model.dart';
import '../../../data/providers/providers.dart';
import '../../../widgets/common_widgets.dart';
import '../admin_widgets.dart';
import 'admin_registration_detail_screen.dart';

class AdminEventRegistrationsScreen extends ConsumerStatefulWidget {
  final EventModel event;

  const AdminEventRegistrationsScreen({
    super.key,
    required this.event,
  });

  @override
  ConsumerState<AdminEventRegistrationsScreen> createState() =>
      _AdminEventRegistrationsScreenState();
}

class _AdminEventRegistrationsScreenState
    extends ConsumerState<AdminEventRegistrationsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _statusFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final regsAsync = ref.watch(eventRegistrationsProvider(widget.event.id));

    return Scaffold(
      backgroundColor: AppColors.background,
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Registrations', style: T.h3),
            Text(
              widget.event.title,
              style: T.caption,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: Column(
        children: [
          AdminSearchBar(
            controller: _searchCtrl,
            hint: 'Search name, batch, roll ID, or TrxID…',
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          Expanded(
            child: regsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Error loading registrations: $e', style: T.small),
                ),
              ),
              data: (regs) {
                final totalAlumni = regs.length;
                final totalGuests = regs.fold<int>(
                  0,
                  (sum, r) => sum + r.guestCount,
                );
                final verifiedCount =
                    regs.where((r) => r.isVerified).length;
                final pendingCount =
                    regs.where((r) => r.isPending).length;
                final rejectedCount =
                    regs.where((r) => r.isRejected).length;

                final filtered = regs.where((r) {
                  if (_statusFilter != 'all' &&
                      r.paymentStatus != _statusFilter) {
                    return false;
                  }
                  if (_query.isEmpty) return true;
                  return r.userName.toLowerCase().contains(_query) ||
                      r.userBatch.toLowerCase().contains(_query) ||
                      (r.userRollId?.toLowerCase().contains(_query) ?? false) ||
                      (r.bkashTrxId?.toLowerCase().contains(_query) ?? false);
                }).toList();

                return Column(
                  children: [
                    // Summary bar
                    Container(
                      width: double.infinity,
                      color: AppColors.surface,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              _SummaryStat(
                                label: 'Alumni',
                                value: '$totalAlumni',
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 8),
                              _SummaryStat(
                                label: 'Guests',
                                value: '$totalGuests',
                                color: Colors.indigo,
                              ),
                              if (widget.event.requiresPayment) ...[
                                const SizedBox(width: 8),
                                _SummaryStat(
                                  label: 'Verified',
                                  value: '$verifiedCount',
                                  color: Colors.green.shade700,
                                ),
                                const SizedBox(width: 8),
                                _SummaryStat(
                                  label: 'Pending',
                                  value: '$pendingCount',
                                  color: const Color(0xFFF57F17),
                                ),
                              ],
                            ],
                          ),
                          if (widget.event.requiresPayment) ...[
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _FilterChip(
                                    label: 'All ($totalAlumni)',
                                    selected: _statusFilter == 'all',
                                    onTap: () =>
                                        setState(() => _statusFilter = 'all'),
                                  ),
                                  const SizedBox(width: 6),
                                  _FilterChip(
                                    label: 'Pending ($pendingCount)',
                                    selected: _statusFilter == 'pending',
                                    onTap: () => setState(
                                      () => _statusFilter = 'pending',
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  _FilterChip(
                                    label: 'Verified ($verifiedCount)',
                                    selected: _statusFilter == 'verified',
                                    onTap: () => setState(
                                      () => _statusFilter = 'verified',
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  _FilterChip(
                                    label: 'Rejected ($rejectedCount)',
                                    selected: _statusFilter == 'rejected',
                                    onTap: () => setState(
                                      () => _statusFilter = 'rejected',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: filtered.isEmpty
                          ? AdminEmptyState(
                              icon: Icons.assignment_outlined,
                              color: AppColors.textMuted,
                              title: regs.isEmpty
                                  ? 'No registrations yet'
                                  : 'No matching submissions',
                              subtitle: regs.isEmpty
                                  ? 'Alumni registrations will appear here as they submit.'
                                  : 'Try adjusting your search or filter.',
                            )
                          : RefreshIndicator(
                              onRefresh: () async => ref.invalidate(
                                eventRegistrationsProvider(widget.event.id),
                              ),
                              child: ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final reg = filtered[i];
                                  return _RegistrationCard(
                                    registration: reg,
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            AdminRegistrationDetailScreen(
                                              event: widget.event,
                                              registration: reg,
                                            ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(value, style: T.t1.copyWith(color: color)),
          Text(label, style: T.caption),
        ],
      ),
    ),
  );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? AppColors.primary : AppColors.inputFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Text(
        label,
        style: T.caption.copyWith(
          color: selected ? Colors.white : AppColors.textDark,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class _RegistrationCard extends StatelessWidget {
  final EventRegistration registration;
  final VoidCallback onTap;

  const _RegistrationCard({
    required this.registration,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = registration;
    Color statusColor;
    String statusText;
    switch (r.paymentStatus) {
      case 'free':
        statusColor = Colors.teal.shade700;
        statusText = 'Free';
        break;
      case 'verified':
        statusColor = Colors.green.shade700;
        statusText = 'Verified';
        break;
      case 'rejected':
        statusColor = Colors.red.shade700;
        statusText = 'Rejected';
        break;
      default:
        statusColor = const Color(0xFFF57F17);
        statusText = 'Pending';
    }

    final parts = r.userName.trim().split(RegExp(r'\s+'));
    final initials = parts.isEmpty || parts.first.isEmpty
        ? 'A'
        : (parts.length >= 2
              ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
              : parts.first.substring(0, parts.first.length.clamp(0, 2)).toUpperCase());

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                AvatarWidget(
                  initials: initials,
                  color: AppColors.primary,
                  size: 44,
                  imageUrl: r.userAvatarUrl,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.userName,
                              style: T.t2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              statusText,
                              style: T.caption.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          BatchPill(batch: r.userBatch),
                          if (r.guestCount > 0) ...[
                            const SizedBox(width: 6),
                            Text(
                              '· ${r.guestCount} ${r.guestCount == 1 ? 'guest' : 'guests'}',
                              style: T.caption,
                            ),
                          ],
                          if (r.totalFee > 0) ...[
                            const SizedBox(width: 6),
                            Text(
                              '· ${r.totalFee.toStringAsFixed(0)} BDT',
                              style: T.caption.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (r.bkashTrxId != null && r.bkashTrxId!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'TrxID: ${r.bkashTrxId}',
                          style: T.caption.copyWith(color: AppColors.textDark),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
