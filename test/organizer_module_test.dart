/*
 * @empresa Bigbitbyte
 * @descripción Pruebas unitarias y de widgets para el módulo de Organizador / Administrador.
 */

import 'dart:convert';

import 'package:bigbitbyte_app/models/guest_invitation_models.dart';
import 'package:bigbitbyte_app/models/organizer_models.dart';
import 'package:bigbitbyte_app/screens/home_screen.dart';
import 'package:bigbitbyte_app/screens/organizer/organizer_event_album_screen.dart';
import 'package:bigbitbyte_app/screens/organizer/organizer_event_day_screen.dart';
import 'package:bigbitbyte_app/screens/organizer/organizer_events_screen.dart';
import 'package:bigbitbyte_app/screens/organizer/organizer_login_screen.dart';
import 'package:bigbitbyte_app/services/api_service.dart';
import 'package:bigbitbyte_app/services/organizer_api_service.dart';
import 'package:bigbitbyte_app/services/organizer_session_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOrganizerApiService extends OrganizerApiService {
  _FakeOrganizerApiService({
    this.eventsToReturn = const <OrganizerEvent>[],
    this.guestsToReturn = const <OrganizerGuest>[],
    this.checkInHandler,
    this.albumToReturn,
  });

  List<OrganizerEvent> eventsToReturn;
  List<OrganizerGuest> guestsToReturn;
  Future<CheckInQrResult> Function(String token, int eventId, String qrToken)?
  checkInHandler;
  OrganizerAlbumResponse? albumToReturn;

  int fetchEventsCalls = 0;
  int fetchGuestsCalls = 0;
  int fetchPhotosCalls = 0;

  @override
  Future<List<OrganizerEvent>> fetchEvents(String token) async {
    fetchEventsCalls += 1;
    return eventsToReturn;
  }

  @override
  Future<List<OrganizerGuest>> fetchEventGuests(
    String token,
    int eventId,
  ) async {
    fetchGuestsCalls += 1;
    return guestsToReturn;
  }

  @override
  Future<CheckInQrResult> checkInQr(
    String token,
    int eventId,
    String qrToken,
  ) async {
    if (checkInHandler != null) {
      return checkInHandler!(token, eventId, qrToken);
    }
    throw const ApiException('No configurado', statusCode: 500);
  }

  @override
  Future<OrganizerAlbumResponse> fetchEventPhotos(
    String token,
    int eventId,
  ) async {
    fetchPhotosCalls += 1;
    return albumToReturn ??
        const OrganizerAlbumResponse(
          limit: 200,
          photos: <OrganizerPhotoItem>[],
        );
  }
}

void main() {
  group('Modelos, UUID y clasificación de eventos del organizador', () {
    test('extractQrUuid extrae UUID desde texto plano o URL', () {
      expect(
        extractQrUuid('550e8400-e29b-41d4-a716-446655440000'),
        '550e8400-e29b-41d4-a716-446655440000',
      );
      expect(
        extractQrUuid(
          'https://gestordefiestas.mx/invitacion/550E8400-E29B-41D4-A716-446655440000/',
        ),
        '550e8400-e29b-41d4-a716-446655440000',
      );
      expect(extractQrUuid('codigo-sin-uuid'), isNull);
    });

    test('OrganizerEvent.countdownLabel calcula días restantes', () {
      const eventTomorrow = OrganizerEvent(
        id: 1,
        name: 'Evento Mañana',
        eventDate: '2026-12-07',
        guestCount: 50,
        phase: EventPhase.planning,
        phaseLabel: 'Planeación',
        permissions: OrganizerEventPermissions(
          checkIn: false,
          viewPhotos: false,
          viewLayout: true,
        ),
      );
      const eventFiveDays = OrganizerEvent(
        id: 2,
        name: 'Evento Futuro',
        eventDate: '2026-12-11',
        guestCount: 80,
        phase: EventPhase.planning,
        phaseLabel: 'Planeación',
        permissions: OrganizerEventPermissions(
          checkIn: false,
          viewPhotos: false,
          viewLayout: true,
        ),
      );

      final reference = DateTime(2026, 12, 6, 18, 0);
      expect(
        eventTomorrow.countdownLabel(now: reference),
        'Mañana podrás escanear QR',
      );
      expect(
        eventFiveDays.countdownLabel(now: reference),
        'Faltan 5 días para escanear QR',
      );
    });

    test(
      'OrganizerEventsPartition filtra por etapa y oculta pasados sin viewPhotos',
      () {
        final events = <OrganizerEvent>[
          OrganizerEvent.fromJson(<String, dynamic>{
            'id': 1,
            'name': 'Planeación',
            'event_date': '2026-12-20',
            'guest_count': 100,
            'phase': 'planning',
            'phase_label': 'Planeación',
            'permissions': <String, dynamic>{
              'checkIn': false,
              'viewPhotos': false,
              'viewLayout': true,
            },
          }),
          OrganizerEvent.fromJson(<String, dynamic>{
            'id': 2,
            'name': 'Hoy Activo',
            'event_date': '2026-12-06',
            'guest_count': 120,
            'phase': 'event_day',
            'phase_label': 'Día del evento',
            'permissions': <String, dynamic>{
              'checkIn': true,
              'viewPhotos': false,
              'viewLayout': true,
            },
          }),
          OrganizerEvent.fromJson(<String, dynamic>{
            'id': 3,
            'name': 'Pasado Con Álbum',
            'event_date': '2026-12-01',
            'guest_count': 80,
            'phase': 'summary',
            'phase_label': 'Resumen',
            'permissions': <String, dynamic>{
              'checkIn': false,
              'viewPhotos': true,
              'viewLayout': true,
            },
          }),
          OrganizerEvent.fromJson(<String, dynamic>{
            'id': 4,
            'name': 'Pasado Sin Álbum',
            'event_date': '2026-11-30',
            'guest_count': 60,
            'phase': 'past',
            'phase_label': 'Pasado',
            'permissions': <String, dynamic>{
              'checkIn': false,
              'viewPhotos': false,
              'viewLayout': true,
            },
          }),
        ];

        final partition = OrganizerEventsPartition.fromEvents(events);

        expect(partition.upcomingPlanning.map((e) => e.id), <int>[1]);
        expect(partition.todayActive.map((e) => e.id), <int>[2]);
        expect(partition.pastWithAlbum.map((e) => e.id), <int>[3]);
      },
    );
  });

  group('OrganizerSessionService y OrganizerApiService', () {
    test('guarda, carga y limpia la sesión en SharedPreferences', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final service = OrganizerSessionService();

      expect(await service.loadSession(), isNull);

      const session = OrganizerAuthSession(
        user: OrganizerUser(
          id: 1,
          name: 'Organizador',
          email: 'org@bigbitbyte.com',
          role: 'organizer',
        ),
        token: '1|token-abc',
      );
      await service.saveSession(session);

      final loaded = await service.loadSession();
      expect(loaded, isNotNull);
      expect(loaded!.token, '1|token-abc');
      expect(loaded.user.name, 'Organizador');

      await service.clearSession();
      expect(await service.loadSession(), isNull);
    });

    test('login envía credenciales y maneja 401/403', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/auth/login');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['password'] == 'ok') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'user': <String, dynamic>{
                'id': 1,
                'name': 'Admin',
                'email': body['email'],
                'role': 'organizer',
              },
              'token': '1|secret',
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{'message': 'Credenciales inválidas.'}),
          401,
        );
      });

      final api = OrganizerApiService(
        client: client,
        baseUrl: 'http://localhost:8000/api',
      );
      addTearDown(api.dispose);

      final session = await api.login(email: 'a@b.com', password: 'ok');
      expect(session.token, '1|secret');
      expect(session.user.name, 'Admin');

      await expectLater(
        api.login(email: 'a@b.com', password: 'bad'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });

    test('checkInQr envía Authorization Bearer y parsea respuesta 200', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/events/5/check-in-qr');
        expect(request.headers['Authorization'], 'Bearer 1|secret');
        expect(request.headers['Accept'], 'application/json');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'already_checked_in': false,
            'guest': <String, dynamic>{
              'id': 12,
              'name': 'José',
              'attended_at': '2026-12-20T19:15:00Z',
              'category': <String, dynamic>{
                'name': 'Familia',
                'color': '#F43F5E',
              },
              'table': <String, dynamic>{'table_number': 4},
              'seat_number': 2,
            },
          }),
          200,
        );
      });

      final api = OrganizerApiService(
        client: client,
        baseUrl: 'http://localhost:8000/api',
      );
      addTearDown(api.dispose);

      final result = await api.checkInQr(
        '1|secret',
        5,
        '550e8400-e29b-41d4-a716-446655440000',
      );

      expect(result.alreadyCheckedIn, isFalse);
      expect(result.guest.name, 'José');
      expect(result.guest.hasAttended, isTrue);
      expect(result.guest.tableNumber, 4);
      expect(result.guest.seatNumber, 2);
    });
  });

  group('Pantallas de Organizador', () {
    const testSession = OrganizerAuthSession(
      user: OrganizerUser(
        id: 1,
        name: 'Laura Admin',
        email: 'laura@bigbitbyte.com',
        role: 'organizer',
      ),
      token: '1|bearer-token',
    );

    testWidgets(
      'HomeScreen redirige directo a eventos si hay sesión guardada y a login si no hay sesión',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final sessionService = OrganizerSessionService();
        final fakeOrgApi = _FakeOrganizerApiService();

        await tester.pumpWidget(
          MultiProvider(
            key: UniqueKey(),
            providers: [
              Provider<ApiService>.value(value: ApiService()),
              Provider<OrganizerSessionService>.value(value: sessionService),
              Provider<OrganizerApiService>.value(value: fakeOrgApi),
            ],
            child: const MaterialApp(home: HomeScreen()),
          ),
        );

        await tester.scrollUntilVisible(
          find.text('Iniciar sesión (Organizador / Proveedor / Salón)'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.text('Iniciar sesión (Organizador / Proveedor / Salón)'),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OrganizerLoginScreen), findsOneWidget);

        // Guardamos sesión y volvemos a entrar desde HomeScreen
        await sessionService.saveSession(testSession);

        await tester.pumpWidget(
          MultiProvider(
            key: UniqueKey(),
            providers: [
              Provider<ApiService>.value(value: ApiService()),
              Provider<OrganizerSessionService>.value(value: sessionService),
              Provider<OrganizerApiService>.value(value: fakeOrgApi),
            ],
            child: const MaterialApp(home: HomeScreen()),
          ),
        );

        await tester.scrollUntilVisible(
          find.text('Iniciar sesión (Organizador / Proveedor / Salón)'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.text('Iniciar sesión (Organizador / Proveedor / Salón)'),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OrganizerEventsScreen), findsOneWidget);
        expect(fakeOrgApi.fetchEventsCalls, 1);
      },
    );

    testWidgets(
      'OrganizerEventsScreen bloquea planning, oculta pasados sin álbum y abre eventos con álbum',
      (WidgetTester tester) async {
        final futureDate = DateTime.now().add(const Duration(days: 3));
        final futureIso =
            '${futureDate.year.toString().padLeft(4, '0')}-${futureDate.month.toString().padLeft(2, '0')}-${futureDate.day.toString().padLeft(2, '0')}';

        final fakeOrgApi = _FakeOrganizerApiService(
          eventsToReturn: <OrganizerEvent>[
            OrganizerEvent.fromJson(<String, dynamic>{
              'id': 1,
              'name': 'Boda Futura',
              'category': 'Boda',
              'event_date': futureIso,
              'guest_count': 100,
              'phase': 'planning',
              'phase_label': 'Planeación',
              'permissions': <String, dynamic>{
                'checkIn': false,
                'viewPhotos': false,
                'viewLayout': true,
              },
            }),
            OrganizerEvent.fromJson(<String, dynamic>{
              'id': 2,
              'name': 'Evento Pasado Sin Álbum',
              'event_date': '2026-11-28',
              'guest_count': 40,
              'phase': 'past',
              'phase_label': 'Pasado',
              'permissions': <String, dynamic>{
                'checkIn': false,
                'viewPhotos': false,
                'viewLayout': true,
              },
            }),
            OrganizerEvent.fromJson(<String, dynamic>{
              'id': 3,
              'name': 'Graduación Con Álbum',
              'event_date': '2026-12-01',
              'guest_count': 90,
              'phase': 'summary',
              'phase_label': 'Resumen',
              'permissions': <String, dynamic>{
                'checkIn': false,
                'viewPhotos': true,
                'viewLayout': true,
              },
            }),
          ],
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<OrganizerSessionService>.value(
                value: OrganizerSessionService(),
              ),
              Provider<OrganizerApiService>.value(value: fakeOrgApi),
            ],
            child: const MaterialApp(
              home: OrganizerEventsScreen(session: testSession),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Boda Futura'), findsOneWidget);
        expect(find.text('Faltan 3 días para escanear QR'), findsOneWidget);
        expect(find.text('Evento Pasado Sin Álbum'), findsNothing);
        expect(find.text('Graduación Con Álbum'), findsOneWidget);

        // Tocar tarjeta bloqueada de planning no navega fuera de OrganizerEventsScreen
        await tester.tap(find.text('Boda Futura'));
        await tester.pumpAndSettle();
        expect(find.byType(OrganizerEventsScreen), findsOneWidget);
      },
    );

    testWidgets(
      'OrganizerEventDayScreen procesa check-in QR, muestra diálogo verde y actualiza la lista local',
      (WidgetTester tester) async {
        final todayEvent = OrganizerEvent.fromJson(<String, dynamic>{
          'id': 5,
          'name': 'Boda de Hoy',
          'event_date': '2026-12-06',
          'guest_count': 1,
          'phase': 'event_day',
          'phase_label': 'Día del evento',
          'permissions': <String, dynamic>{
            'checkIn': true,
            'viewPhotos': false,
            'viewLayout': true,
          },
        });

        final fakeOrgApi = _FakeOrganizerApiService(
          guestsToReturn: <OrganizerGuest>[
            OrganizerGuest.fromJson(<String, dynamic>{
              'id': 12,
              'name': 'José Pérez',
              'qr_token': '550e8400-e29b-41d4-a716-446655440000',
              'invitation_status': 'confirmed',
              'attended_at': null,
              'category': <String, dynamic>{
                'id': 3,
                'name': 'Familia',
                'color': '#F43F5E',
              },
              'table': <String, dynamic>{'table_number': 4},
              'seat_number': 2,
            }),
          ],
          checkInHandler: (token, eventId, qrToken) async {
            expect(token, '1|bearer-token');
            expect(eventId, 5);
            expect(qrToken, '550e8400-e29b-41d4-a716-446655440000');
            return CheckInQrResult(
              alreadyCheckedIn: false,
              guest: OrganizerGuest.fromJson(<String, dynamic>{
                'id': 12,
                'name': 'José',
                'attended_at': '2026-12-06T19:15:00Z',
                'category': <String, dynamic>{
                  'name': 'Familia',
                  'color': '#F43F5E',
                },
                'table': <String, dynamic>{'table_number': 4},
                'seat_number': 2,
              }),
            );
          },
        );

        await tester.pumpWidget(
          Provider<OrganizerApiService>.value(
            value: fakeOrgApi,
            child: MaterialApp(
              home: OrganizerEventDayScreen(
                session: testSession,
                event: todayEvent,
                scannerBuilder: (context, onDetect) {
                  return Center(
                    child: FilledButton(
                      onPressed: () => onDetect(
                        'https://app.bigbitbyte.mx/invitacion/550e8400-e29b-41d4-a716-446655440000',
                      ),
                      child: const Text('Simular QR'),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Vista inicial: Lista de Invitados
        expect(find.text('José Pérez'), findsOneWidget);
        expect(find.text('Familia'), findsOneWidget);
        expect(find.text('Mesa 4 · Silla 2'), findsOneWidget);
        expect(find.text('Pendiente'), findsOneWidget);

        // Cambiar a Vista 2: Escanear QR
        await tester.tap(find.text('Escanear QR').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Simular QR'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Ventana verde obligatoria
        expect(find.text('José llegó'), findsOneWidget);
        expect(find.text('Siguiente'), findsOneWidget);

        await tester.tap(find.text('Siguiente'));
        await tester.pumpAndSettle();

        // Volver a Lista de Invitados y confirmar actualización local inmediata
        await tester.tap(find.text('Lista de Invitados'));
        await tester.pumpAndSettle();

        expect(find.text('Llegó'), findsOneWidget);
        expect(find.text('Pendiente'), findsNothing);
      },
    );

    testWidgets(
      'OrganizerEventAlbumScreen envía Bearer token y muestra metadatos de administrador',
      (WidgetTester tester) async {
        final pastEvent = OrganizerEvent.fromJson(<String, dynamic>{
          'id': 5,
          'name': 'Graduación Con Álbum',
          'event_date': '2026-12-01',
          'guest_count': 90,
          'phase': 'summary',
          'phase_label': 'Resumen',
          'permissions': <String, dynamic>{
            'checkIn': false,
            'viewPhotos': true,
            'viewLayout': true,
          },
        });

        final fakeOrgApi = _FakeOrganizerApiService(
          albumToReturn: OrganizerAlbumResponse(
            limit: 200,
            photos: <OrganizerPhotoItem>[
              OrganizerPhotoItem.fromJson(<String, dynamic>{
                'id': 101,
                'name': 'foto.jpg',
                'url': '/events/5/photos/101',
                'api_url': '/api/events/5/photos/101',
                'guest_name': 'José Pérez',
                'category_name': 'Familia',
                'category_color': '#F43F5E',
                'taken_at': '2026-12-01T21:14:00-06:00',
              }),
            ],
          ),
        );

        await tester.pumpWidget(
          Provider<OrganizerApiService>.value(
            value: fakeOrgApi,
            child: MaterialApp(
              home: OrganizerEventAlbumScreen(
                session: testSession,
                event: pastEvent,
                photoBuilder: (context, photo, resolvedUrl, headers) {
                  expect(headers['Authorization'], 'Bearer 1|bearer-token');
                  expect(resolvedUrl, endsWith('/api/events/5/photos/101'));
                  return Container(
                    key: Key('org-photo-${photo.id}'),
                    color: const Color(0xFFDBEAFE),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('org-photo-101')), findsOneWidget);
        expect(find.text('José Pérez'), findsOneWidget);
        expect(find.text('Familia'), findsOneWidget);
      },
    );
  });
}
