/*
 * @empresa Bigbitbyte
 * @descripción Modelos de datos para el apartado móvil de Proveedor (bookings, chat, entrega/QR y servicios).
 */

class ProviderServiceItem {
  const ProviderServiceItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.isActive,
    this.description,
  });

  factory ProviderServiceItem.fromJson(Map<String, dynamic> json) {
    return ProviderServiceItem(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      description: _nonEmpty(json['description']),
      price: _asDouble(json['price']) ?? 0.0,
      isActive: json['is_active'] == null ? true : _asBool(json['is_active']),
    );
  }

  final int id;
  final String name;
  final String category;
  final String? description;
  final double price;
  final bool isActive;
}

class ProviderProfile {
  const ProviderProfile({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.capacity,
    required this.isListed,
    required this.services,
    this.contactInfo,
    this.description,
  });

  factory ProviderProfile.fromJson(
    Map<String, dynamic> json, {
    List<ProviderServiceItem>? overrideServices,
  }) {
    final rawServices = json['services'];
    final parsedServices = overrideServices ??
        (rawServices is List
            ? rawServices
                .whereType<Map<String, dynamic>>()
                .map(ProviderServiceItem.fromJson)
                .toList(growable: false)
            : const <ProviderServiceItem>[]);

    return ProviderProfile(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? json['business_name']?.toString() ?? 'Proveedor',
      category: json['category']?.toString() ?? '',
      price: _asDouble(json['price']) ?? 0.0,
      capacity: _asInt(json['capacity']) ?? 0,
      contactInfo: _nonEmpty(json['contact_info']),
      description: _nonEmpty(json['description']),
      isListed: json['is_listed'] == null ? true : _asBool(json['is_listed']),
      services: parsedServices,
    );
  }

  final int id;
  final String name;
  final String category;
  final double price;
  final int capacity;
  final String? contactInfo;
  final String? description;
  final bool isListed;
  final List<ProviderServiceItem> services;
}

class ProviderEventInfo {
  const ProviderEventInfo({
    required this.id,
    required this.name,
    required this.category,
    required this.eventDate,
    required this.eventTime,
    required this.guestCount,
    required this.organizerName,
    this.organizerEmail,
    this.venueName,
    this.venueAddress,
  });

  factory ProviderEventInfo.fromJson(Map<String, dynamic> json) {
    return ProviderEventInfo(
      id: _asInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? 'Evento',
      category: json['category']?.toString() ?? '',
      eventDate: json['event_date']?.toString() ?? '',
      eventTime: json['event_time']?.toString() ?? '',
      guestCount: _asInt(json['guest_count']) ?? 0,
      organizerName: json['organizer_name']?.toString() ?? 'Organizador',
      organizerEmail: _nonEmpty(json['organizer_email']),
      venueName: _nonEmpty(json['venue_name']),
      venueAddress: _nonEmpty(json['venue_address']),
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
  final String? venueName;
  final String? venueAddress;
}

class ProviderBookingItem {
  const ProviderBookingItem({
    required this.id,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    required this.subtotal,
    required this.addedBy,
    this.providerServiceId,
  });

  factory ProviderBookingItem.fromJson(Map<String, dynamic> json) {
    final unitPrice = _asDouble(json['unit_price']) ?? 0.0;
    final quantity = _asInt(json['quantity']) ?? 1;
    final subtotal = _asDouble(json['subtotal']) ?? (unitPrice * quantity);

    return ProviderBookingItem(
      id: _asInt(json['id']) ?? 0,
      providerServiceId: _asInt(json['provider_service_id']),
      name: json['name']?.toString() ?? '',
      unitPrice: unitPrice,
      quantity: quantity,
      subtotal: subtotal,
      addedBy: json['added_by']?.toString() ?? 'organizer',
    );
  }

  final int id;
  final int? providerServiceId;
  final String name;
  final double unitPrice;
  final int quantity;
  final double subtotal;
  final String addedBy;
}

class ProviderBookingMessage {
  const ProviderBookingMessage({
    required this.id,
    required this.senderUserId,
    required this.senderName,
    required this.senderRole,
    required this.body,
    required this.createdAt,
  });

  factory ProviderBookingMessage.fromJson(Map<String, dynamic> json) {
    return ProviderBookingMessage(
      id: _asInt(json['id']) ?? 0,
      senderUserId: _asInt(json['sender_user_id']) ?? 0,
      senderName: json['sender_name']?.toString() ?? '',
      senderRole: json['sender_role']?.toString() ?? 'organizer',
      body: json['body']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  final int id;
  final int senderUserId;
  final String senderName;
  final String senderRole;
  final String body;
  final String createdAt;

  bool get isFromProvider => senderRole == 'provider';
}

class ProviderBooking {
  const ProviderBooking({
    required this.id,
    required this.eventId,
    required this.providerId,
    required this.status,
    required this.statusLabel,
    required this.totalAmount,
    required this.noticeExpired,
    required this.canEditItems,
    required this.qrEnabled,
    required this.unreadCount,
    required this.event,
    required this.items,
    this.deliveryDate,
    this.deliveryTime,
    this.deliveryNotes,
    this.minDeliveryDate,
    this.maxDeliveryDate,
    this.noticeDeadline,
    this.qrToken,
    this.qrReason,
    this.provider,
  });

  factory ProviderBooking.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map<String, dynamic>>()
            .map(ProviderBookingItem.fromJson)
            .toList(growable: false)
        : const <ProviderBookingItem>[];

    final providerMap = _asNullableMap(json['provider']);

    return ProviderBooking(
      id: _asInt(json['id']) ?? 0,
      eventId: _asInt(json['event_id']) ?? 0,
      providerId: _asInt(json['provider_id']) ?? 0,
      status: json['status']?.toString() ?? 'pending',
      statusLabel: json['status_label']?.toString() ?? '',
      totalAmount: _asDouble(json['total_amount']) ?? 0.0,
      deliveryDate: _nonEmpty(json['delivery_date']),
      deliveryTime: _nonEmpty(json['delivery_time']),
      deliveryNotes: _nonEmpty(json['delivery_notes']),
      minDeliveryDate: _nonEmpty(json['min_delivery_date']),
      maxDeliveryDate: _nonEmpty(json['max_delivery_date']),
      noticeDeadline: _nonEmpty(json['notice_deadline']),
      noticeExpired: _asBool(json['notice_expired']),
      canEditItems: _asBool(json['can_edit_items']),
      qrEnabled: _asBool(json['qr_enabled']),
      qrToken: _nonEmpty(json['qr_token']),
      qrReason: _nonEmpty(json['qr_reason']),
      unreadCount: _asInt(json['unread_count']) ?? 0,
      provider: providerMap != null ? ProviderProfile.fromJson(providerMap) : null,
      event: ProviderEventInfo.fromJson(_asMap(json['event'])),
      items: items,
    );
  }

  final int id;
  final int eventId;
  final int providerId;
  final String status;
  final String statusLabel;
  final double totalAmount;
  final String? deliveryDate;
  final String? deliveryTime;
  final String? deliveryNotes;
  final String? minDeliveryDate;
  final String? maxDeliveryDate;
  final String? noticeDeadline;
  final bool noticeExpired;
  final bool canEditItems;
  final bool qrEnabled;
  final String? qrToken;
  final String? qrReason;
  final int unreadCount;
  final ProviderProfile? provider;
  final ProviderEventInfo event;
  final List<ProviderBookingItem> items;

  String get itemsSummary {
    if (items.isEmpty) {
      return 'Sin conceptos agregados';
    }
    return items.map((item) => item.name).join(' · ');
  }
}

class ProviderBookingDetail {
  const ProviderBookingDetail({required this.booking, required this.messages});

  factory ProviderBookingDetail.fromJson(Map<String, dynamic> json) {
    final rawMessages = json['messages'];
    final messages = rawMessages is List
        ? rawMessages
            .whereType<Map<String, dynamic>>()
            .map(ProviderBookingMessage.fromJson)
            .toList(growable: false)
        : const <ProviderBookingMessage>[];

    return ProviderBookingDetail(
      booking: ProviderBooking.fromJson(_asMap(json['booking'])),
      messages: messages,
    );
  }

  final ProviderBooking booking;
  final List<ProviderBookingMessage> messages;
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
