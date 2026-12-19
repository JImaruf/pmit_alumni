import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pmit_alumni/core/constants/app_constants.dart';
import 'package:pmit_alumni/core/utils/utils.dart';
import 'package:pmit_alumni/data/models/event_model.dart';
import 'package:pmit_alumni/data/models/user_model.dart';

class EventRepository {
  /// Streams all events ordered by event_date descending (newest/upcoming first).
  Stream<List<EventModel>> streamEvents() => supabase
      .from(Repository.events)
      .stream(primaryKey: ['id'])
      .order('event_date', ascending: false)
      .map((rows) {
        final list = rows.map((e) => EventModel.fromMap(e)).toList();
        list.sort((a, b) => b.eventDate.compareTo(a.eventDate));
        return list;
      });

  Future<EventModel?> fetchEventById(String eventId) async {
    final row = await supabase
        .from(Repository.events)
        .select()
        .eq('id', eventId)
        .maybeSingle();
    if (row == null) return null;
    return EventModel.fromMap(row);
  }

  Future<EventModel> createEvent(EventModel event, String adminUid) async {
    final row = await supabase
        .from(Repository.events)
        .insert(event.toPayload(createdByUid: adminUid))
        .select()
        .single();
    return EventModel.fromMap(row);
  }

  Future<EventModel> updateEvent(EventModel event) async {
    final row = await supabase
        .from(Repository.events)
        .update(event.toPayload())
        .eq('id', event.id)
        .select()
        .single();
    return EventModel.fromMap(row);
  }

  Future<void> deleteEvent(String eventId) async {
    await supabase.from(Repository.events).delete().eq('id', eventId);
  }

  /// Streams all registrations belonging to [uid] in real time.
  Stream<List<EventRegistration>> streamMyRegistrations(String uid) => supabase
      .from(Repository.eventRegistrations)
      .stream(primaryKey: ['id'])
      .eq('user_id', uid)
      .order('created_at', ascending: false)
      .map((rows) => rows.map((e) => EventRegistration.fromMap(e)).toList());

  /// Streams all registrations for a specific event (admin).
  Stream<List<EventRegistration>> streamEventRegistrations(String eventId) =>
      supabase
          .from(Repository.eventRegistrations)
          .stream(primaryKey: ['id'])
          .eq('event_id', eventId)
          .order('created_at', ascending: false)
          .map((rows) {
            final list =
                rows.map((e) => EventRegistration.fromMap(e)).toList();
            list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return list;
          });

  /// Streams all registrations across all events (used for live counts in Admin Events).
  Stream<List<EventRegistration>> streamAllRegistrationsAdmin() => supabase
      .from(Repository.eventRegistrations)
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .map((rows) => rows.map((e) => EventRegistration.fromMap(e)).toList());

  /// Validates event rules against the latest server record and inserts registration.
  Future<EventRegistration> submitRegistration({
    required EventModel event,
    required UserModel user,
    required List<({String name, int age})> guestInputs,
    required Map<String, EventFormAnswer> answers,
    String? additionalNote,
    String? bkashTrxId,
  }) async {
    final latest = await fetchEventById(event.id) ?? event;

    if (!user.isApproved) {
      throw Exception('Only approved alumni can register for events.');
    }
    if (latest.isRegistrationNotStarted) {
      throw Exception('Registration has not opened yet.');
    }
    if (latest.isRegistrationClosed) {
      throw Exception('Registration is closed for this event.');
    }
    if (!latest.isBatchEligible(user.batch)) {
      throw Exception(
        'Your batch (${user.batch}) is not eligible for this event.',
      );
    }
    if (!latest.allowGuests && guestInputs.isNotEmpty) {
      throw Exception('Guests are not allowed for this event.');
    }
    if (latest.allowGuests && guestInputs.length > latest.maxGuests) {
      throw Exception('Maximum ${latest.maxGuests} guests allowed.');
    }

    final guests = guestInputs.map((g) {
      final isFree = latest.isGuestFree(g.age);
      final fee = latest.feeForGuest(g.age);
      return EventGuest(
        name: g.name.trim(),
        age: g.age,
        isFree: isFree,
        fee: fee,
      );
    }).toList();

    final chargeableGuestCount = guests.where((g) => !g.isFree && g.fee > 0).length;
    final totalFee = latest.calculateTotalFee(guests.map((g) => g.age).toList());

    final cleanTrx = bkashTrxId?.trim();
    if (totalFee > 0 && (cleanTrx == null || cleanTrx.isEmpty)) {
      throw Exception('Please enter your bKash Transaction ID (TrxID).');
    }

    final paymentStatus = totalFee == 0 ? 'free' : 'pending';
    final cleanNote = additionalNote?.trim();

    final answersMap = <String, dynamic>{};
    answers.forEach((key, ans) {
      answersMap[key] = ans.toMap();
    });

    try {
      final row = await supabase
          .from(Repository.eventRegistrations)
          .insert({
            'event_id': latest.id,
            'user_id': user.id,
            'user_name': user.name,
            'user_batch': user.batch,
            'user_roll_id': user.rollId,
            'user_email': user.email,
            'user_mobile': user.mobile,
            'user_avatar_url': user.avatarUrl,
            'guests': guests.map((g) => g.toMap()).toList(),
            'guest_count': guests.length,
            'chargeable_guest_count': chargeableGuestCount,
            'form_answers': answersMap,
            'additional_note':
                (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote,
            'total_fee': totalFee,
            'bkash_trx_id': totalFee > 0 ? cleanTrx : null,
            'payment_status': paymentStatus,
          })
          .select()
          .single();

      return EventRegistration.fromMap(row);
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw Exception('You have already registered for this event.');
      }
      if (e.code == '42501') {
        throw Exception(
          'Registration failed: deadline passed or batch not eligible.',
        );
      }
      throw Exception(e.message);
    }
  }

  /// Admin: Verify or reject manual bKash payment for a registration.
  Future<void> updatePaymentVerification({
    required String registrationId,
    required String status, // 'verified' | 'rejected'
    required String adminUid,
  }) async {
    await supabase
        .from(Repository.eventRegistrations)
        .update({
          'payment_status': status,
          'verified_by': adminUid,
          'verified_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', registrationId);
  }
}
