enum EventFieldType {
  text,
  number,
  dropdown,
  checkbox;

  String get displayName {
    switch (this) {
      case EventFieldType.text:
        return 'Short Text';
      case EventFieldType.number:
        return 'Number';
      case EventFieldType.dropdown:
        return 'Dropdown List';
      case EventFieldType.checkbox:
        return 'Checkbox';
    }
  }

  static EventFieldType fromString(String? raw) {
    switch (raw) {
      case 'number':
        return EventFieldType.number;
      case 'dropdown':
        return EventFieldType.dropdown;
      case 'checkbox':
        return EventFieldType.checkbox;
      default:
        return EventFieldType.text;
    }
  }
}

class EventFormFieldDef {
  final String id;
  final String label;
  final EventFieldType type;
  final List<String> options;
  final bool required;

  const EventFormFieldDef({
    required this.id,
    required this.label,
    required this.type,
    this.options = const [],
    this.required = false,
  });

  EventFormFieldDef copyWith({
    String? id,
    String? label,
    EventFieldType? type,
    List<String>? options,
    bool? required,
  }) => EventFormFieldDef(
    id: id ?? this.id,
    label: label ?? this.label,
    type: type ?? this.type,
    options: options ?? this.options,
    required: required ?? this.required,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'label': label,
    'type': type.name,
    'options': options,
    'required': required,
  };

  factory EventFormFieldDef.fromMap(Map<String, dynamic> m) => EventFormFieldDef(
    id: (m['id'] as String?) ?? '',
    label: (m['label'] as String?) ?? '',
    type: EventFieldType.fromString(m['type'] as String?),
    options: List<String>.from(m['options'] as List? ?? []),
    required: (m['required'] as bool?) ?? false,
  );
}

class EventModel {
  final String id;
  final String title;
  final String description;
  final String? location;
  final DateTime eventDate;
  final DateTime registrationStart;
  final DateTime registrationEnd;
  final bool isAllBatches;
  final List<String> allowedBatches;
  final bool isPaid;
  final double alumniFee;
  final String? bkashNumber;
  final bool allowGuests;
  final int maxGuests;
  final double guestFee;
  final int? freeGuestAgeLimit;
  final List<EventFormFieldDef> formFields;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const EventModel({
    required this.id,
    required this.title,
    required this.description,
    this.location,
    required this.eventDate,
    required this.registrationStart,
    required this.registrationEnd,
    this.isAllBatches = true,
    this.allowedBatches = const [],
    this.isPaid = false,
    this.alumniFee = 0,
    this.bkashNumber,
    this.allowGuests = false,
    this.maxGuests = 0,
    this.guestFee = 0,
    this.freeGuestAgeLimit,
    this.formFields = const [],
    this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isRegistrationNotStarted =>
      DateTime.now().isBefore(registrationStart);

  bool get isRegistrationClosed => DateTime.now().isAfter(registrationEnd);

  bool get isRegistrationOpen =>
      !isRegistrationNotStarted && !isRegistrationClosed;

  bool get requiresPayment =>
      (isPaid && alumniFee > 0) || (allowGuests && guestFee > 0);

  bool isBatchEligible(String batch) =>
      isAllBatches || allowedBatches.contains(batch);

  bool isGuestFree(int age) =>
      freeGuestAgeLimit != null && age < freeGuestAgeLimit!;

  double feeForGuest(int age) =>
      (!allowGuests || isGuestFree(age)) ? 0.0 : guestFee;

  double calculateTotalFee(List<int> guestAges) {
    final base = isPaid ? alumniFee : 0.0;
    double guestsTotal = 0.0;
    for (final age in guestAges) {
      guestsTotal += feeForGuest(age);
    }
    return base + guestsTotal;
  }

  Map<String, dynamic> toPayload({String? createdByUid}) => {
    'title': title.trim(),
    'description': description.trim(),
    'location': (location == null || location!.trim().isEmpty)
        ? null
        : location!.trim(),
    'event_date': eventDate.toUtc().toIso8601String(),
    'registration_start': registrationStart.toUtc().toIso8601String(),
    'registration_end': registrationEnd.toUtc().toIso8601String(),
    'is_all_batches': isAllBatches,
    'allowed_batches': isAllBatches ? <String>[] : allowedBatches,
    'is_paid': isPaid,
    'alumni_fee': isPaid ? alumniFee : 0,
    'bkash_number': requiresPayment ? bkashNumber?.trim() : null,
    'allow_guests': allowGuests,
    'max_guests': allowGuests ? maxGuests : 0,
    'guest_fee': allowGuests ? guestFee : 0,
    'free_guest_age_limit': allowGuests ? freeGuestAgeLimit : null,
    'form_fields': formFields.map((f) => f.toMap()).toList(),
    if (createdByUid != null) 'created_by': createdByUid,
  };

  factory EventModel.fromMap(Map<String, dynamic> m) => EventModel(
    id: m['id'] as String,
    title: (m['title'] as String?) ?? '',
    description: (m['description'] as String?) ?? '',
    location: m['location'] as String?,
    eventDate: DateTime.parse(m['event_date'].toString()),
    registrationStart: DateTime.parse(m['registration_start'].toString()),
    registrationEnd: DateTime.parse(m['registration_end'].toString()),
    isAllBatches: (m['is_all_batches'] as bool?) ?? true,
    allowedBatches: List<String>.from(m['allowed_batches'] as List? ?? []),
    isPaid: (m['is_paid'] as bool?) ?? false,
    alumniFee: ((m['alumni_fee'] as num?) ?? 0).toDouble(),
    bkashNumber: m['bkash_number'] as String?,
    allowGuests: (m['allow_guests'] as bool?) ?? false,
    maxGuests: (m['max_guests'] as int?) ?? 0,
    guestFee: ((m['guest_fee'] as num?) ?? 0).toDouble(),
    freeGuestAgeLimit: m['free_guest_age_limit'] as int?,
    formFields: (m['form_fields'] as List? ?? [])
        .map((e) => EventFormFieldDef.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList(),
    createdBy: m['created_by'] as String?,
    createdAt: m['created_at'] != null
        ? DateTime.parse(m['created_at'].toString())
        : DateTime.now(),
    updatedAt: m['updated_at'] != null
        ? DateTime.parse(m['updated_at'].toString())
        : DateTime.now(),
  );
}

class EventGuest {
  final String name;
  final int age;
  final bool isFree;
  final double fee;

  const EventGuest({
    required this.name,
    required this.age,
    required this.isFree,
    required this.fee,
  });

  Map<String, dynamic> toMap() => {
    'name': name,
    'age': age,
    'is_free': isFree,
    'fee': fee,
  };

  factory EventGuest.fromMap(Map<String, dynamic> m) => EventGuest(
    name: (m['name'] as String?) ?? '',
    age: (m['age'] as int?) ?? 0,
    isFree: (m['is_free'] as bool?) ?? false,
    fee: ((m['fee'] as num?) ?? 0).toDouble(),
  );
}

class EventFormAnswer {
  final String fieldId;
  final String label;
  final EventFieldType type;
  final dynamic value;

  const EventFormAnswer({
    required this.fieldId,
    required this.label,
    required this.type,
    required this.value,
  });

  String get displayValue {
    if (value == null) return 'Not provided';
    if (value is bool) return value == true ? 'Yes' : 'No';
    if (value is List) {
      final list = value.map((e) => e.toString()).toList();
      return list.isEmpty ? 'None' : list.join(', ');
    }
    final str = value.toString().trim();
    return str.isEmpty ? 'Not provided' : str;
  }

  Map<String, dynamic> toMap() => {
    'field_id': fieldId,
    'label': label,
    'type': type.name,
    'value': value,
  };

  factory EventFormAnswer.fromMap(String id, Map<String, dynamic> m) =>
      EventFormAnswer(
        fieldId: (m['field_id'] as String?) ?? id,
        label: (m['label'] as String?) ?? id,
        type: EventFieldType.fromString(m['type'] as String?),
        value: m['value'],
      );
}

class EventRegistration {
  final String id;
  final String eventId;
  final String userId;
  final String userName;
  final String userBatch;
  final String? userRollId;
  final String? userEmail;
  final String? userMobile;
  final String? userAvatarUrl;
  final List<EventGuest> guests;
  final int guestCount;
  final int chargeableGuestCount;
  final Map<String, EventFormAnswer> formAnswers;
  final String? additionalNote;
  final double totalFee;
  final String? bkashTrxId;
  final String paymentStatus; // 'free' | 'pending' | 'verified' | 'rejected'
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final DateTime createdAt;

  const EventRegistration({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.userName,
    required this.userBatch,
    this.userRollId,
    this.userEmail,
    this.userMobile,
    this.userAvatarUrl,
    this.guests = const [],
    this.guestCount = 0,
    this.chargeableGuestCount = 0,
    this.formAnswers = const {},
    this.additionalNote,
    this.totalFee = 0,
    this.bkashTrxId,
    this.paymentStatus = 'pending',
    this.verifiedBy,
    this.verifiedAt,
    required this.createdAt,
  });

  bool get isFree => paymentStatus == 'free';
  bool get isPending => paymentStatus == 'pending';
  bool get isVerified => paymentStatus == 'verified';
  bool get isRejected => paymentStatus == 'rejected';

  String get statusLabel {
    switch (paymentStatus) {
      case 'free':
        return 'Confirmed (Free)';
      case 'verified':
        return 'Verified';
      case 'rejected':
        return 'Rejected';
      default:
        return 'Pending Verification';
    }
  }

  factory EventRegistration.fromMap(Map<String, dynamic> m) {
    final rawAnswers = m['form_answers'] as Map? ?? {};
    final parsedAnswers = <String, EventFormAnswer>{};
    rawAnswers.forEach((k, v) {
      if (v is Map) {
        parsedAnswers[k.toString()] = EventFormAnswer.fromMap(
          k.toString(),
          Map<String, dynamic>.from(v),
        );
      }
    });

    return EventRegistration(
      id: m['id'] as String,
      eventId: m['event_id'] as String,
      userId: m['user_id'] as String,
      userName: (m['user_name'] as String?) ?? '',
      userBatch: (m['user_batch'] as String?) ?? '',
      userRollId: m['user_roll_id'] as String?,
      userEmail: m['user_email'] as String?,
      userMobile: m['user_mobile'] as String?,
      userAvatarUrl: m['user_avatar_url'] as String?,
      guests: (m['guests'] as List? ?? [])
          .map((e) => EventGuest.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      guestCount: (m['guest_count'] as int?) ?? 0,
      chargeableGuestCount: (m['chargeable_guest_count'] as int?) ?? 0,
      formAnswers: parsedAnswers,
      additionalNote: m['additional_note'] as String?,
      totalFee: ((m['total_fee'] as num?) ?? 0).toDouble(),
      bkashTrxId: m['bkash_trx_id'] as String?,
      paymentStatus: (m['payment_status'] as String?) ?? 'pending',
      verifiedBy: m['verified_by'] as String?,
      verifiedAt: m['verified_at'] != null
          ? DateTime.parse(m['verified_at'].toString())
          : null,
      createdAt: m['created_at'] != null
          ? DateTime.parse(m['created_at'].toString())
          : DateTime.now(),
    );
  }
}
