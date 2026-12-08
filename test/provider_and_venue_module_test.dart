/*
 * @empresa Bigbitbyte
 * @descripción Pruebas unitarias y de widgets para los apartados de Proveedor y Dueño de Salón.
 */

import 'dart:convert';

import 'package:bigbitbyte_app/models/organizer_models.dart';
import 'package:bigbitbyte_app/models/provider_models.dart';
import 'package:bigbitbyte_app/models/venue_owner_models.dart';
import 'package:bigbitbyte_app/screens/auth/role_router.dart';
import 'package:bigbitbyte_app/screens/organizer/organizer_events_screen.dart';
import 'package:bigbitbyte_app/screens/provider/provider_booking_detail_screen.dart';
import 'package:bigbitbyte_app/screens/provider/provider_home_screen.dart';
import 'package:bigbitbyte_app/screens/venue/venue_event_detail_screen.dart';
import 'package:bigbitbyte_app/screens/venue/venue_owner_events_screen.dart';
import 'package:bigbitbyte_app/services/api_service.dart';
import 'package:bigbitbyte_app/services/organizer_api_service.dart';
import 'package:bigbitbyte_app/services/organizer_session_service.dart';
import 'package:bigbitbyte_app/services/provider_api_service.dart';
import 'package:bigbitbyte_app/services/venue_owner_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

class _FakeProviderApiService extends ProviderApiService {
  _FakeProviderApiService({
    this.bookings = const <ProviderBooking>[],
    this.services = const <ProviderServiceItem>[],
    this.detail,
  });

  List<ProviderBooking> bookings;
  List<ProviderServiceItem> services;
  ProviderBookingDetail? detail;
  int sendMessageCalls = 0;
  int createServiceCalls = 0;

  @override
  Future<ProviderServiceItem> createService(
    String token, {
    required String name,
    required String category,
    required double price,
    String? description,
    bool isActive = true,
  }) async {
    createServiceCalls += 1;
    final created = ProviderServiceItem(
      id: 99,
      name: name,
      category: category,
      description: description,
      price: price,
      isActive: isActive,
    );
    services = <ProviderServiceItem>[...services, created];
    return created;
  }

  @override
  Future<List<ProviderBooking>> fetchBookings(String token) async => bookings;

  @override
  Future<List<ProviderServiceItem>> fetchServices(String token) async =>
      services;

  @override
  Future<ProviderProfile> fetchProfile(String token) async {
    return ProviderProfile(
      id: 11,
      name: 'Banquetes Imperial',
      category: 'Banquete',
      price: 10000,
      capacity: 180,
      isListed: true,
      services: services,
    );
  }

  @override
  Future<ProviderBookingDetail> fetchBookingDetail(
    String token,
    int bookingId,
  ) async {
    return detail!;
  }

  @override
  Future<ProviderBookingMessage> sendMessage(
    String token,
    int bookingId,
    String bodyText,
  ) async {
    sendMessageCalls += 1;
    return ProviderBookingMessage(
      id: 99,
      senderUserId: 32,
      senderName: 'Carlos Ramírez',
      senderRole: 'provider',
      body: bodyText,
      createdAt: '2026-12-07 21:30',
    );
  }
}

class _FakeVenueOwnerApiService extends VenueOwnerApiService {
  _FakeVenueOwnerApiService({this.eventsResponse, this.eventDetail});

  VenueEventsResponse? eventsResponse;
  VenueEventDetail? eventDetail;
  int scanCalls = 0;

  @override
  Future<VenueEventsResponse> fetchEvents(String token) async => eventsResponse!;

  @override
  Future<VenueEventDetail> fetchEventDetail(String token, int eventId) async =>
      eventDetail!;

  @override
  Future<VenueQrScanResult> scanProviderQr(
    String token,
    int eventId,
    String qrToken,
  ) async {
    scanCalls += 1;
    return VenueQrScanResult(
      message: 'Entrega validada correctamente: Banquetes Imperial.',
      delivery: VenueDeliveryItem.fromJson(<String, dynamic>{
        'booking_id': 5,
        'provider_id': 11,
        'provider_name': 'Banquetes Imperial',
        'category': 'Banquete',
        'services': <String>['Menú 3 tiempos'],
        'delivery_date': '2026-12-19',
        'delivery_time': '11:00',
        'is_event_day_delivery': false,
        'can_scan_today': false,
        'status': 'delivered',
        'status_label': 'Entregado y validado',
        'delivered_at': '2026-12-19 11:05',
      }),
    );
  }
}

void main() {
  group('Enrutamiento por rol y servicios REST', () {
    test('buildScreenForSession redirige según user.role', () {
      const organizerSession = OrganizerAuthSession(
        user: OrganizerUser(
          id: 1,
          name: 'Org',
          email: 'org@test.com',
          role: 'organizer',
        ),
        token: 't1',
      );
      const providerSession = OrganizerAuthSession(
        user: OrganizerUser(
          id: 2,
          name: 'Prov',
          email: 'prov@test.com',
          role: 'provider',
        ),
        token: 't2',
      );
      const venueSession = OrganizerAuthSession(
        user: OrganizerUser(
          id: 3,
          name: 'Venue',
          email: 'venue@test.com',
          role: 'venue_owner',
        ),
        token: 't3',
      );

      expect(
        buildScreenForSession(organizerSession),
        isA<OrganizerEventsScreen>(),
      );
      expect(buildScreenForSession(providerSession), isA<ProviderHomeScreen>());
      expect(
        buildScreenForSession(venueSession),
        isA<VenueOwnerEventsScreen>(),
      );
    });

    test('ProviderApiService maneja deleteService 422', () async {
      final client = MockClient((request) async {
        expect(request.method, 'DELETE');
        expect(request.url.path, '/api/provider/services/1');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message':
                'Debes conservar al menos un servicio registrado en tu catálogo.',
          }),
          422,
        );
      });

      final api = ProviderApiService(
        client: client,
        baseUrl: 'http://localhost:8000/api',
      );
      addTearDown(api.dispose);

      await expectLater(
        api.deleteService('token', 1),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.message, 'message', contains('al menos un')),
        ),
      );
    });

    test('VenueOwnerApiService extrae errors.qr_token[0] en 422', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/venue/events/72/scan-provider-qr');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Validation failed',
            'errors': <String, dynamic>{
              'qr_token': <String>['Este código QR ya fue escaneado.'],
            },
          }),
          422,
        );
      });

      final api = VenueOwnerApiService(
        client: client,
        baseUrl: 'http://localhost:8000/api',
      );
      addTearDown(api.dispose);

      await expectLater(
        api.scanProviderQr('token', 72, '550e8400-e29b-41d4-a716-446655440000'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having(
                (e) => e.message,
                'message',
                'Este código QR ya fue escaneado.',
              ),
        ),
      );
    });
  });

  group('Apartado Proveedor', () {
    const providerSession = OrganizerAuthSession(
      user: OrganizerUser(
        id: 32,
        name: 'Carlos Ramírez',
        email: 'proveedor1@demo.bigbitbyte.test',
        role: 'provider',
      ),
      token: '1|prov-token',
    );

    testWidgets(
      'ProviderHomeScreen tiene exactamente 2 pestañas y navega al detalle',
      (WidgetTester tester) async {
        final booking = ProviderBooking.fromJson(<String, dynamic>{
          'id': 5,
          'event_id': 72,
          'provider_id': 11,
          'status': 'confirmed',
          'status_label': 'Confirmado por proveedor (listo para pago)',
          'total_amount': 12500.0,
          'unread_count': 2,
          'can_edit_items': true,
          'qr_enabled': false,
          'event': <String, dynamic>{
            'id': 72,
            'name': 'Boda Imperial',
            'category': 'Boda',
            'event_date': '2026-12-20',
            'event_time': '19:30',
            'guest_count': 40,
            'organizer_name': 'Ana Organizadora',
            'venue_name': 'Salón Real Metepec',
          },
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'name': 'Menú 3 tiempos',
              'unit_price': 12500.0,
              'quantity': 1,
              'subtotal': 12500.0,
              'added_by': 'organizer',
            },
          ],
        });

        final fakeApi = _FakeProviderApiService(
          bookings: <ProviderBooking>[booking],
          services: const <ProviderServiceItem>[
            ProviderServiceItem(
              id: 1,
              name: 'Menú 3 tiempos',
              category: 'Banquete',
              price: 12500,
              isActive: true,
            ),
          ],
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<ProviderApiService>.value(value: fakeApi),
              Provider<OrganizerApiService>.value(value: OrganizerApiService()),
              Provider<OrganizerSessionService>.value(
                value: OrganizerSessionService(),
              ),
            ],
            child: const MaterialApp(
              home: ProviderHomeScreen(session: providerSession),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationDestination), findsNWidgets(2));
        expect(find.text('Boda Imperial'), findsOneWidget);
        expect(find.text('2 nuevos'), findsOneWidget);

        await tester.tap(find.text('Mis servicios y precios'));
        await tester.pumpAndSettle();

        expect(find.text('Menú 3 tiempos'), findsOneWidget);
        expect(find.text('Nuevo servicio'), findsOneWidget);

        await tester.tap(find.text('Nuevo servicio'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(
            TextFormField,
            'Nombre del servicio o paquete',
          ),
          'Mesa de postres',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Precio (MXN)'),
          '4200',
        );
        await tester.tap(find.text('Guardar'));
        await tester.pumpAndSettle();

        expect(fakeApi.createServiceCalls, 1);
        expect(find.text('Mesa de postres'), findsOneWidget);
      },
    );

    testWidgets(
      'ProviderBookingDetailScreen muestra QR cuando qr_enabled == true y envía mensajes',
      (WidgetTester tester) async {
        final detail = ProviderBookingDetail.fromJson(<String, dynamic>{
          'booking': <String, dynamic>{
            'id': 5,
            'event_id': 72,
            'provider_id': 11,
            'status': 'paid',
            'status_label': 'Pagado · QR listo para entrega',
            'total_amount': 12500.0,
            'delivery_date': '2026-12-19',
            'delivery_time': '11:00',
            'min_delivery_date': '2026-12-13',
            'max_delivery_date': '2026-12-20',
            'notice_deadline': '2026-12-13',
            'notice_expired': false,
            'can_edit_items': false,
            'qr_enabled': true,
            'qr_token': '550e8400-e29b-41d4-a716-446655440000',
            'unread_count': 0,
            'event': <String, dynamic>{
              'id': 72,
              'name': 'Boda Imperial',
              'category': 'Boda',
              'event_date': '2026-12-20',
              'event_time': '19:30',
              'guest_count': 40,
              'organizer_name': 'Ana Organizadora',
            },
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 1,
                'name': 'Menú 3 tiempos',
                'unit_price': 12500.0,
                'quantity': 1,
                'subtotal': 12500.0,
                'added_by': 'organizer',
              },
            ],
          },
          'messages': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'sender_user_id': 10,
              'sender_name': 'Ana Organizadora',
              'sender_role': 'organizer',
              'body': 'Hola, los esperamos a las 11:00.',
              'created_at': '2026-12-07 19:15',
            },
          ],
        });

        final fakeApi = _FakeProviderApiService(detail: detail);

        await tester.pumpWidget(
          Provider<ProviderApiService>.value(
            value: fakeApi,
            child: const MaterialApp(
              home: ProviderBookingDetailScreen(
                session: providerSession,
                bookingId: 5,
                enablePolling: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Mostrar mi QR de entrega'));
        await tester.pumpAndSettle();

        expect(find.byType(QrImageView), findsOneWidget);
        await tester.tap(find.text('Cerrar'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byIcon(Icons.send),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Escribe un mensaje...'),
          'Confirmado, ahí estaremos.',
        );
        await tester.tap(find.byIcon(Icons.send));
        await tester.pumpAndSettle();

        expect(fakeApi.sendMessageCalls, 1);
        expect(find.text('Confirmado, ahí estaremos.'), findsOneWidget);
      },
    );
  });

  group('Apartado Dueño de Salón', () {
    const venueSession = OrganizerAuthSession(
      user: OrganizerUser(
        id: 40,
        name: 'Dueño Quinta',
        email: 'salon1@demo.bigbitbyte.test',
        role: 'venue_owner',
      ),
      token: '1|venue-token',
    );

    final sampleEvent = VenueOwnerEvent.fromJson(<String, dynamic>{
      'id': 72,
      'name': 'Boda Imperial',
      'category': 'Boda',
      'event_date': '2026-12-20',
      'event_time': '19:30',
      'guest_count': 140,
      'organizer_name': 'Ana Organizadora',
      'details_available': true,
      'details_available_from': '2026-12-13',
      'scheduled_deliveries_count': 1,
    });

    testWidgets(
      'VenueOwnerEventsScreen muestra tarjetas con fecha, hora y botón Extender detalles del evento',
      (WidgetTester tester) async {
        final fakeApi = _FakeVenueOwnerApiService(
          eventsResponse: VenueEventsResponse(
            venue: const VenueSummaryInfo(
              id: 6,
              name: 'Quinta Santa Teresa',
              address: 'Metepec',
              capacity: 180,
              layoutPreset: 'two_floors',
            ),
            events: <VenueOwnerEvent>[sampleEvent],
          ),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<VenueOwnerApiService>.value(value: fakeApi),
              Provider<OrganizerApiService>.value(value: OrganizerApiService()),
              Provider<OrganizerSessionService>.value(
                value: OrganizerSessionService(),
              ),
            ],
            child: const MaterialApp(
              home: VenueOwnerEventsScreen(session: venueSession),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Quinta Santa Teresa'), findsNWidgets(2));
        expect(find.text('2026-12-20 · 19:30'), findsOneWidget);
        expect(find.text('Boda Imperial'), findsOneWidget);
        expect(find.text('Extender detalles del evento'), findsOneWidget);
      },
    );

    testWidgets(
      'VenueEventDetailScreen muestra candado si details_available == false',
      (WidgetTester tester) async {
        final fakeApi = _FakeVenueOwnerApiService(
          eventDetail: VenueEventDetail.fromJson(<String, dynamic>{
            'venue': <String, dynamic>{
              'id': 6,
              'name': 'Quinta Santa Teresa',
              'address': 'Metepec',
              'capacity': 180,
              'layout_preset': 'two_floors',
            },
            'event': <String, dynamic>{
              'id': 72,
              'name': 'Boda Imperial',
              'category': 'Boda',
              'event_date': '2026-12-20',
              'event_time': '19:30',
              'guest_count': 140,
              'organizer_name': 'Ana Organizadora',
            },
            'details_available': false,
            'details_available_from': '2026-12-13',
            'message': 'Disponible a partir del 13/12/2026.',
            'deliveries': const <Object>[],
            'layout': null,
          }),
        );

        await tester.pumpWidget(
          Provider<VenueOwnerApiService>.value(
            value: fakeApi,
            child: MaterialApp(
              home: VenueEventDetailScreen(
                session: venueSession,
                event: sampleEvent,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.lock_outline), findsOneWidget);
        expect(
          find.text('Disponible a partir del 13/12/2026.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'VenueEventDetailScreen escanea QR de proveedor y renderiza plano 2D con 2 pisos',
      (WidgetTester tester) async {
        final fakeApi = _FakeVenueOwnerApiService(
          eventDetail: VenueEventDetail.fromJson(<String, dynamic>{
            'venue': <String, dynamic>{
              'id': 6,
              'name': 'Quinta Santa Teresa',
              'address': 'Metepec',
              'capacity': 180,
              'layout_preset': 'two_floors',
            },
            'event': <String, dynamic>{
              'id': 72,
              'name': 'Boda Imperial',
              'category': 'Boda',
              'event_date': '2026-12-20',
              'event_time': '19:30',
              'guest_count': 140,
              'organizer_name': 'Ana Organizadora',
            },
            'details_available': true,
            'details_available_from': '2026-12-13',
            'deliveries': <Map<String, dynamic>>[
              <String, dynamic>{
                'booking_id': 5,
                'provider_id': 11,
                'provider_name': 'Banquetes Imperial',
                'category': 'Banquete',
                'services': <String>['Menú 3 tiempos'],
                'delivery_date': '2026-12-19',
                'delivery_time': '11:00',
                'is_event_day_delivery': false,
                'can_scan_today': true,
                'status': 'paid',
                'status_label': 'Programado · Listo para recibir',
              },
            ],
            'layout': <String, dynamic>{
              'canvas_width': 900,
              'layout_preset': 'two_floors',
              'is_two_floors': true,
              'spaces': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 1,
                  'name': 'ESCENARIO',
                  'type': 'main_stage',
                  'width': 300,
                  'height': 54,
                  'position_x': 450,
                  'position_y': 51,
                  'floor': 1,
                },
              ],
              'tables': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 10,
                  'table_number': 1,
                  'capacity': 4,
                  'shape': 'round',
                  'width': 80,
                  'height': 80,
                  'position_x': 200,
                  'position_y': 200,
                  'floor': 1,
                },
              ],
              'guests': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 50,
                  'name': 'Lucía Torres',
                  'table_id': 10,
                  'seat_number': 1,
                  'invitation_status': 'confirmed',
                },
              ],
            },
          }),
        );

        await tester.pumpWidget(
          Provider<VenueOwnerApiService>.value(
            value: fakeApi,
            child: MaterialApp(
              home: VenueEventDetailScreen(
                session: venueSession,
                event: sampleEvent,
                pickProviderQr: (_) async =>
                    '550e8400-e29b-41d4-a716-446655440000',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Banquetes Imperial'), findsOneWidget);
        expect(find.text('Entrega: 2026-12-19 11:00'), findsOneWidget);

        await tester.tap(find.text('Escanear QR de proveedor'));
        await tester.pumpAndSettle();

        expect(fakeApi.scanCalls, 1);
        expect(find.text('Entrega validada'), findsOneWidget);
        await tester.tap(find.text('Aceptar'));
        await tester.pumpAndSettle();

        // Cambiar a Opción 2: Acomodo de mesas y sillas
        await tester.tap(find.text('Acomodo de mesas'));
        await tester.pumpAndSettle();

        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(find.text('P1'), findsOneWidget);
        expect(find.text('P2'), findsOneWidget);
        expect(find.text('ESCENARIO'), findsOneWidget);
        expect(find.text('M1'), findsOneWidget);

        await tester.tap(find.text('1'));
        await tester.pumpAndSettle();

        expect(find.text('Mesa 1 · Silla 1'), findsOneWidget);
        expect(find.text('Lucía Torres'), findsOneWidget);
      },
    );
  });
}
