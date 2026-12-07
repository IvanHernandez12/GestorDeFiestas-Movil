/*
 * @empresa Bigbitbyte
 * @autor Ivan Hernandez Hinojosa
 * @creado 24/noviembre/2026
 * @modificado 06/diciembre/2026
 * @descripción Muestra la invitación, cámara del evento, mapa del salón y álbum del evento.
 */

import 'dart:async';
import 'dart:io';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/guest_invitation_models.dart';
import '../services/api_service.dart';
import '../utils/image_compressor.dart';
import '../widgets/event_album_section.dart';
import '../widgets/event_photo_camera_section.dart';

const _tolucaFallbackPosition = LatLng(19.2826, -99.6557);

typedef PickCameraImageFn = Future<XFile?> Function();

class GuestInvitationScreen extends StatefulWidget {
  const GuestInvitationScreen({
    required this.data,
    required this.qrToken,
    this.imageCompressor,
    this.pickCameraImage,
    this.albumPhotoBuilder,
    super.key,
  });

  final Map<String, dynamic> data;
  final String qrToken;
  final ImageCompressor? imageCompressor;
  final PickCameraImageFn? pickCameraImage;
  final AlbumPhotoWidgetBuilder? albumPhotoBuilder;

  @override
  State<GuestInvitationScreen> createState() => _GuestInvitationScreenState();
}

class _GuestInvitationScreenState extends State<GuestInvitationScreen> {
  int _selectedTabIndex = 0;

  late GuestInvitationPass _pass;
  late String _invitationStatus;
  bool _isSubmittingResponse = false;
  String? _rsvpMessage;
  String? _rsvpError;

  bool _isRefreshingPass = false;

  Timer? _cooldownTimer;
  int _cooldownRemaining = 0;

  bool _isProcessingPhoto = false;
  String? _processingPhotoStatus;
  String? _photoFeedbackMessage;
  String? _photoErrorMessage;

  List<EventPhotoItem> _albumPhotos = const <EventPhotoItem>[];
  bool _isLoadingAlbum = false;
  bool _hasLoadedAlbum = false;
  String? _albumError;

  late final ImageCompressor _imageCompressor =
      widget.imageCompressor ?? ImageCompressor();
  late final ImagePicker _imagePicker = ImagePicker();

  VenueSummary get _venue => _pass.venue;

  LatLng get _venuePosition => _venue.hasCoordinates
      ? LatLng(_venue.lat!, _venue.lng!)
      : _tolucaFallbackPosition;

  @override
  void initState() {
    super.initState();
    _pass = GuestInvitationPass.fromJson(widget.data);
    _invitationStatus = _pass.guest.status;
    _syncCooldown(_pass.photoQuota?.cooldownRemainingSeconds ?? 0);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _syncCooldown(int seconds) {
    _cooldownTimer?.cancel();
    final normalized = seconds < 0 ? 0 : seconds;
    if (normalized == 0) {
      if (_cooldownRemaining != 0 && mounted) {
        setState(() => _cooldownRemaining = 0);
      } else {
        _cooldownRemaining = 0;
      }
      return;
    }

    if (mounted) {
      setState(() => _cooldownRemaining = normalized);
    } else {
      _cooldownRemaining = normalized;
    }

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_cooldownRemaining <= 1) {
        timer.cancel();
        setState(() => _cooldownRemaining = 0);
      } else {
        setState(() => _cooldownRemaining -= 1);
      }
    });
  }

  Future<void> _refreshPass({bool showFeedback = true}) async {
    if (_isRefreshingPass) {
      return;
    }

    setState(() => _isRefreshingPass = true);

    try {
      final updatedPass = await context.read<ApiService>().getGuestPass(
        widget.qrToken,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        _pass = updatedPass;
        _invitationStatus = updatedPass.guest.status;
      });
      _syncCooldown(updatedPass.photoQuota?.cooldownRemainingSeconds ?? 0);

      if (updatedPass.event.phase.isAlbumPhase &&
          updatedPass.canViewPhotos &&
          _selectedTabIndex == 2 &&
          !_hasLoadedAlbum) {
        await _loadAlbum();
      }
    } on ApiException catch (error) {
      if (mounted && showFeedback) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Exception {
      if (mounted && showFeedback) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No fue posible actualizar el estado de tu pase.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshingPass = false);
      }
    }
  }

  Future<void> _captureAndUploadPhoto() async {
    if (_isProcessingPhoto || _cooldownRemaining > 0) {
      return;
    }

    final XFile? picked;
    try {
      picked = await (widget.pickCameraImage != null
          ? widget.pickCameraImage!()
          : _imagePicker.pickImage(source: ImageSource.camera));
    } on Exception {
      if (mounted) {
        setState(() {
          _photoErrorMessage = 'No se pudo abrir la cámara del dispositivo.';
        });
      }
      return;
    }

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _isProcessingPhoto = true;
      _processingPhotoStatus = 'Comprimiendo foto...';
      _photoFeedbackMessage = null;
      _photoErrorMessage = null;
    });

    File? compressedFile;
    try {
      final apiService = context.read<ApiService>();
      final originalFile = File(picked.path);
      compressedFile = await _imageCompressor.compressForUpload(originalFile);
      final compressedBytes = compressedFile.lengthSync();
      if (!mounted) {
        return;
      }

      final confirmed = await showPhotoPreviewDialog(
        context: context,
        imageFile: compressedFile,
        fileSizeBytes: compressedBytes,
      );
      if (!confirmed || !mounted) {
        return;
      }

      setState(() => _processingPhotoStatus = 'Subiendo foto...');
      final result = await apiService.uploadGuestPhoto(
        widget.qrToken,
        compressedFile,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        if (result.quota != null) {
          _pass = _pass.copyWith(photoQuota: result.quota);
        }
        _photoFeedbackMessage = result.message;
        _photoErrorMessage = null;
      });

      final nextCooldown =
          result.quota?.cooldownRemainingSeconds ??
          _pass.photoQuota?.cooldownSeconds ??
          0;
      _syncCooldown(nextCooldown);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message)));
    } on ImageCompressionException catch (error) {
      if (mounted) {
        setState(() => _photoErrorMessage = error.message);
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _photoErrorMessage = error.message);

      if (error.statusCode == 429) {
        final retrySeconds =
            error.retryAfterSeconds ?? _pass.photoQuota?.cooldownSeconds ?? 45;
        _syncCooldown(retrySeconds);
      } else if (error.statusCode == 403 || error.statusCode == 422) {
        await _refreshPass(showFeedback: false);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _photoErrorMessage =
              'No fue posible subir la fotografía. Inténtalo de nuevo.';
        });
      }
    } finally {
      if (compressedFile != null && compressedFile.path != picked.path) {
        try {
          if (compressedFile.existsSync()) {
            compressedFile.deleteSync();
          }
        } on Exception {
          // Ignoramos errores al limpiar archivos temporales.
        }
      }
      if (mounted) {
        setState(() {
          _isProcessingPhoto = false;
          _processingPhotoStatus = null;
        });
      }
    }
  }

  Future<void> _loadAlbum({bool force = false}) async {
    if (_isLoadingAlbum || (_hasLoadedAlbum && !force)) {
      return;
    }
    if (!_pass.event.phase.isAlbumPhase || !_pass.canViewPhotos) {
      return;
    }

    setState(() {
      _isLoadingAlbum = true;
      _albumError = null;
    });

    try {
      final photos = await context.read<ApiService>().fetchGuestAlbum(
        widget.qrToken,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        _albumPhotos = photos;
        _hasLoadedAlbum = true;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _albumError = error.message);
      if (error.statusCode == 403) {
        await _refreshPass(showFeedback: false);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _albumError = 'No fue posible cargar las fotografías del álbum.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingAlbum = false);
      }
    }
  }

  Future<void> _launchGoogleMaps() async {
    final destinationPosition = _venuePosition;
    final coordinates =
        '${destinationPosition.latitude},${destinationPosition.longitude}';
    final nativeUri = Uri.parse('google.navigation:q=$coordinates');
    final fallbackUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$coordinates&travelmode=driving',
    );

    var launched = false;
    try {
      launched = await launchUrl(
        nativeUri,
        mode: LaunchMode.externalApplication,
      );
    } on Exception {
      launched = false;
    }

    if (!launched) {
      try {
        launched = await launchUrl(
          fallbackUri,
          mode: LaunchMode.externalApplication,
        );
      } on Exception {
        launched = false;
      }
    }

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir Google Maps.')),
      );
    }
  }

  Future<void> _respondToInvitation(String status) async {
    if (_isSubmittingResponse || _invitationStatus != 'pending') {
      return;
    }

    setState(() {
      _isSubmittingResponse = true;
      _rsvpError = null;
      _rsvpMessage = null;
    });

    try {
      final response = await context.read<ApiService>().updateGuestStatus(
        widget.qrToken,
        status,
      );
      final guest = _asMap(response['guest']);
      if (!mounted) {
        return;
      }

      final nextStatus = (guest['status'] ?? status).toString();
      setState(() {
        _invitationStatus = nextStatus;
        _pass = _pass.copyWith(
          guest: _pass.guest.copyWith(
            status: nextStatus,
            invitationStatus: nextStatus,
          ),
        );
        _rsvpMessage = _invitationStatus == 'confirmed'
            ? 'Gracias por confirmar tu asistencia.'
            : 'Registramos que no podrás asistir.';
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_rsvpMessage!)));
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _rsvpError = error.message);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _rsvpError = 'No se pudo enviar tu respuesta. Inténtalo de nuevo.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingResponse = false);
      }
    }
  }

  void _openAlbumTab() {
    setState(() => _selectedTabIndex = 2);
    _loadAlbum();
  }

  @override
  Widget build(BuildContext context) {
    final venuePosition = _venuePosition;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi invitación'),
        actions: [
          IconButton(
            tooltip: 'Actualizar estado',
            onPressed: _isRefreshingPass ? null : () => _refreshPass(),
            icon: _isRefreshingPass
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: switch (_selectedTabIndex) {
          0 => _buildInvitationTab(),
          1 => _buildDirectionsTab(venuePosition),
          _ => _buildAlbumTab(),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTabIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedTabIndex = index);
          if (index == 2) {
            _loadAlbum();
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.mail_outline),
            selectedIcon: Icon(Icons.mail),
            label: 'Invitación',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Cómo llegar',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: 'Álbum',
          ),
        ],
      ),
    );
  }

  Widget _buildCameraSection() {
    return EventPhotoCameraSection(
      checkedIn: _pass.checkedIn,
      canUploadPhotos: _pass.canUploadPhotos,
      photoQuota: _pass.photoQuota,
      cooldownSecondsRemaining: _cooldownRemaining,
      isRefreshingPass: _isRefreshingPass,
      isProcessingPhoto: _isProcessingPhoto,
      processingStatusText: _processingPhotoStatus,
      feedbackMessage: _photoFeedbackMessage,
      errorMessage: _photoErrorMessage,
      onRefreshPass: () => _refreshPass(),
      onCapturePhoto: _captureAndUploadPhoto,
    );
  }

  Widget _buildInvitationTab() {
    final event = _pass.event;
    final guest = _pass.guest;
    final reservation = _pass.reservation;
    final eventDate = _formatEventDate(event.date);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ESTÁS INVITADO',
                style: TextStyle(
                  color: Color(0xFF1D4ED8),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                event.name,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: const Color(0xFF0F172A),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Hola, ${guest.name}',
                style: const TextStyle(
                  color: Color(0xFF334155),
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (guest.category != null && guest.category!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  guest.category!,
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (reservation != null && reservation.hasAssignment) ...[
          _DetailCard(
            icon: Icons.event_seat_outlined,
            title: 'Lugar asignado',
            value: _formatReservation(reservation),
          ),
          const SizedBox(height: 12),
        ],
        _DetailCard(
          icon: Icons.calendar_month_outlined,
          title: 'Fecha',
          value: eventDate,
        ),
        const SizedBox(height: 12),
        _DetailCard(
          icon: Icons.location_on_outlined,
          title: _venue.name,
          value: _venue.address.isEmpty
              ? 'Dirección no disponible'
              : _venue.address,
        ),
        const SizedBox(height: 16),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reglamento del evento',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  event.rules.isEmpty
                      ? 'No se especificó un reglamento.'
                      : event.rules,
                  style: const TextStyle(color: Color(0xFF475569), height: 1.5),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _buildRsvpControls(),
        const SizedBox(height: 20),
        _buildInvitationPhotoSummary(),
      ],
    );
  }

  Widget _buildInvitationPhotoSummary() {
    final phase = _pass.event.phase;

    if (phase.isEventDay) {
      return _buildCameraSection();
    }

    if (phase.isAlbumPhase) {
      if (!_pass.checkedIn) {
        return Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.lock_outline, color: Color(0xFF2563EB)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Álbum del Evento',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'El álbum solo está disponible para los invitados que asistieron y registraron su entrada en recepción.',
                  style: TextStyle(color: Color(0xFF475569), height: 1.45),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _isRefreshingPass ? null : () => _refreshPass(),
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    _isRefreshingPass ? 'Actualizando...' : 'Actualizar estado',
                  ),
                ),
              ],
            ),
          ),
        );
      }

      if (_pass.canViewPhotos) {
        return Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.photo_library_outlined,
                      color: Color(0xFF2563EB),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Álbum del Evento',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ya puedes consultar las fotografías del evento.',
                  style: TextStyle(color: Color(0xFF475569), height: 1.45),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _openAlbumTab,
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Ver Álbum del Evento'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return const Card(
        color: Colors.white,
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'Este evento no cuenta con visualización de álbum de fotografías.',
            style: TextStyle(color: Color(0xFF475569)),
          ),
        ),
      );
    }

    if (phase == EventPhase.planning) {
      return Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Fotos del Evento',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'La cámara se habilitará el día del evento al registrar tu entrada.',
                style: TextStyle(color: Color(0xFF475569), height: 1.45),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _isRefreshingPass ? null : () => _refreshPass(),
                icon: const Icon(Icons.refresh),
                label: Text(
                  _isRefreshingPass ? 'Actualizando...' : 'Actualizar estado',
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (phase == EventPhase.expired) {
      return const Card(
        color: Colors.white,
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'El periodo de 15 días del álbum de fotografías ha finalizado.',
            style: TextStyle(color: Color(0xFF64748B)),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildRsvpControls() {
    if (_invitationStatus == 'confirmed') {
      return const _RsvpBadge(
        label: 'Asistencia Confirmada',
        color: Color(0xFF15803D),
        backgroundColor: Color(0xFFDCFCE7),
        icon: Icons.check_circle,
      );
    }

    if (_invitationStatus == 'rejected') {
      return const _RsvpBadge(
        label: 'Marcaste que no podrás asistir',
        color: Color(0xFFB91C1C),
        backgroundColor: Color(0xFFFEE2E2),
        icon: Icons.cancel,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '¿Podrás acompañarnos?',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _isSubmittingResponse
              ? null
              : () => _respondToInvitation('confirmed'),
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Confirmar Asistencia'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF15803D),
            disabledBackgroundColor: const Color(0xFF86EFAC),
            minimumSize: const Size.fromHeight(58),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _isSubmittingResponse
              ? null
              : () => _respondToInvitation('rejected'),
          icon: const Icon(Icons.close),
          label: const Text('No podré asistir'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB91C1C),
            disabledBackgroundColor: const Color(0xFFFCA5A5),
            minimumSize: const Size.fromHeight(58),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (_isSubmittingResponse) ...[
          const SizedBox(height: 12),
          const Center(child: CircularProgressIndicator()),
        ],
        if (_rsvpMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _rsvpMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF15803D)),
          ),
        ],
        if (_rsvpError != null) ...[
          const SizedBox(height: 12),
          Text(
            _rsvpError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFB91C1C)),
          ),
        ],
      ],
    );
  }

  Widget _buildDirectionsTab(LatLng venuePosition) {
    final venueName = _venue.name;
    final venueAddress = _venue.address;
    final markers = _venue.hasCoordinates
        ? <Marker>{
            Marker(
              markerId: const MarkerId('event-venue'),
              position: venuePosition,
              infoWindow: InfoWindow(title: venueName, snippet: venueAddress),
            ),
          }
        : <Marker>{};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                venueName,
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (venueAddress.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  venueAddress,
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              ],
              if (!_venue.hasCoordinates) ...[
                const SizedBox(height: 8),
                const Text(
                  'El salón no incluye coordenadas; se muestra Toluca como referencia.',
                  style: TextStyle(color: Color(0xFFB45309)),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: GoogleMap(
            mapId: '9cb338dac44e1caf2da4e3dd',
            initialCameraPosition: CameraPosition(
              target: venuePosition,
              zoom: _venue.hasCoordinates ? 16 : 12,
            ),
            markers: markers,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: true,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _launchGoogleMaps,
              icon: const Icon(Icons.directions),
              label: const Text('Iniciar viaje en Google Maps'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAlbumTab() {
    final apiService = context.read<ApiService>();

    return EventAlbumSection(
      pass: _pass,
      photos: _albumPhotos,
      isLoadingAlbum: _isLoadingAlbum,
      albumError: _albumError,
      isRefreshingPass: _isRefreshingPass,
      resolvePhotoUrl: apiService.resolvePhotoUrl,
      onRefreshAlbum: () => _loadAlbum(force: true),
      onRefreshPass: () => _refreshPass(),
      eventDayCameraSection: _pass.event.phase.isEventDay
          ? _buildCameraSection()
          : null,
      photoBuilder: widget.albumPhotoBuilder,
    );
  }
}

class _RsvpBadge extends StatelessWidget {
  const _RsvpBadge({
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.icon,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xFF2563EB)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Map<String, dynamic> _asMap(Object? value) {
  return value is Map<String, dynamic> ? value : <String, dynamic>{};
}

String _formatReservation(ReservationSummary reservation) {
  final parts = <String>[];
  if (reservation.tableNumber != null) {
    parts.add('Mesa ${reservation.tableNumber}');
  }
  if (reservation.seatNumber != null) {
    parts.add('Asiento ${reservation.seatNumber}');
  }
  return parts.join(' · ');
}

String _formatEventDate(String? rawDate) {
  final parsedDate = DateTime.tryParse(rawDate ?? '');
  if (parsedDate == null) {
    return 'Fecha no disponible';
  }

  const months = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  return '${parsedDate.day} de ${months[parsedDate.month - 1]} de ${parsedDate.year}';
}
