# bigbitbyte_app (Gestor de Fiestas Móvil)

Aplicación móvil en Flutter para invitados y organizadores conectada al backend Laravel (`GestorDeFiestas by BigBitByte`).

## Funcionalidades principales

- **Modo Invitado:** consulta de invitación por QR o token, registro en categorías grupales, confirmación RSVP, mapa del salón en Google Maps, cámara del evento con compresión automática (`<= 1280px`, JPEG `< 2 MB`) y cooldown, y álbum post-evento sin metadatos personales.
- **Modo Organizador / Administrador:** inicio de sesión con token Bearer persistido, listado de eventos clasificado por etapa y permisos (`planning` bloqueado con cuenta regresiva, `event_day` con lista de invitados + escáner QR continuo de check-in, y `summary`/`past` con álbum administrativo y metadatos).

## Configuración de URL base (`.env` opcional)

Por defecto, `ApiService` apunta a `http://192.168.1.7:8081/api`.
Para apuntar a otro servidor local o en la misma red Wi-Fi sin modificar código ni usar túneles:

1. Copia `.env.example` a `.env` (ignorado en Git) y define `API_BASE_URL`:
   ```env
   API_BASE_URL=http://TU_IP_LOCAL:8000/api
   ```
2. Ejecuta o compila pasando el archivo:
   ```powershell
   flutter run --dart-define-from-file=.env
   flutter build apk --debug --dart-define-from-file=.env
   ```

## Verificación

```powershell
flutter pub get
flutter analyze
flutter test
```
