import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/models/event_model.dart';
import '../../data/providers/providers.dart';
import 'event_details_screen.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  String _filter = 'all'; // 'all' | 'open' | 'registered' | 'closed'

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final eventsAsync = ref.watch(eventsStreamProvider);
    final myRegsAsync = ref.watch(myEventRegistrationsProvider(me.id));
    final myRegMap = {
      for (final r in (myRegsAsync.valueOrNull ?? [])) r.eventId: r,
    };

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: AppColors.surface,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Events', style: T.h3),
                Text(
                  'Reunions, seminars & PMIT alumni programs',
                  style: T.small,
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterPill(
                        label: 'All',
                        selected: _filter == 'all',
                        onTap: () => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'Open',
                        selected: _filter == 'open',
                        onTap: () => setState(() => _filter = 'open'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'Registered',
                        selected: _filter == 'registered',
                        onTap: () => setState(() => _filter = 'registered'),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'Closed',
                        selected: _filter == 'closed',
                        onTap: () => setState(() => _filter = 'closed'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: eventsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Failed to load events: $e', style: T.small),
                ),
              ),
              data: (events) {
                final filtered = events.where((e) {
                  final reg = myRegMap[e.id];
                  switch (_filter) {
                    case 'open':
                      return e.isRegistrationOpen;
                    case 'registered':
                      return reg != null;
                    case 'closed':
                      return e.isRegistrationClosed;
                    default:
                      return true;
                  }
                }).toList();

                if (filtered.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(eventsStreamProvider);
                      ref.invalidate(myEventRegistrationsProvider(me.id));
                    },
                    child: ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 80,
                            horizontal: 24,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.event_outlined,
                                size: 52,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                events.isEmpty
                                    ? 'No events announced yet'
                                    : 'No events in this filter',
                                style: T.t2,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                events.isEmpty
                                    ? 'Check back later for upcoming PMIT reunions and seminars.'
                                    : 'Try switching to "All" to see every event.',
                                style: T.caption,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(eventsStreamProvider);
                    ref.invalidate(myEventRegistrationsProvider(me.id));
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final event = filtered[i];
                      final reg = myRegMap[event.id];
                      final eligible = event.isBatchEligible(me.batch);

                      return _AlumniEventCard(
                        event: event,
                        registration: reg,
                        isBatchEligible: eligible,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                EventDetailsScreen(initialEvent: event),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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

class _AlumniEventCard extends StatelessWidget {
  final EventModel event;
  final EventRegistration? registration;
  final bool isBatchEligible;
  final VoidCallback onTap;

  const _AlumniEventCard({
    required this.event,
    required this.registration,
    required this.isBatchEligible,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final eventDateStr = DateFormat(
      'MMM d, yyyy · h:mm a',
    ).format(event.eventDate.toLocal());
    final deadlineStr = DateFormat(
      'MMM d, yyyy',
    ).format(event.registrationEnd.toLocal());

    final String openLabel;
    final Color openColor;
    if (event.isRegistrationClosed) {
      openLabel = 'Closed';
      openColor = Colors.red.shade700;
    } else if (event.isRegistrationNotStarted) {
      openLabel = 'Upcoming';
      openColor = const Color(0xFFF57F17);
    } else {
      openLabel = 'Open';
      openColor = Colors.green.shade700;
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: registration != null
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.event_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(event.title, style: T.t1),
                          const SizedBox(height: 3),
                          Text(eventDateStr, style: T.caption),
                          if (event.location != null &&
                              event.location!.trim().isNotEmpty)
                            Text(
                              event.location!,
                              style: T.caption,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
                if (event.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    event.description,
                    style: T.b2,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _StatusBadge(label: openLabel, color: openColor),
                    _StatusBadge(
                      label: event.isPaid
                          ? 'Paid · ${event.alumniFee.toStringAsFixed(0)} BDT'
                          : 'Free',
                      color: event.isPaid
                          ? AppColors.primary
                          : Colors.teal.shade700,
                    ),
                    if (!event.isAllBatches)
                      _StatusBadge(
                        label: isBatchEligible
                            ? 'Batch Eligible'
                            : 'Batch Restricted',
                        color: isBatchEligible
                            ? AppColors.goldDark
                            : Colors.red.shade700,
                      ),
                    if (registration != null)
                      _StatusBadge(
                        label: registration!.statusLabel,
                        color: registration!.isVerified || registration!.isFree
                            ? Colors.green.shade700
                            : (registration!.isRejected
                                  ? Colors.red.shade700
                                  : const Color(0xFFF57F17)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  event.isRegistrationClosed
                      ? 'Registration closed on $deadlineStr'
                      : 'Registration closes on $deadlineStr',
                  style: T.caption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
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
