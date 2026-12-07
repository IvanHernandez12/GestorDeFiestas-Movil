/*
 * @empresa Bigbitbyte
 * @descripción Modelos de datos para el pase del invitado, cuota de fotos y álbum del evento.
 */

enum EventPhase {
  planning,
  eventDay,
  summary,
  past,
  expired,
  unknown;

  static EventPhase fromString(String? raw) {
    switch (raw?.trim()) {
      case 'planning':
        return EventPhase.planning;
      case 'event_day':
        return EventPhase.eventDay;
      case 'summary':
        return EventPhase.summary;
      case 'past':
        return EventPhase.past;
      case 'expired':
        return EventPhase.expired;
      default:
        return EventPhase.unknown;
    }
  }

  bool get isEventDay => this == EventPhase.eventDay;

  bool get isAlbumPhase =>
      this == EventPhase.summary || this == EventPhase.past;
}

class PhotoQuota {
  const PhotoQuota({
    required this.limitTotal,
    required this.usedTotal,
    required this.remainingTotal,
    required this.cooldownSeconds,
    required this.guestLimit,
    required this.guestUsed,
    required this.guestRemaining,
    required this.cooldownRemainingSeconds,
    required this.hasAnyCheckIn,
  });

  factory PhotoQuota.fromJson(Map<String, dynamic> json) {
    final limitTotal = _asInt(json['limit_total']) ?? 200;
    final usedTotal = _asInt(json['used_total']) ?? 0;
    final remainingTotal =
        _asInt(json['remaining_total']) ??
        (limitTotal - usedTotal).clamp(0, limitTotal);
    final guestLimit = _asInt(json['guest_limit']) ?? 0;
    final guestUsed = _asInt(json['guest_used']) ?? 0;
    final guestRemaining =
        _asInt(json['guest_remaining']) ??
        (guestLimit - guestUsed).clamp(0, guestLimit);

    return PhotoQuota(
      limitTotal: limitTotal,
      usedTotal: usedTotal,
      remainingTotal: remainingTotal,
      cooldownSeconds: _asInt(json['cooldown_seconds']) ?? 45,
      guestLimit: guestLimit,
      guestUsed: guestUsed,
      guestRemaining: guestRemaining,
      cooldownRemainingSeconds:
          (_asInt(json['cooldown_remaining_seconds']) ?? 0).clamp(0, 86400),
      hasAnyCheckIn: _asBool(json['has_any_check_in']),
    );
  }

  final int limitTotal;
  final int usedTotal;
  final int remainingTotal;
  final int cooldownSeconds;
  final int guestLimit;
  final int guestUsed;
  final int guestRemaining;
  final int cooldownRemainingSeconds;
  final bool hasAnyCheckIn;

  PhotoQuota copyWith({
    int? limitTotal,
    int? usedTotal,
    int? remainingTotal,
    int? cooldownSeconds,
    int? guestLimit,
    int? guestUsed,
    int? guestRemaining,
    int? cooldownRemainingSeconds,
    bool? hasAnyCheckIn,
  }) {
    return PhotoQuota(
      limitTotal: limitTotal ?? this.limitTotal,
      usedTotal: usedTotal ?? this.usedTotal,
      remainingTotal: remainingTotal ?? this.remainingTotal,
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      guestLimit: guestLimit ?? this.guestLimit,
      guestUsed: guestUsed ?? this.guestUsed,
      guestRemaining: guestRemaining ?? this.guestRemaining,
      cooldownRemainingSeconds:
          cooldownRemainingSeconds ?? this.cooldownRemainingSeconds,
      hasAnyCheckIn: hasAnyCheckIn ?? this.hasAnyCheckIn,
    );
  }
}

class EventPhotoItem {
  const EventPhotoItem({required this.id, required this.url});

  factory EventPhotoItem.fromJson(Map<String, dynamic> json) {
    return EventPhotoItem(
      id: _asInt(json['id']) ?? 0,
      url: json['url']?.toString().trim() ?? '',
    );
  }

  final int id;
  final String url;
}

class PhotoUploadResult {
  const PhotoUploadResult({required this.message, this.quota});

  factory PhotoUploadResult.fromJson(Map<String, dynamic> json) {
    final quotaMap = _asNullableMap(json['quota']);
    return PhotoUploadResult(
      message: json['message']?.toString().trim().isNotEmpty == true
          ? json['message'].toString().trim()
          : 'Foto recibida.',
      quota: quotaMap != null ? PhotoQuota.fromJson(quotaMap) : null,
    );
  }

  final String message;
  final PhotoQuota? quota;
}

class GuestSummary {
  const GuestSummary({
    required this.name,
    required this.status,
    required this.invitationStatus,
    required this.checkedIn,
    this.id,
    this.category,
    this.categoryColor,
    this.invitationStatusLabel,
  });

  factory GuestSummary.fromJson(Map<String, dynamic> json) {
    final resolvedStatus =
        (json['status'] ?? json['invitation_status'] ?? 'pending').toString();
    final resolvedInvitationStatus =
        (json['invitation_status'] ?? resolvedStatus).toString();

    return GuestSummary(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? 'Invitado',
      status: resolvedStatus,
      category: json['category']?.toString(),
      categoryColor: json['category_color']?.toString(),
      invitationStatus: resolvedInvitationStatus,
      invitationStatusLabel: json['invitation_status_label']?.toString(),
      checkedIn: _asBool(json['checked_in']),
    );
  }

  final int? id;
  final String name;
  final String status;
  final String? category;
  final String? categoryColor;
  final String invitationStatus;
  final String? invitationStatusLabel;
  final bool checkedIn;

  GuestSummary copyWith({
    int? id,
    String? name,
    String? status,
    String? category,
    String? categoryColor,
    String? invitationStatus,
    String? invitationStatusLabel,
    bool? checkedIn,
  }) {
    return GuestSummary(
      id: id ?? this.id,
      name: name ?? this.name,
      status: status ?? this.status,
      category: category ?? this.category,
      categoryColor: categoryColor ?? this.categoryColor,
      invitationStatus: invitationStatus ?? this.invitationStatus,
      invitationStatusLabel:
          invitationStatusLabel ?? this.invitationStatusLabel,
      checkedIn: checkedIn ?? this.checkedIn,
    );
  }
}

class ReservationSummary {
  const ReservationSummary({this.tableNumber, this.seatNumber});

  factory ReservationSummary.fromJson(Map<String, dynamic> json) {
    return ReservationSummary(
      tableNumber: _asInt(json['table_number']),
      seatNumber: _asInt(json['seat_number']),
    );
  }

  final int? tableNumber;
  final int? seatNumber;

  bool get hasAssignment => tableNumber != null || seatNumber != null;
}

class EventSummary {
  const EventSummary({
    required this.name,
    required this.rules,
    required this.phase,
    this.id,
    this.publicUuid,
    this.date,
  });

  factory EventSummary.fromJson(Map<String, dynamic> json) {
    return EventSummary(
      id: _asInt(json['id']),
      publicUuid: json['public_uuid']?.toString(),
      name: json['name']?.toString() ?? 'Evento',
      date: json['date']?.toString(),
      rules: json['rules']?.toString().trim() ?? '',
      phase: EventPhase.fromString(json['phase']?.toString()),
    );
  }

  final int? id;
  final String? publicUuid;
  final String name;
  final String? date;
  final String rules;
  final EventPhase phase;
}

class VenueSummary {
  const VenueSummary({
    required this.name,
    required this.address,
    this.lat,
    this.lng,
  });

  factory VenueSummary.fromJson(Map<String, dynamic> json) {
    return VenueSummary(
      name: json['name']?.toString() ?? 'Salón por confirmar',
      address: json['address']?.toString() ?? '',
      lat: _asDouble(json['lat']),
      lng: _asDouble(json['lng']),
    );
  }

  final String name;
  final String address;
  final double? lat;
  final double? lng;

  bool get hasCoordinates => lat != null && lng != null;
}

class GuestInvitationPass {
  const GuestInvitationPass({
    required this.guest,
    required this.event,
    required this.venue,
    required this.checkedIn,
    required this.canUploadPhotos,
    required this.canViewPhotos,
    this.reservation,
    this.photoQuota,
  });

  factory GuestInvitationPass.fromJson(Map<String, dynamic> json) {
    final guest = GuestSummary.fromJson(_asMap(json['guest']));
    final checkedIn = _asNullableBool(json['checked_in']) ?? guest.checkedIn;
    final reservationMap = _asNullableMap(json['reservation']);
    final quotaMap = _asNullableMap(json['photo_quota']);

    return GuestInvitationPass(
      guest: guest.checkedIn == checkedIn
          ? guest
          : guest.copyWith(checkedIn: checkedIn),
      event: EventSummary.fromJson(_asMap(json['event'])),
      venue: VenueSummary.fromJson(_asMap(json['venue'])),
      reservation: reservationMap != null
          ? ReservationSummary.fromJson(reservationMap)
          : null,
      checkedIn: checkedIn,
      canUploadPhotos: _asBool(json['can_upload_photos']),
      canViewPhotos: _asBool(json['can_view_photos']),
      photoQuota: quotaMap != null ? PhotoQuota.fromJson(quotaMap) : null,
    );
  }

  final GuestSummary guest;
  final EventSummary event;
  final VenueSummary venue;
  final ReservationSummary? reservation;
  final bool checkedIn;
  final bool canUploadPhotos;
  final bool canViewPhotos;
  final PhotoQuota? photoQuota;

  GuestInvitationPass copyWith({
    GuestSummary? guest,
    EventSummary? event,
    VenueSummary? venue,
    ReservationSummary? reservation,
    bool? checkedIn,
    bool? canUploadPhotos,
    bool? canViewPhotos,
    PhotoQuota? photoQuota,
    bool clearPhotoQuota = false,
  }) {
    return GuestInvitationPass(
      guest: guest ?? this.guest,
      event: event ?? this.event,
      venue: venue ?? this.venue,
      reservation: reservation ?? this.reservation,
      checkedIn: checkedIn ?? this.checkedIn,
      canUploadPhotos: canUploadPhotos ?? this.canUploadPhotos,
      canViewPhotos: canViewPhotos ?? this.canViewPhotos,
      photoQuota: clearPhotoQuota ? null : (photoQuota ?? this.photoQuota),
    );
  }
}

Map<String, dynamic> _asMap(Object? value) {
  return value is Map<String, dynamic> ? value : <String, dynamic>{};
}

Map<String, dynamic>? _asNullableMap(Object? value) {
  return value is Map<String, dynamic> ? value : null;
}

int? _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

double? _asDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.trim());
  }
  return null;
}

bool _asBool(Object? value) {
  return _asNullableBool(value) ?? false;
}

bool? _asNullableBool(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') {
      return true;
    }
    if (normalized == 'false' || normalized == '0') {
      return false;
    }
  }
  return null;
}
