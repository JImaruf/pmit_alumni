import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/toast_utils.dart';
import '../../../data/models/event_model.dart';
import '../../../data/providers/providers.dart';
import '../admin_widgets.dart';
import 'admin_event_form_screen.dart';
import 'admin_event_registrations_screen.dart';

class AdminEventsScreen extends ConsumerStatefulWidget {
  const AdminEventsScreen({super.key});

  @override
  ConsumerState<AdminEventsScreen> createState() => _AdminEventsScreenState();
}

class _AdminEventsScreenState extends ConsumerState<AdminEventsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(EventModel event) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 24),
            SizedBox(width: 8),
            Text('Delete Event'),
          ],
        ),
        content: Text(
          'Are you sure you want to delete "${event.title}"? All submitted registrations for this event will also be deleted.',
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
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await ref.read(eventRepoProvider).deleteEvent(event.id);
      if (mounted) AppToast.success('Event deleted.');
    } catch (e) {
      if (mounted) AppToast.error('Failed to delete event: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(eventsStreamProvider);
    final allRegsAsync = ref.watch(allEventRegistrationsAdminProvider);
    final allRegs = allRegsAsync.valueOrNull ?? [];

    // Group registrations by eventId for instant summary counts
    final regsByEvent = <String, List<EventRegistration>>{};
    for (final r in allRegs) {
      regsByEvent.putIfAbsent(r.eventId, () => []).add(r);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AdminEventFormScreen()),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Event'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const AdminHeader(
              title: 'Events Management',
              icon: Icons.event_rounded,
              subtitle: 'Create events, dynamic forms & verify payments',
            ),
            AdminSearchBar(
              controller: _searchCtrl,
              hint: 'Search events by title…',
              onChanged: (v) =>
                  setState(() => _query = v.trim().toLowerCase()),
            ),
            Expanded(
              child: eventsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Error loading events: $e', style: T.small),
                  ),
                ),
                data: (events) {
                  final filtered = _query.isEmpty
                      ? events
                      : events
                            .where(
                              (e) =>
                                  e.title.toLowerCase().contains(_query) ||
                                  e.description.toLowerCase().contains(_query),
                            )
                            .toList();

                  if (filtered.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: () async => ref.invalidate(eventsStreamProvider),
                      child: ListView(
                        children: [
                          AdminEmptyState(
                            icon: Icons.event_busy_rounded,
                            color: AppColors.textMuted,
                            title: events.isEmpty
                                ? 'No events yet'
                                : 'No matching events',
                            subtitle: events.isEmpty
                                ? 'Tap "New Event" below to organize a reunion, seminar, or get-together.'
                                : 'No events match "$_query".',
                          ),
                        ],
                      ),
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(eventsStreamProvider);
                      ref.invalidate(allEventRegistrationsAdminProvider);
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) {
                        final event = filtered[i];
                        final regs = regsByEvent[event.id] ?? [];
                        return _AdminEventCard(
                          event: event,
                          registrations: regs,
                          onOpenRegistrations: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AdminEventRegistrationsScreen(event: event),
                            ),
                          ),
                          onEdit: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AdminEventFormScreen(event: event),
                            ),
                          ),
                          onDelete: () => _confirmDelete(event),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminEventCard extends StatelessWidget {
  final EventModel event;
  final List<EventRegistration> registrations;
  final VoidCallback onOpenRegistrations;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AdminEventCard({
    required this.event,
    required this.registrations,
    required this.onOpenRegistrations,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final totalAlumni = registrations.length;
    final totalGuests = registrations.fold<int>(
      0,
      (sum, r) => sum + r.guestCount,
    );
    final verifiedCount = registrations.where((r) => r.isVerified).length;
    final pendingCount = registrations.where((r) => r.isPending).length;

    final String regStateLabel;
    final Color regStateColor;
    if (event.isRegistrationClosed) {
      regStateLabel = 'Closed';
      regStateColor = Colors.red.shade700;
    } else if (event.isRegistrationNotStarted) {
      regStateLabel = 'Upcoming';
      regStateColor = const Color(0xFFF57F17);
    } else {
      regStateLabel = 'Open';
      regStateColor = Colors.green.shade700;
    }

    final eventDateStr = DateFormat(
      'MMM d, yyyy · h:mm a',
    ).format(event.eventDate.toLocal());
    final deadlineStr = DateFormat(
      'MMM d, yyyy',
    ).format(event.registrationEnd.toLocal());

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(event.title, style: T.t1)),
              const SizedBox(width: 8),
              _Badge(label: regStateLabel, color: regStateColor),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.event_available_rounded,
                size: 14,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(eventDateStr, style: T.caption),
              const SizedBox(width: 10),
              Text('· Reg ends $deadlineStr', style: T.caption),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _Badge(
                label: event.isPaid
                    ? 'Paid · ${event.alumniFee.toStringAsFixed(0)} BDT'
                    : 'Free',
                color: event.isPaid ? AppColors.primary : Colors.teal.shade700,
              ),
              _Badge(
                label: event.isAllBatches
                    ? 'All Batches'
                    : event.allowedBatches.join(', '),
                color: AppColors.goldDark,
              ),
              if (event.allowGuests)
                _Badge(
                  label: 'Guests: Max ${event.maxGuests}',
                  color: Colors.indigo,
                ),
            ],
          ),
          const SizedBox(height: 12),
          // Registration counts summary
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primaryFaint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.people_alt_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    event.allowGuests
                        ? '$totalAlumni Alumni · $totalGuests Guests'
                        : '$totalAlumni Registered Alumni',
                    style: T.t2,
                  ),
                ),
                if (event.requiresPayment && totalAlumni > 0)
                  Text(
                    '$verifiedCount Verified · $pendingCount Pending',
                    style: T.caption.copyWith(
                      color: pendingCount > 0
                          ? const Color(0xFFF57F17)
                          : Colors.green.shade700,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onOpenRegistrations,
                  icon: const Icon(Icons.list_alt_rounded, size: 18),
                  label: Text('Submissions ($totalAlumni)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Edit event',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primaryTint,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Delete event',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.red.shade50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.3)),
    ),
    child: Text(
      label,
      style: T.caption.copyWith(color: color, fontWeight: FontWeight.w700),
    ),
  );
}
