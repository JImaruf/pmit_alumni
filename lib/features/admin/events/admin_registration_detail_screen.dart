import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/toast_utils.dart';
import '../../../data/models/event_model.dart';
import '../../../data/providers/providers.dart';
import '../../../widgets/common_widgets.dart';

class AdminRegistrationDetailScreen extends ConsumerStatefulWidget {
  final EventModel event;
  final EventRegistration registration;

  const AdminRegistrationDetailScreen({
    super.key,
    required this.event,
    required this.registration,
  });

  @override
  ConsumerState<AdminRegistrationDetailScreen> createState() =>
      _AdminRegistrationDetailScreenState();
}

class _AdminRegistrationDetailScreenState
    extends ConsumerState<AdminRegistrationDetailScreen> {
  bool _updating = false;
  late String _status;

  @override
  void initState() {
    super.initState();
    _status = widget.registration.paymentStatus;
  }

  Future<void> _updateStatus(String newStatus) async {
    final isVerify = newStatus == 'verified';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isVerify ? Icons.verified_rounded : Icons.cancel_outlined,
              color: isVerify ? Colors.green.shade600 : Colors.red.shade600,
            ),
            const SizedBox(width: 8),
            Text(isVerify ? 'Verify Payment' : 'Reject Payment'),
          ],
        ),
        content: Text(
          isVerify
              ? 'Confirm that you received ${widget.registration.totalFee.toStringAsFixed(0)} BDT from ${widget.registration.userName} (TrxID: ${widget.registration.bkashTrxId ?? "N/A"})?'
              : 'Mark ${widget.registration.userName}\'s payment as Rejected?',
          style: T.b2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: T.b2.copyWith(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isVerify ? Colors.green.shade600 : Colors.red.shade600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(isVerify ? 'Verify' : 'Reject'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    final admin = ref.read(meProvider);
    if (admin == null) return;

    setState(() => _updating = true);
    try {
      await ref.read(eventRepoProvider).updatePaymentVerification(
            registrationId: widget.registration.id,
            status: newStatus,
            adminUid: admin.id,
          );
      if (!mounted) return;
      setState(() {
        _status = newStatus;
        _updating = false;
      });
      AppToast.success(
        isVerify ? 'Payment verified!' : 'Registration payment rejected.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _updating = false);
      AppToast.error('Failed to update verification: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final reg = widget.registration;
    final event = widget.event;
    final dateStr = DateFormat(
      'MMM d, yyyy · h:mm a',
    ).format(reg.createdAt.toLocal());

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
        title: Text('Submission Details', style: T.h3),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: _StatusPill(status: _status)),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Participant Header Card
            _SectionCard(
              title: 'Participant Info',
              icon: Icons.person_rounded,
              children: [
                Row(
                  children: [
                    AvatarWidget(
                      initials: _initials(reg.userName),
                      color: AppColors.primary,
                      size: 52,
                      imageUrl: reg.userAvatarUrl,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(reg.userName, style: T.t1),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              BatchPill(batch: reg.userBatch),
                              if (reg.userRollId != null &&
                                  reg.userRollId!.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryTint,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'Roll: ${reg.userRollId}',
                                    style: T.caption.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 8),
                if (reg.userEmail != null && reg.userEmail!.isNotEmpty)
                  _InfoRow(label: 'Email', value: reg.userEmail!),
                if (reg.userMobile != null && reg.userMobile!.isNotEmpty)
                  _InfoRow(label: 'Mobile', value: reg.userMobile!),
                _InfoRow(label: 'Submitted', value: dateStr),
              ],
            ),
            const SizedBox(height: 14),

            // Payment & Fee Card
            _SectionCard(
              title: 'Fee & Payment Details',
              icon: Icons.payments_rounded,
              children: [
                _InfoRow(
                  label: 'Alumni Fee',
                  value: event.isPaid && event.alumniFee > 0
                      ? '${event.alumniFee.toStringAsFixed(0)} BDT'
                      : 'Free',
                ),
                if (event.allowGuests)
                  _InfoRow(
                    label: 'Guests Summary',
                    value:
                        '${reg.guestCount} total (${reg.chargeableGuestCount} paid, ${reg.guestCount - reg.chargeableGuestCount} free)',
                  ),
                _InfoRow(
                  label: 'Total Fee',
                  value: reg.totalFee > 0
                      ? '${reg.totalFee.toStringAsFixed(0)} BDT'
                      : 'Free (0 BDT)',
                  highlightColor: AppColors.primary,
                ),
                if (reg.totalFee > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryFaint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('bKash Transaction ID (TrxID)', style: T.label),
                              const SizedBox(height: 4),
                              Text(
                                reg.bkashTrxId ?? 'Not provided',
                                style: T.t1.copyWith(letterSpacing: 0.6),
                              ),
                            ],
                          ),
                        ),
                        if (reg.bkashTrxId != null &&
                            reg.bkashTrxId!.isNotEmpty)
                          IconButton(
                            tooltip: 'Copy TrxID',
                            icon: const Icon(
                              Icons.copy_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: reg.bkashTrxId!),
                              );
                              AppToast.info('TrxID copied');
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // Guests Card
            if (event.allowGuests || reg.guests.isNotEmpty) ...[
              _SectionCard(
                title: 'Guest Details (${reg.guests.length})',
                icon: Icons.group_rounded,
                children: reg.guests.isEmpty
                    ? [
                        Text(
                          'No guests included with this registration.',
                          style: T.caption,
                        ),
                      ]
                    : reg.guests.map((g) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(g.name, style: T.t2),
                                    Text('Age: ${g.age} yrs', style: T.caption),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: g.isFree || g.fee == 0
                                      ? Colors.green.shade50
                                      : AppColors.goldLight,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: g.isFree || g.fee == 0
                                        ? Colors.green.shade200
                                        : AppColors.goldBorder,
                                  ),
                                ),
                                child: Text(
                                  g.isFree || g.fee == 0
                                      ? 'Free'
                                      : 'Paid · ${g.fee.toStringAsFixed(0)} BDT',
                                  style: T.caption.copyWith(
                                    color: g.isFree || g.fee == 0
                                        ? Colors.green.shade700
                                        : AppColors.goldDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
              ),
              const SizedBox(height: 14),
            ],

            // Custom Form Answers
            if (event.formFields.isNotEmpty || reg.formAnswers.isNotEmpty) ...[
              _SectionCard(
                title: 'Form Responses',
                icon: Icons.assignment_turned_in_rounded,
                children: _buildAnswerRows(event, reg),
              ),
              const SizedBox(height: 14),
            ],

            // Additional Note
            _SectionCard(
              title: 'Additional Note',
              icon: Icons.sticky_note_2_outlined,
              children: [
                Text(
                  (reg.additionalNote != null &&
                          reg.additionalNote!.trim().isNotEmpty)
                      ? reg.additionalNote!
                      : 'No additional note provided.',
                  style: reg.additionalNote != null &&
                          reg.additionalNote!.trim().isNotEmpty
                      ? T.b2
                      : T.caption,
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      bottomNavigationBar: reg.totalFee > 0
          ? Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: SafeArea(
                top: false,
                child: _updating
                    ? const SizedBox(
                        height: 48,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _status == 'rejected'
                                  ? null
                                  : () => _updateStatus('rejected'),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: Text(
                                _status == 'rejected'
                                    ? 'Rejected'
                                    : 'Reject',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red.shade700,
                                side: BorderSide(
                                  color: Colors.red.shade300,
                                  width: 1.5,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _status == 'verified'
                                  ? null
                                  : () => _updateStatus('verified'),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                _status == 'verified'
                                    ? 'Verified'
                                    : 'Verify Payment',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade600,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            )
          : null,
    );
  }

  List<Widget> _buildAnswerRows(EventModel event, EventRegistration reg) {
    final rows = <Widget>[];
    final seenIds = <String>{};

    for (final field in event.formFields) {
      seenIds.add(field.id);
      final ans = reg.formAnswers[field.id];
      rows.add(
        _InfoRow(
          label: field.label,
          value: ans?.displayValue ?? 'Not provided',
        ),
      );
    }

    // Also include any historical answers whose field def was edited/removed
    reg.formAnswers.forEach((id, ans) {
      if (!seenIds.contains(id)) {
        rows.add(_InfoRow(label: ans.label, value: ans.displayValue));
      }
    });

    if (rows.isEmpty) {
      rows.add(Text('No custom form responses.', style: T.caption));
    }
    return rows;
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'A';
    return parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : parts.first.substring(0, parts.first.length.clamp(0, 2)).toUpperCase();
  }
}

class _StatusPill extends StatelessWidget {
  final String status;
  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;
    String text;
    switch (status) {
      case 'free':
        color = Colors.teal.shade700;
        text = 'Free';
        break;
      case 'verified':
        color = Colors.green.shade700;
        text = 'Verified';
        break;
      case 'rejected':
        color = Colors.red.shade700;
        text = 'Rejected';
        break;
      default:
        color = const Color(0xFFF57F17);
        text = 'Pending';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: T.caption.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(title, style: T.t2),
          ],
        ),
        const SizedBox(height: 10),
        const Divider(height: 1),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlightColor;

  const _InfoRow({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 125,
          child: Text(
            label,
            style: T.caption.copyWith(
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: T.b2.copyWith(
              color: highlightColor ?? AppColors.textDark,
              fontWeight:
                  highlightColor != null ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ),
      ],
    ),
  );
}
