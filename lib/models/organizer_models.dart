/*
 * @empresa Bigbitbyte
 * @descripción Modelos de datos para el módulo de organizador / administrador de eventos.
 */

import 'guest_invitation_models.dart';

final RegExp _qrUuidRegex = RegExp(
  r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}',
  caseSensitive: false,
);

/// Extrae un UUID v4/genérico desde texto plano o URL de invitación.
String? extractQrUuid(String raw) {
  final match = _qrUuidRegex.firstMatch(raw.trim());
  return match?.group(0)?.toLowerCase();
}

/// Convierte un color hexadecimal tipo `#F43F5E` en valor ARGB entero.
int? parseHexColorValue(String? hex) {
  if (hex == null) {
    return null;
  }
  var normalized = hex.trim().replaceFirst('#', '');
  if (normalized.length == 6) {
    normalized = 'FF$normalized';
  }
  if (normalized.length != 8) {
    return null;
  }
  return int.tryParse(normalized, radix: 16);
}

class OrganizerUser {
  const OrganizerUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.isActive = true,
    this.provider,
    this.venue,
  });

  factory OrganizerUser.fromJson(Map<String, dynamic> json) {
    final providerMap = _asNullableMap(json['provider']);
    final venueMap = _asNullableMap(json['venue']);

    return OrganizerUser(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? 'Usuario',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString().trim() ?? 'organizer',
      isActive: json['is_active'] == null ? true : _asBool(json['is_active']),
      provider: providerMap != null ? Map<String, dynamic>.from(providerMap) : null,
      venue: venueMap != null ? Map<String, dynamic>.from(venueMap) : null,
    );
  }

  final int id;
  final String name;
  final String email;
  final String role;
  final bool isActive;
  final Map<String, dynamic>? provider;
  final Map<String, dynamic>? venue;

  bool get isProvider => role == 'provider';

  bool get isVenueOwner => role == 'venue_owner';

  bool get isOrganizerOrAdmin => role == 'organizer' || role == 'superadmin';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'email': email,
      'role': role,
      'is_active': isActive,
      if (provider != null) 'provider': provider,
      if (venue != null) 'venue': venue,
    };
  }
}

class OrganizerAuthSession {
  const OrganizerAuthSession({required this.user, required this.token});

  factory OrganizerAuthSession.fromJson(Map<String, dynamic> json) {
    return OrganizerAuthSession(
      user: OrganizerUser.fromJson(_asMap(json['user'])),
      token: json['token']?.toString().trim() ?? '',
    );
  }

  final OrganizerUser user;
  final String token;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'user': user.toJson(), 'token': token};
  }
}

class OrganizerEventPermissions {
  const OrganizerEventPermissions({
    required this.checkIn,
    required this.viewPhotos,
    required this.viewLayout,
  });

  factory OrganizerEventPermissions.fromJson(Map<String, dynamic> json) {
    return OrganizerEventPermissions(
      checkIn: _asBool(json['checkIn'] ?? json['check_in']),
      viewPhotos: _asBool(json['viewPhotos'] ?? json['view_photos']),
      viewLayout: _asBool(json['viewLayout'] ?? json['view_layout']),
    );
  }

  final bool checkIn;
  final bool viewPhotos;
  final bool viewLayout;
}

class OrganizerEvent {
  const OrganizerEvent({
    required this.id,
    required this.name,
    required this.eventDate,
    required this.guestCount,
    required this.phase,
    required this.phaseLabel,
    required this.permissions,
    this.category,
  });

  factory OrganizerEvent.fromJson(Map<String, dynamic> json) {
    return OrganizerEvent(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? 'Evento',
      category: json['category']?.toString(),
      eventDate: json['event_date']?.toString() ?? '',
      guestCount: _asInt(json['guest_count']) ?? 0,
      phase: EventPhase.fromString(json['phase']?.toString()),
      phaseLabel: json['phase_label']?.toString() ?? '',
      permissions: OrganizerEventPermissions.fromJson(
        _asMap(json['permissions']),
      ),
    );
  }

  final int id;
  final String name;
  final String? category;
  final String eventDate;
  final int guestCount;
  final EventPhase phase;
  final String phaseLabel;
  final OrganizerEventPermissions permissions;

  bool get isPlanning => phase == EventPhase.planning;

  bool get isEventDayActive =>
      phase == EventPhase.eventDay && permissions.checkIn;

  bool get isPastAlbumVisible => phase.isAlbumPhase && permissions.viewPhotos;

  /// Calcula el texto del tiempo restante para habilitar el escaneo QR.
  String countdownLabel({DateTime? now}) {
    final parsed = DateTime.tryParse(eventDate.trim());
    if (parsed == null) {
      return 'Disponible el día del evento para escanear QR';
    }

    final reference = now ?? DateTime.now();
    final todayDate = DateTime(reference.year, reference.month, reference.day);
    final eventOnlyDate = DateTime(parsed.year, parsed.month, parsed.day);
    final differenceDays = eventOnlyDate.difference(todayDate).inDays;

    if (differenceDays == 1) {
      return 'Mañana podrás escanear QR';
    }
    if (differenceDays > 1) {
      return 'Faltan $differenceDays días para escanear QR';
    }
    if (differenceDays == 0) {
      return 'Hoy se habilita el escaneo QR';
    }
    return 'Escaneo QR disponible únicamente en la fecha del evento';
  }
}

class OrganizerEventsPartition {
  const OrganizerEventsPartition({
    required this.todayActive,
    required this.upcomingPlanning,
    required this.pastWithAlbum,
  });

  factory OrganizerEventsPartition.fromEvents(List<OrganizerEvent> events) {
    final todayActive = <OrganizerEvent>[];
    final upcomingPlanning = <OrganizerEvent>[];
    final pastWithAlbum = <OrganizerEvent>[];

    for (final event in events) {
      if (event.isEventDayActive) {
        todayActive.add(event);
      } else if (event.isPlanning) {
        upcomingPlanning.add(event);
      } else if (event.isPastAlbumVisible) {
        pastWithAlbum.add(event);
      }
    }

    return OrganizerEventsPartition(
      todayActive: todayActive,
      upcomingPlanning: upcomingPlanning,
      pastWithAlbum: pastWithAlbum,
    );
  }

  final List<OrganizerEvent> todayActive;
  final List<OrganizerEvent> upcomingPlanning;
  final List<OrganizerEvent> pastWithAlbum;

  bool get isEmpty =>
      todayActive.isEmpty && upcomingPlanning.isEmpty && pastWithAlbum.isEmpty;
}

class OrganizerGuestCategory {
  const OrganizerGuestCategory({required this.name, this.id, this.color});

  factory OrganizerGuestCategory.fromJson(Map<String, dynamic> json) {
    return OrganizerGuestCategory(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      color: json['color']?.toString(),
    );
  }

  final int? id;
  final String name;
  final String? color;
}

class OrganizerGuest {
  const OrganizerGuest({
    required this.id,
    required this.name,
    required this.qrToken,
    required this.invitationStatus,
    this.attendedAt,
    this.category,
    this.tableNumber,
    this.seatNumber,
  });

  factory OrganizerGuest.fromJson(Map<String, dynamic> json) {
    final categoryMap = _asNullableMap(json['category']);
    final tableMap = _asNullableMap(json['table']);
    final rawAttendedAt = json['attended_at']?.toString().trim();

    return OrganizerGuest(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? 'Invitado',
      qrToken: json['qr_token']?.toString() ?? '',
      invitationStatus: json['invitation_status']?.toString() ?? 'pending',
      attendedAt: (rawAttendedAt != null && rawAttendedAt.isNotEmpty)
          ? rawAttendedAt
          : null,
      category: categoryMap != null
          ? OrganizerGuestCategory.fromJson(categoryMap)
          : null,
      tableNumber: _asInt(tableMap?['table_number']),
      seatNumber: _asInt(json['seat_number'] ?? tableMap?['seat_number']),
    );
  }

  final int id;
  final String name;
  final String qrToken;
  final String invitationStatus;
  final String? attendedAt;
  final OrganizerGuestCategory? category;
  final int? tableNumber;
  final int? seatNumber;

  bool get hasAttended => attendedAt != null && attendedAt!.isNotEmpty;

  OrganizerGuest copyWith({
    int? id,
    String? name,
    String? qrToken,
    String? invitationStatus,
    String? attendedAt,
    OrganizerGuestCategory? category,
    int? tableNumber,
    int? seatNumber,
  }) {
    return OrganizerGuest(
      id: id ?? this.id,
      name: name ?? this.name,
      qrToken: qrToken ?? this.qrToken,
      invitationStatus: invitationStatus ?? this.invitationStatus,
      attendedAt: attendedAt ?? this.attendedAt,
      category: category ?? this.category,
      tableNumber: tableNumber ?? this.tableNumber,
      seatNumber: seatNumber ?? this.seatNumber,
    );
  }
}

class CheckInQrResult {
  const CheckInQrResult({required this.alreadyCheckedIn, required this.guest});

  factory CheckInQrResult.fromJson(Map<String, dynamic> json) {
    return CheckInQrResult(
      alreadyCheckedIn: _asBool(json['already_checked_in']),
      guest: OrganizerGuest.fromJson(_asMap(json['guest'])),
    );
  }

  final bool alreadyCheckedIn;
  final OrganizerGuest guest;
}

class OrganizerPhotoItem {
  const OrganizerPhotoItem({
    required this.id,
    required this.name,
    required this.url,
    required this.apiUrl,
    this.guestName,
    this.categoryName,
    this.categoryColor,
    this.takenAt,
  });

  factory OrganizerPhotoItem.fromJson(Map<String, dynamic> json) {
    return OrganizerPhotoItem(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? '',
      url: json['url']?.toString().trim() ?? '',
      apiUrl: json['api_url']?.toString().trim() ?? '',
      guestName: _nonEmptyString(json['guest_name']),
      categoryName: _nonEmptyString(json['category_name']),
      categoryColor: _nonEmptyString(json['category_color']),
      takenAt: _nonEmptyString(json['taken_at']),
    );
  }

  final int id;
  final String name;
  final String url;
  final String apiUrl;
  final String? guestName;
  final String? categoryName;
  final String? categoryColor;
  final String? takenAt;

  String get preferredPath => apiUrl.isNotEmpty ? apiUrl : url;
}

class OrganizerAlbumResponse {
  const OrganizerAlbumResponse({required this.limit, required this.photos});

  factory OrganizerAlbumResponse.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'];
    final photos = rawPhotos is List
        ? rawPhotos
              .whereType<Map<String, dynamic>>()
              .map(OrganizerPhotoItem.fromJson)
              .where((photo) => photo.preferredPath.isNotEmpty)
              .toList(growable: false)
        : const <OrganizerPhotoItem>[];

    return OrganizerAlbumResponse(
      limit: _asInt(json['limit']) ?? 200,
      photos: photos,
    );
  }

  final int limit;
  final List<OrganizerPhotoItem> photos;
}

Map<String, dynamic> _asMap(Object? value) {
  return value is Map<String, dynamic> ? value : <String, dynamic>{};
}

Map<String, dynamic>? _asNullableMap(Object? value) {
  return value is Map<String, dynamic> ? value : null;
}

String? _nonEmptyString(Object? value) {
  final str = value?.toString().trim();
  if (str == null || str.isEmpty) {
    return null;
  }
  return str;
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

bool _asBool(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1';
  }
  return false;
}
