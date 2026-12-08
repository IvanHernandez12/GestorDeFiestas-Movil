/*
 * @empresa Bigbitbyte
 * @descripción Modelos de datos para el apartado móvil de Dueño de Salón (eventos, entregas/QR y plano 2D).
 */

class VenueSummaryInfo {
  const VenueSummaryInfo({
    required this.id,
    required this.name,
    required this.address,
    required this.capacity,
    required this.layoutPreset,
  });

  factory VenueSummaryInfo.fromJson(Map<String, dynamic> json) {
    return VenueSummaryInfo(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? 'Mi Salón',
      address: json['address']?.toString() ?? '',
      capacity: _asInt(json['capacity']) ?? 0,
      layoutPreset: json['layout_preset']?.toString() ?? 'classic',
    );
  }

  final int id;
  final String name;
  final String address;
  final int capacity;
  final String layoutPreset;
}

class VenueOwnerEvent {
  const VenueOwnerEvent({
    required this.id,
    required this.name,
    required this.category,
    required this.eventDate,
    required this.eventTime,
    required this.guestCount,
    required this.organizerName,
    required this.detailsAvailable,
    required this.detailsAvailableFrom,
    required this.scheduledDeliveriesCount,
    this.organizerEmail,
    this.rules,
  });

  factory VenueOwnerEvent.fromJson(Map<String, dynamic> json) {
    return VenueOwnerEvent(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? 'Evento',
      category: json['category']?.toString() ?? '',
      eventDate: json['event_date']?.toString() ?? '',
      eventTime: json['event_time']?.toString() ?? '',
      guestCount: _asInt(json['guest_count']) ?? 0,
      organizerName: json['organizer_name']?.toString() ?? 'Organizador',
      organizerEmail: _nonEmpty(json['organizer_email']),
      rules: _nonEmpty(json['rules']),
      detailsAvailable: _asBool(json['details_available']),
      detailsAvailableFrom: json['details_available_from']?.toString() ?? '',
      scheduledDeliveriesCount:
          _asInt(json['scheduled_deliveries_count']) ?? 0,
    );
  }

  final int id;
  final String name;
  final String category;
  final String eventDate;
  final String eventTime;
  final int guestCount;
  final String organizerName;
  final String? organizerEmail;
  final String? rules;
  final bool detailsAvailable;
  final String detailsAvailableFrom;
  final int scheduledDeliveriesCount;
}

class VenueEventsResponse {
  const VenueEventsResponse({required this.venue, required this.events});

  factory VenueEventsResponse.fromJson(Map<String, dynamic> json) {
    final rawEvents = json['events'];
    final events = rawEvents is List
        ? rawEvents
            .whereType<Map<String, dynamic>>()
            .map(VenueOwnerEvent.fromJson)
            .toList(growable: false)
        : const <VenueOwnerEvent>[];

    return VenueEventsResponse(
      venue: VenueSummaryInfo.fromJson(_asMap(json['venue'])),
      events: events,
    );
  }

  final VenueSummaryInfo venue;
  final List<VenueOwnerEvent> events;
}

class VenueDeliveryItem {
  const VenueDeliveryItem({
    required this.bookingId,
    required this.providerId,
    required this.providerName,
    required this.category,
    required this.services,
    required this.isEventDayDelivery,
    required this.canScanToday,
    required this.status,
    required this.statusLabel,
    this.contactInfo,
    this.deliveryDate,
    this.deliveryTime,
    this.deliveryNotes,
    this.deliveredAt,
  });

  factory VenueDeliveryItem.fromJson(Map<String, dynamic> json) {
    final rawServices = json['services'];
    final services = rawServices is List
        ? rawServices.map((e) => e.toString()).where((s) => s.isNotEmpty).toList(growable: false)
        : const <String>[];

    return VenueDeliveryItem(
      bookingId: _asInt(json['booking_id']) ?? 0,
      providerId: _asInt(json['provider_id']) ?? 0,
      providerName: json['provider_name']?.toString() ?? 'Proveedor',
      category: json['category']?.toString() ?? '',
      contactInfo: _nonEmpty(json['contact_info']),
      services: services,
      deliveryDate: _nonEmpty(json['delivery_date']),
      deliveryTime: _nonEmpty(json['delivery_time']),
      deliveryNotes: _nonEmpty(json['delivery_notes']),
      isEventDayDelivery: _asBool(json['is_event_day_delivery']),
      canScanToday: _asBool(json['can_scan_today']),
      status: json['status']?.toString() ?? '',
      statusLabel: json['status_label']?.toString() ?? '',
      deliveredAt: _nonEmpty(json['delivered_at']),
    );
  }

  final int bookingId;
  final int providerId;
  final String providerName;
  final String category;
  final String? contactInfo;
  final List<String> services;
  final String? deliveryDate;
  final String? deliveryTime;
  final String? deliveryNotes;
  final bool isEventDayDelivery;
  final bool canScanToday;
  final String status;
  final String statusLabel;
  final String? deliveredAt;

  bool get isDelivered => status == 'delivered';
}

class FloorPlanSpace {
  const FloorPlanSpace({
    required this.id,
    required this.name,
    required this.type,
    required this.width,
    required this.height,
    required this.positionX,
    required this.positionY,
    required this.floor,
  });

  factory FloorPlanSpace.fromJson(Map<String, dynamic> json) {
    return FloorPlanSpace(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? '',
      type: json['type']?.toString() ?? 'custom',
      width: _asDouble(json['width']) ?? 120.0,
      height: _asDouble(json['height']) ?? 60.0,
      positionX: _asDouble(json['position_x']) ?? 0.0,
      positionY: _asDouble(json['position_y']) ?? 0.0,
      floor: (_asInt(json['floor']) ?? 1).clamp(1, 2),
    );
  }

  final int id;
  final String name;
  final String type;
  final double width;
  final double height;
  final double positionX;
  final double positionY;
  final int floor;
}

class FloorPlanTable {
  const FloorPlanTable({
    required this.id,
    required this.tableNumber,
    required this.capacity,
    required this.shape,
    required this.width,
    required this.height,
    required this.positionX,
    required this.positionY,
    required this.floor,
    this.guestCategoryName,
    this.guestCategoryColor,
  });

  factory FloorPlanTable.fromJson(Map<String, dynamic> json) {
    final categoryMap = _asNullableMap(json['guest_category']);

    return FloorPlanTable(
      id: _asInt(json['id']) ?? 0,
      tableNumber: _asInt(json['table_number']) ?? 0,
      capacity: _asInt(json['capacity']) ?? 8,
      shape: json['shape']?.toString() ?? 'round',
      width: _asDouble(json['width']) ?? 80.0,
      height: _asDouble(json['height']) ?? 80.0,
      positionX: _asDouble(json['position_x']) ?? 0.0,
      positionY: _asDouble(json['position_y']) ?? 0.0,
      floor: (_asInt(json['floor']) ?? 1).clamp(1, 2),
      guestCategoryName: _nonEmpty(categoryMap?['name']),
      guestCategoryColor: _nonEmpty(categoryMap?['color']),
    );
  }

  final int id;
  final int tableNumber;
  final int capacity;
  final String shape;
  final double width;
  final double height;
  final double positionX;
  final double positionY;
  final int floor;
  final String? guestCategoryName;
  final String? guestCategoryColor;

  bool get isRound => shape == 'round';
}

class FloorPlanGuest {
  const FloorPlanGuest({
    required this.id,
    required this.name,
    required this.tableId,
    required this.invitationStatus,
    this.seatNumber,
    this.categoryName,
    this.categoryColor,
  });

  factory FloorPlanGuest.fromJson(Map<String, dynamic> json) {
    final categoryMap = _asNullableMap(json['category']);

    return FloorPlanGuest(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? 'Invitado',
      tableId: _asInt(json['table_id']) ?? 0,
      seatNumber: _asInt(json['seat_number']),
      invitationStatus: json['invitation_status']?.toString() ?? 'pending',
      categoryName: _nonEmpty(categoryMap?['name']),
      categoryColor: _nonEmpty(categoryMap?['color']),
    );
  }

  final int id;
  final String name;
  final int tableId;
  final int? seatNumber;
  final String invitationStatus;
  final String? categoryName;
  final String? categoryColor;
}

class VenueEventLayout {
  const VenueEventLayout({
    required this.canvasWidth,
    required this.layoutPreset,
    required this.isTwoFloors,
    required this.tables,
    required this.spaces,
    required this.guests,
  });

  factory VenueEventLayout.fromJson(Map<String, dynamic> json) {
    final rawTables = json['tables'];
    final rawSpaces = json['spaces'];
    final rawGuests = json['guests'];

    return VenueEventLayout(
      canvasWidth: _asDouble(json['canvas_width']) ?? 900.0,
      layoutPreset: json['layout_preset']?.toString() ?? 'classic',
      isTwoFloors: _asBool(json['is_two_floors']),
      tables: rawTables is List
          ? rawTables
              .whereType<Map<String, dynamic>>()
              .map(FloorPlanTable.fromJson)
              .toList(growable: false)
          : const <FloorPlanTable>[],
      spaces: rawSpaces is List
          ? rawSpaces
              .whereType<Map<String, dynamic>>()
              .map(FloorPlanSpace.fromJson)
              .toList(growable: false)
          : const <FloorPlanSpace>[],
      guests: rawGuests is List
          ? rawGuests
              .whereType<Map<String, dynamic>>()
              .map(FloorPlanGuest.fromJson)
              .toList(growable: false)
          : const <FloorPlanGuest>[],
    );
  }

  final double canvasWidth;
  final String layoutPreset;
  final bool isTwoFloors;
  final List<FloorPlanTable> tables;
  final List<FloorPlanSpace> spaces;
  final List<FloorPlanGuest> guests;
}

class VenueEventDetail {
  const VenueEventDetail({
    required this.venue,
    required this.event,
    required this.detailsAvailable,
    required this.detailsAvailableFrom,
    required this.deliveries,
    this.message,
    this.layout,
  });

  factory VenueEventDetail.fromJson(Map<String, dynamic> json) {
    final rawDeliveries = json['deliveries'];
    final layoutMap = _asNullableMap(json['layout']);

    return VenueEventDetail(
      venue: VenueSummaryInfo.fromJson(_asMap(json['venue'])),
      event: VenueOwnerEvent.fromJson(_asMap(json['event'])),
      detailsAvailable: _asBool(json['details_available']),
      detailsAvailableFrom: json['details_available_from']?.toString() ?? '',
      message: _nonEmpty(json['message']),
      deliveries: rawDeliveries is List
          ? rawDeliveries
              .whereType<Map<String, dynamic>>()
              .map(VenueDeliveryItem.fromJson)
              .toList(growable: false)
          : const <VenueDeliveryItem>[],
      layout: layoutMap != null ? VenueEventLayout.fromJson(layoutMap) : null,
    );
  }

  final VenueSummaryInfo venue;
  final VenueOwnerEvent event;
  final bool detailsAvailable;
  final String detailsAvailableFrom;
  final String? message;
  final List<VenueDeliveryItem> deliveries;
  final VenueEventLayout? layout;
}

class VenueQrScanResult {
  const VenueQrScanResult({required this.message, required this.delivery});

  factory VenueQrScanResult.fromJson(Map<String, dynamic> json) {
    return VenueQrScanResult(
      message: json['message']?.toString() ?? 'Entrega validada correctamente.',
      delivery: VenueDeliveryItem.fromJson(_asMap(json['delivery'])),
    );
  }

  final String message;
  final VenueDeliveryItem delivery;
}

Map<String, dynamic> _asMap(Object? value) {
  return value is Map<String, dynamic> ? value : <String, dynamic>{};
}

Map<String, dynamic>? _asNullableMap(Object? value) {
  return value is Map<String, dynamic> ? value : null;
}

String? _nonEmpty(Object? value) {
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
