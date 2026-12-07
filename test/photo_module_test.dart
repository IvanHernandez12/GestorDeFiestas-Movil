/*
 * @empresa Bigbitbyte
 * @descripción Pruebas unitarias y de widgets para modelos, API, compresión y UI del módulo de fotos.
 */

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bigbitbyte_app/models/guest_invitation_models.dart';
import 'package:bigbitbyte_app/screens/guest_invitation_screen.dart';
import 'package:bigbitbyte_app/services/api_service.dart';
import 'package:bigbitbyte_app/utils/image_compressor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeApiService extends ApiService {
  _FakeApiService({
    this.passToReturn,
    this.uploadHandler,
    this.albumToReturn = const <EventPhotoItem>[],
  });

  GuestInvitationPass? passToReturn;
  Future<PhotoUploadResult> Function(String qrToken, File file)? uploadHandler;
  List<EventPhotoItem> albumToReturn;

  int getPassCalls = 0;
  int fetchAlbumCalls = 0;

  @override
  Future<GuestInvitationPass> getGuestPass(String qrToken) async {
    getPassCalls += 1;
    if (passToReturn != null) {
      return passToReturn!;
    }
    throw const ApiException('No encontrado', statusCode: 404);
  }

  @override
  Future<PhotoUploadResult> uploadGuestPhoto(
    String qrToken,
    File compressedImage,
  ) async {
    if (uploadHandler != null) {
      return uploadHandler!(qrToken, compressedImage);
    }
    return const PhotoUploadResult(message: 'Foto recibida.');
  }

  @override
  Future<List<EventPhotoItem>> fetchGuestAlbum(String qrToken) async {
    fetchAlbumCalls += 1;
    return albumToReturn;
  }
}

Map<String, dynamic> _buildPassJson({
  required String phase,
  required bool checkedIn,
  required bool canUploadPhotos,
  required bool canViewPhotos,
  Map<String, dynamic>? photoQuota,
}) {
  return <String, dynamic>{
    'guest': <String, dynamic>{
      'id': 12,
      'name': 'Carlos Invitado',
      'status': 'confirmed',
      'category': 'Familia',
      'category_color': '#F43F5E',
      'invitation_status': 'confirmed',
      'invitation_status_label': 'confirmo asistencia',
      'checked_in': checkedIn,
    },
    'reservation': <String, dynamic>{'table_number': 3, 'seat_number': 2},
    'event': <String, dynamic>{
      'id': 5,
      'public_uuid': 'c45f-uuid',
      'name': 'Boda de Prueba',
      'date': '2026-12-06',
      'rules': 'Vestimenta formal',
      'phase': phase,
    },
    'venue': <String, dynamic>{
      'name': 'Salón Real',
      'address': 'Av. Principal 123',
      'lat': 19.2826,
      'lng': -99.6557,
    },
    'checked_in': checkedIn,
    'can_upload_photos': canUploadPhotos,
    'can_view_photos': canViewPhotos,
    'photo_quota': photoQuota,
  };
}

void main() {
  group('Modelos GuestInvitationPass y PhotoQuota', () {
    test('mapea correctamente PhotoQuota y campos de acceso del pase', () {
      final json = _buildPassJson(
        phase: 'event_day',
        checkedIn: true,
        canUploadPhotos: true,
        canViewPhotos: false,
        photoQuota: <String, dynamic>{
          'limit_total': 200,
          'used_total': 14,
          'remaining_total': 186,
          'cooldown_seconds': 45,
          'guest_limit': 20,
          'guest_used': 2,
          'guest_remaining': 18,
          'cooldown_remaining_seconds': 12,
          'has_any_check_in': true,
        },
      );

      final pass = GuestInvitationPass.fromJson(json);

      expect(pass.event.phase, EventPhase.eventDay);
      expect(pass.checkedIn, isTrue);
      expect(pass.canUploadPhotos, isTrue);
      expect(pass.canViewPhotos, isFalse);
      expect(pass.reservation?.tableNumber, 3);
      expect(pass.reservation?.seatNumber, 2);
      expect(pass.photoQuota, isNotNull);
      expect(pass.photoQuota!.limitTotal, 200);
      expect(pass.photoQuota!.usedTotal, 14);
      expect(pass.photoQuota!.remainingTotal, 186);
      expect(pass.photoQuota!.cooldownSeconds, 45);
      expect(pass.photoQuota!.guestLimit, 20);
      expect(pass.photoQuota!.guestUsed, 2);
      expect(pass.photoQuota!.guestRemaining, 18);
      expect(pass.photoQuota!.cooldownRemainingSeconds, 12);
      expect(pass.photoQuota!.hasAnyCheckIn, isTrue);
    });

    test('acepta photo_quota null cuando checked_in es false', () {
      final json = _buildPassJson(
        phase: 'event_day',
        checkedIn: false,
        canUploadPhotos: false,
        canViewPhotos: false,
        photoQuota: null,
      );

      final pass = GuestInvitationPass.fromJson(json);

      expect(pass.checkedIn, isFalse);
      expect(pass.canUploadPhotos, isFalse);
      expect(pass.photoQuota, isNull);
    });
  });

  group('ApiService endpoints de fotos y manejo de errores', () {
    test('resolvePhotoUrl evita duplicar /api en rutas relativas', () {
      final api = ApiService(baseUrl: 'http://192.168.1.7:8081/api');
      addTearDown(api.dispose);
      expect(
        api.resolvePhotoUrl(
          '/api/public/guest/550e8400-e29b-41d4-a716-446655440000/photos/101',
        ),
        'http://192.168.1.7:8081/api/public/guest/550e8400-e29b-41d4-a716-446655440000/photos/101',
      );
      expect(
        api.resolvePhotoUrl('https://cdn.example.com/101.jpg'),
        'https://cdn.example.com/101.jpg',
      );
    });

    test('uploadGuestPhoto maneja 201 Created y devuelve quota actualizada', () async {
      final tempDir = await Directory.systemTemp.createTemp('api_upload_201_');
      final file = File('${tempDir.path}/sample.jpg')
        ..writeAsBytesSync(<int>[1, 2, 3, 4]);

      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/public/guest/token-123/photos');
        expect(request.headers['Accept'], 'application/json');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Foto recibida.',
            'quota': <String, dynamic>{
              'limit_total': 200,
              'used_total': 15,
              'remaining_total': 185,
              'cooldown_seconds': 45,
              'guest_limit': 20,
              'guest_used': 3,
              'guest_remaining': 17,
              'cooldown_remaining_seconds': 45,
              'has_any_check_in': true,
            },
          }),
          201,
        );
      });

      final api = ApiService(
        client: client,
        baseUrl: 'http://10.0.2.2:8000/api',
      );
      final result = await api.uploadGuestPhoto('token-123', file);

      expect(result.message, 'Foto recibida.');
      expect(result.quota?.usedTotal, 15);
      expect(result.quota?.guestRemaining, 17);
      expect(result.quota?.cooldownRemainingSeconds, 45);

      await tempDir.delete(recursive: true);
    });

    test('uploadGuestPhoto maneja 429 extrayendo retry_after_seconds', () async {
      final tempDir = await Directory.systemTemp.createTemp('api_upload_429_');
      final file = File('${tempDir.path}/sample.jpg')
        ..writeAsBytesSync(<int>[1, 2, 3, 4]);

      final client = MockClient((request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Debes esperar 32 segundos antes de subir otra fotografía.',
            'retry_after_seconds': 32,
          }),
          429,
        );
      });

      final api = ApiService(
        client: client,
        baseUrl: 'http://10.0.2.2:8000/api',
      );

      await expectLater(
        api.uploadGuestPhoto('token-123', file),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', 32)
              .having(
                (e) => e.message,
                'message',
                contains('32 segundos'),
              ),
        ),
      );

      await tempDir.delete(recursive: true);
    });

    test('uploadGuestPhoto maneja 422 extrayendo errors.photo', () async {
      final tempDir = await Directory.systemTemp.createTemp('api_upload_422_');
      final file = File('${tempDir.path}/sample.jpg')
        ..writeAsBytesSync(<int>[1, 2, 3, 4]);

      final client = MockClient((request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'The given data was invalid.',
            'errors': <String, dynamic>{
              'photo': <String>[
                'Alcanzaste tu límite de 20 fotografías para este evento.',
              ],
            },
          }),
          422,
        );
      });

      final api = ApiService(
        client: client,
        baseUrl: 'http://10.0.2.2:8000/api',
      );

      await expectLater(
        api.uploadGuestPhoto('token-123', file),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having(
                (e) => e.message,
                'message',
                'Alcanzaste tu límite de 20 fotografías para este evento.',
              ),
        ),
      );

      await tempDir.delete(recursive: true);
    });

    test('fetchGuestAlbum devuelve lista de EventPhotoItem', () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/public/guest/token-123/photos');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'photos': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 101,
                'url': '/api/public/guest/token-123/photos/101',
              },
            ],
          }),
          200,
        );
      });

      final api = ApiService(
        client: client,
        baseUrl: 'http://10.0.2.2:8000/api',
      );
      final photos = await api.fetchGuestAlbum('token-123');

      expect(photos, hasLength(1));
      expect(photos.first.id, 101);
      expect(photos.first.url, '/api/public/guest/token-123/photos/101');
    });
  });

  group('ImageCompressor', () {
    test('reintenta con menor calidad cuando excede 1.9 MB', () async {
      final tempDir = await Directory.systemTemp.createTemp('compressor_test_');
      final inputFile = File('${tempDir.path}/raw.jpg')
        ..writeAsBytesSync(Uint8List(100));

      final requestedQualities = <int>[];
      final compressor = ImageCompressor(
        tempDirectory: tempDir,
        compressCallback: (
          filePath, {
          required int maxWidth,
          required int maxHeight,
          required int quality,
        }) async {
          requestedQualities.add(quality);
          expect(maxWidth, 1280);
          expect(maxHeight, 1280);
          if (quality >= 80) {
            return Uint8List(ImageCompressor.maxSizeBytes + 5000);
          }
          return Uint8List(500000);
        },
      );

      final result = await compressor.compressForUpload(inputFile);

      expect(requestedQualities, <int>[80, 65]);
      expect(await result.exists(), isTrue);
      expect(await result.length(), 500000);

      await tempDir.delete(recursive: true);
    });
  });

  group('GuestInvitationScreen estados por etapa y checked_in', () {
    testWidgets(
      'event_day con checked_in == false bloquea cámara y permite actualizar estado',
      (WidgetTester tester) async {
        final initialData = _buildPassJson(
          phase: 'event_day',
          checkedIn: false,
          canUploadPhotos: false,
          canViewPhotos: false,
          photoQuota: null,
        );
        final updatedPass = GuestInvitationPass.fromJson(
          _buildPassJson(
            phase: 'event_day',
            checkedIn: true,
            canUploadPhotos: true,
            canViewPhotos: false,
            photoQuota: <String, dynamic>{
              'limit_total': 200,
              'used_total': 5,
              'remaining_total': 195,
              'cooldown_seconds': 45,
              'guest_limit': 20,
              'guest_used': 0,
              'guest_remaining': 20,
              'cooldown_remaining_seconds': 0,
              'has_any_check_in': true,
            },
          ),
        );
        final fakeApi = _FakeApiService(passToReturn: updatedPass);

        await tester.pumpWidget(
          Provider<ApiService>.value(
            value: fakeApi,
            child: MaterialApp(
              home: GuestInvitationScreen(
                data: initialData,
                qrToken: 'token-123',
              ),
            ),
          ),
        );

        await tester.scrollUntilVisible(
          find.text('Actualizar estado'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Tu cámara se desbloqueará cuando escaneen tu código QR en la entrada del evento.',
          ),
          findsOneWidget,
        );
        expect(find.text('Actualizar estado'), findsOneWidget);

        await tester.tap(find.text('Actualizar estado'));
        await tester.pumpAndSettle();

        expect(fakeApi.getPassCalls, 1);
        expect(find.text('Te quedan 20 de 20 fotos'), findsOneWidget);
        expect(find.text('5 / 200 fotos en el evento'), findsOneWidget);
        expect(find.text('Tomar foto'), findsOneWidget);
      },
    );

    testWidgets(
      'event_day con cooldown activo ejecuta cuenta regresiva y desbloquea al llegar a 0',
      (WidgetTester tester) async {
        final data = _buildPassJson(
          phase: 'event_day',
          checkedIn: true,
          canUploadPhotos: true,
          canViewPhotos: false,
          photoQuota: <String, dynamic>{
            'limit_total': 200,
            'used_total': 14,
            'remaining_total': 186,
            'cooldown_seconds': 45,
            'guest_limit': 20,
            'guest_used': 2,
            'guest_remaining': 18,
            'cooldown_remaining_seconds': 2,
            'has_any_check_in': true,
          },
        );
        final fakeApi = _FakeApiService();

        await tester.pumpWidget(
          Provider<ApiService>.value(
            value: fakeApi,
            child: MaterialApp(
              home: GuestInvitationScreen(data: data, qrToken: 'token-123'),
            ),
          ),
        );

        await tester.scrollUntilVisible(
          find.text('Te quedan 18 de 20 fotos'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();

        expect(find.text('Te quedan 18 de 20 fotos'), findsOneWidget);
        expect(find.text('14 / 200 fotos en el evento'), findsOneWidget);
        expect(find.text('Espera 2s'), findsOneWidget);

        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Espera 1s'), findsOneWidget);

        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Tomar foto'), findsOneWidget);
      },
    );

    testWidgets(
      'maneja respuesta 429 tras subir foto iniciando cooldown desde retry_after_seconds',
      (WidgetTester tester) async {
        final tempDir = Directory.systemTemp.createTempSync('widget_429_');
        final rawFile = File('${tempDir.path}/camera.jpg')
          ..writeAsBytesSync(
            // 1x1 PNG mínimo válido para Image.file en vista previa
            <int>[
              0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00,
              0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00,
              0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89,
              0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63,
              0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4,
              0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60,
              0x82,
            ],
          );

        final fakeCompressor = ImageCompressor(
          tempDirectory: tempDir,
          compressCallback: (
            filePath, {
            required int maxWidth,
            required int maxHeight,
            required int quality,
          }) async {
            return File(filePath).readAsBytesSync();
          },
        );

        final fakeApi = _FakeApiService(
          uploadHandler: (qrToken, file) async {
            throw const ApiException(
              'Debes esperar 12 segundos antes de subir otra fotografía.',
              statusCode: 429,
              retryAfterSeconds: 12,
            );
          },
        );

        final data = _buildPassJson(
          phase: 'event_day',
          checkedIn: true,
          canUploadPhotos: true,
          canViewPhotos: false,
          photoQuota: <String, dynamic>{
            'limit_total': 200,
            'used_total': 10,
            'remaining_total': 190,
            'cooldown_seconds': 45,
            'guest_limit': 20,
            'guest_used': 1,
            'guest_remaining': 19,
            'cooldown_remaining_seconds': 0,
            'has_any_check_in': true,
          },
        );

        await tester.pumpWidget(
          Provider<ApiService>.value(
            value: fakeApi,
            child: MaterialApp(
              home: GuestInvitationScreen(
                data: data,
                qrToken: 'token-123',
                imageCompressor: fakeCompressor,
                pickCameraImage: () async => XFile(rawFile.path),
              ),
            ),
          ),
        );

        await tester.scrollUntilVisible(
          find.text('Tomar foto'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        await tester.tap(find.text('Tomar foto'));
        await tester.pump();
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Previsualizar fotografía'), findsOneWidget);

        await tester.tap(find.text('Subir foto'));
        await tester.pump();
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Espera 12s'), findsOneWidget);
        expect(
          find.text('Debes esperar 12 segundos antes de subir otra fotografía.'),
          findsOneWidget,
        );

        // Avanzamos el temporizador para evitar timers pendientes al cerrar el widget
        await tester.pumpWidget(const SizedBox.shrink());
        PaintingBinding.instance.imageCache.clear();
        try {
          tempDir.deleteSync(recursive: true);
        } on FileSystemException {
          // En Windows el decodificador de Image.file puede liberar el handle ligeramente después.
        }
      },
    );

    testWidgets(
      'summary con can_view_photos == true muestra cuadrícula y visor sin metadatos',
      (WidgetTester tester) async {
        final data = _buildPassJson(
          phase: 'summary',
          checkedIn: true,
          canUploadPhotos: false,
          canViewPhotos: true,
          photoQuota: null,
        );
        final fakeApi = _FakeApiService(
          albumToReturn: const <EventPhotoItem>[
            EventPhotoItem(
              id: 101,
              url: '/api/public/guest/token-123/photos/101',
            ),
            EventPhotoItem(
              id: 102,
              url: '/api/public/guest/token-123/photos/102',
            ),
          ],
        );

        await tester.pumpWidget(
          Provider<ApiService>.value(
            value: fakeApi,
            child: MaterialApp(
              home: GuestInvitationScreen(
                data: data,
                qrToken: 'token-123',
                albumPhotoBuilder: (context, photo, resolvedUrl) {
                  return Container(
                    key: Key('photo-${photo.id}'),
                    color: const Color(0xFFDBEAFE),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Álbum'));
        await tester.pumpAndSettle();

        expect(fakeApi.fetchAlbumCalls, 1);
        expect(find.byType(GridView), findsOneWidget);
        expect(find.byKey(const Key('photo-101')), findsOneWidget);
        expect(find.byKey(const Key('photo-102')), findsOneWidget);

        await tester.tap(find.byKey(const Key('photo-101')));
        await tester.pumpAndSettle();

        expect(find.byType(InteractiveViewer), findsOneWidget);
      },
    );

    testWidgets(
      'past con checked_in == false muestra aviso amigable de acceso restringido al álbum',
      (WidgetTester tester) async {
        final data = _buildPassJson(
          phase: 'past',
          checkedIn: false,
          canUploadPhotos: false,
          canViewPhotos: false,
          photoQuota: null,
        );
        final fakeApi = _FakeApiService();

        await tester.pumpWidget(
          Provider<ApiService>.value(
            value: fakeApi,
            child: MaterialApp(
              home: GuestInvitationScreen(data: data, qrToken: 'token-123'),
            ),
          ),
        );

        await tester.tap(find.text('Álbum'));
        await tester.pumpAndSettle();

        expect(fakeApi.fetchAlbumCalls, 0);
        expect(
          find.text(
            'El álbum solo está disponible para los invitados que asistieron y registraron su entrada en recepción.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
