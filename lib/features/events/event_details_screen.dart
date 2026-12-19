import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/toast_utils.dart';
import '../../data/models/event_model.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';
import 'event_registration_screen.dart';

class EventDetailsScreen extends ConsumerWidget {
  final EventModel initialEvent;

  const EventDetailsScreen({super.key, required this.initialEvent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final eventsAsync = ref.watch(eventsStreamProvider);
    final myRegsAsync = ref.watch(myEventRegistrationsProvider(me.id));

    final event =
        (eventsAsync.valueOrNull ?? []).cast<EventModel?>().firstWhere(
          (e) => e!.id == initialEvent.id,
          orElse: () => null,
        ) ??
        initialEvent;

    final myRegistration = (myRegsAsync.valueOrNull ?? [])
        .cast<EventRegistration?>()
        .firstWhere((r) => r!.eventId == event.id, orElse: () => null);

    final isEligible = event.isBatchEligible(me.batch);
    final eventDateStr = DateFormat(
      'EEEE, MMM d, yyyy · h:mm a',
    ).format(event.eventDate.toLocal());
    final regStartStr = DateFormat(
      'MMM d, yyyy · h:mm a',
    ).format(event.registrationStart.toLocal());
    final regEndStr = DateFormat(
      'MMM d, yyyy · h:mm a',
    ).format(event.registrationEnd.toLocal());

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
        title: Text('Event Details', style: T.h3),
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
            // Hero Header Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _HeroPill(
                        label: event.isRegistrationClosed
                            ? 'Registration Closed'
                            : (event.isRegistrationNotStarted
                                  ? 'Upcoming'
                                  : 'Registration Open'),
                      ),
                      _HeroPill(
                        label: event.isPaid
                            ? 'Paid · ${event.alumniFee.toStringAsFixed(0)} BDT'
                            : 'Free Event',
                      ),
                      if (myRegistration != null)
                        const _HeroPill(label: 'Registered'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(event.title, style: T.h2.copyWith(color: Colors.white)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        color: Colors.white70,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          eventDateStr,
                          style: T.small.copyWith(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  if (event.location != null &&
                      event.location!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          color: Colors.white70,
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            event.location!,
                            style: T.small.copyWith(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // My Registration Card (if already registered)
            if (myRegistration != null) ...[
              _MyRegistrationCard(event: event, registration: myRegistration),
              const SizedBox(height: 14),
            ],

            // Description
            if (event.description.trim().isNotEmpty) ...[
              _DetailCard(
                icon: Icons.description_outlined,
                title: 'About This Event',
                children: [
                  Text(event.description, style: T.b2.copyWith(height: 1.5)),
                ],
              ),
              const SizedBox(height: 14),
            ],

            // Schedule & Eligibility
            _DetailCard(
              icon: Icons.schedule_rounded,
              title: 'Schedule & Eligibility',
              children: [
                _InfoRow(label: 'Registration Opens', value: regStartStr),
                _InfoRow(label: 'Registration Closes', value: regEndStr),
                _InfoRow(
                  label: 'Eligible Batches',
                  value: event.isAllBatches
                      ? 'All PMIT Batches'
                      : event.allowedBatches.join(', '),
                  highlightColor: isEligible
                      ? Colors.green.shade700
                      : AppColors.error,
                ),
                if (!isEligible) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.block_rounded,
                          color: AppColors.error,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Your batch (${me.batch}) is not eligible to register for this event.',
                            style: T.caption.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // Fees, Guests & Perks
            _DetailCard(
              icon: Icons.payments_outlined,
              title: 'Fees, Guests & Details',
              children: [
                _InfoRow(
                  label: 'Alumni Fee',
                  value: event.isPaid && event.alumniFee > 0
                      ? '${event.alumniFee.toStringAsFixed(0)} BDT'
                      : 'Free',
                ),
                _InfoRow(
                  label: 'Guest Policy',
                  value: !event.allowGuests
                      ? 'Guests not allowed'
                      : 'Up to ${event.maxGuests} ${event.maxGuests == 1 ? 'guest' : 'guests'}'
                            '${event.guestFee > 0 ? " (${event.guestFee.toStringAsFixed(0)} BDT/guest)" : " (Free)"}',
                ),
                if (event.allowGuests && event.freeGuestAgeLimit != null)
                  _InfoRow(
                    label: 'Child Age Policy',
                    value:
                        'Guests younger than ${event.freeGuestAgeLimit} years attend FREE',
                    highlightColor: Colors.green.shade700,
                  ),
                if (event.formFields.isNotEmpty)
                  _InfoRow(
                    label: 'Form Items / Perks',
                    value: event.formFields.map((f) => f.label).join(', '),
                  ),
                if (event.requiresPayment &&
                    event.bkashNumber != null &&
                    event.bkashNumber!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCE4EC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFF48FB1)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.account_balance_wallet_rounded,
                          color: Color(0xFFC2185B),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'bKash Number: ${event.bkashNumber}',
                            style: T.t2.copyWith(
                              color: const Color(0xFF880E4F),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy bKash Number',
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: event.bkashNumber!),
                            );
                            AppToast.info('bKash number copied');
                          },
                          icon: const Icon(
                            Icons.copy_rounded,
                            color: Color(0xFFC2185B),
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),

            // Registration CTA (only shown when user has not registered yet)
            if (myRegistration == null)
              _buildActionButton(context, event, me, isEligible),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    EventModel event,
    UserModel me,
    bool isEligible,
  ) {
    if (event.isRegistrationClosed) {
      return SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton.icon(
          onPressed: null,
          icon: const Icon(Icons.lock_clock_rounded, size: 18),
          label: const Text('Registration Closed'),
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      );
    }

    if (event.isRegistrationNotStarted) {
      final opens = DateFormat(
        'MMM d, yyyy · h:mm a',
      ).format(event.registrationStart.toLocal());
      return SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton.icon(
          onPressed: null,
          icon: const Icon(Icons.schedule_rounded, size: 18),
          label: Text('Opens $opens'),
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      );
    }

    if (!isEligible) {
      return SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton.icon(
          onPressed: null,
          icon: const Icon(Icons.block_rounded, size: 18),
          label: const Text('Batch Not Eligible'),
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      );
    }

    return AppButton(
      label: 'Register Now',
      icon: Icons.how_to_reg_rounded,
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EventRegistrationScreen(event: event, me: me),
        ),
      ),
    );
  }
}

class _MyRegistrationCard extends StatelessWidget {
  final EventModel event;
  final EventRegistration registration;

  const _MyRegistrationCard({required this.event, required this.registration});

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final Color statusColor;
    final IconData statusIcon;
    final String statusTitle;
    final String statusSubtitle;

    switch (r.paymentStatus) {
      case 'free':
        statusColor = Colors.green.shade700;
        statusIcon = Icons.check_circle_rounded;
        statusTitle = 'Registered (Confirmed)';
        statusSubtitle = 'Your free registration for this event is confirmed.';
        break;
      case 'verified':
        statusColor = Colors.green.shade700;
        statusIcon = Icons.verified_rounded;
        statusTitle = 'Payment Verified';
        statusSubtitle = 'Admin verified your bKash payment. You are all set!';
        break;
      case 'rejected':
        statusColor = Colors.red.shade700;
        statusIcon = Icons.cancel_rounded;
        statusTitle = 'Payment Rejected';
        statusSubtitle =
            'Your payment verification was rejected. Please contact the admin.';
        break;
      default:
        statusColor = const Color(0xFFF57F17);
        statusIcon = Icons.hourglass_top_rounded;
        statusTitle = 'Pending Verification';
        statusSubtitle =
            'Your registration is submitted and awaiting manual bKash verification.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(statusIcon, color: statusColor, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusTitle,
                        style: T.t2.copyWith(color: statusColor),
                      ),
                      const SizedBox(height: 2),
                      Text(statusSubtitle, style: T.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text('YOUR SUBMITTED DETAILS', style: T.label),
          const SizedBox(height: 8),
          _InfoRow(
            label: 'Total Fee',
            value: r.totalFee > 0
                ? '${r.totalFee.toStringAsFixed(0)} BDT'
                : 'Free (0 BDT)',
          ),
          if (r.bkashTrxId != null && r.bkashTrxId!.isNotEmpty)
            _InfoRow(label: 'bKash TrxID', value: r.bkashTrxId!),
          if (r.guests.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Guests (${r.guests.length})',
              style: T.caption.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            ...r.guests.map(
              (g) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '• ${g.name} (${g.age} yrs) — ${g.isFree || g.fee == 0 ? "Free" : "${g.fee.toStringAsFixed(0)} BDT"}',
                  style: T.b2,
                ),
              ),
            ),
          ],
          if (r.formAnswers.isNotEmpty) ...[
            const SizedBox(height: 6),
            ...event.formFields.map((f) {
              final ans = r.formAnswers[f.id];
              return _InfoRow(
                label: f.label,
                value: ans?.displayValue ?? 'Not provided',
              );
            }),
          ],
          if (r.additionalNote != null &&
              r.additionalNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            _InfoRow(label: 'Additional Note', value: r.additionalNote!),
          ],
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final String label;
  const _HeroPill({required this.label});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: T.caption.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _DetailCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _DetailCard({
    required this.icon,
    required this.title,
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
          width: 130,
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
              fontWeight: highlightColor != null
                  ? FontWeight.w700
                  : FontWeight.normal,
            ),
          ),
        ),
      ],
    ),
  );
}
