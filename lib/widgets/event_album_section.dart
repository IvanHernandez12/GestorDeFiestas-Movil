/*
 * @empresa Bigbitbyte
 * @descripción Cuadrícula y visor en pantalla completa del álbum del evento sin metadatos personales.
 */

import 'package:material_ui/material_ui.dart';

import '../models/guest_invitation_models.dart';

typedef AlbumPhotoWidgetBuilder =
    Widget Function(
      BuildContext context,
      EventPhotoItem photo,
      String resolvedUrl,
    );

class EventAlbumSection extends StatelessWidget {
  const EventAlbumSection({
    required this.pass,
    required this.photos,
    required this.isLoadingAlbum,
    required this.isRefreshingPass,
    required this.resolvePhotoUrl,
    required this.onRefreshAlbum,
    required this.onRefreshPass,
    this.albumError,
    this.eventDayCameraSection,
    this.photoBuilder,
    super.key,
  });

  final GuestInvitationPass pass;
  final List<EventPhotoItem> photos;
  final bool isLoadingAlbum;
  final String? albumError;
  final bool isRefreshingPass;
  final String Function(String rawUrl) resolvePhotoUrl;
  final Future<void> Function() onRefreshAlbum;
  final VoidCallback onRefreshPass;
  final Widget? eventDayCameraSection;
  final AlbumPhotoWidgetBuilder? photoBuilder;

  @override
  Widget build(BuildContext context) {
    final phase = pass.event.phase;

    if (phase.isEventDay) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (eventDayCameraSection != null) ...[
            eventDayCameraSection!,
            const SizedBox(height: 16),
          ],
          const Card(
            color: Colors.white,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.visibility_off_outlined,
                        color: Color(0xFF2563EB),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Álbum disponible mañana',
                          style: TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Durante el día del evento solo se toman fotografías. La galería completa se habilitará a partir de mañana para los asistentes.',
                    style: TextStyle(color: Color(0xFF475569), height: 1.45),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (phase.isAlbumPhase) {
      if (!pass.checkedIn) {
        return _buildCenteredNotice(
          icon: Icons.lock_outline,
          title: 'Álbum del Evento',
          message:
              'El álbum solo está disponible para los invitados que asistieron y registraron su entrada en recepción.',
          showRefreshPassButton: true,
        );
      }

      if (!pass.canViewPhotos) {
        return _buildCenteredNotice(
          icon: Icons.photo_library_outlined,
          title: 'Álbum del Evento',
          message:
              'Este evento no cuenta con visualización de álbum de fotografías.',
          showRefreshPassButton: true,
        );
      }

      return _buildGalleryView(context);
    }

    if (phase == EventPhase.planning) {
      return _buildCenteredNotice(
        icon: Icons.event_available_outlined,
        title: 'Álbum del Evento',
        message:
            'La cámara se activará el día del evento y el álbum estará disponible a partir del día siguiente.',
        showRefreshPassButton: true,
      );
    }

    if (phase == EventPhase.expired) {
      return _buildCenteredNotice(
        icon: Icons.event_busy_outlined,
        title: 'Álbum del Evento',
        message:
            'El periodo de 15 días para consultar las fotografías de este evento ha finalizado.',
        showRefreshPassButton: false,
      );
    }

    return _buildCenteredNotice(
      icon: Icons.photo_library_outlined,
      title: 'Álbum del Evento',
      message: 'Actualiza tu invitación para consultar el estado del álbum.',
      showRefreshPassButton: true,
    );
  }

  Widget _buildCenteredNotice({
    required IconData icon,
    required String title,
    required String message,
    required bool showRefreshPassButton,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: const Color(0xFF2563EB), size: 52),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF475569),
                    height: 1.45,
                  ),
                ),
                if (showRefreshPassButton) ...[
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: isRefreshingPass ? null : onRefreshPass,
                    icon: isRefreshingPass
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                    label: Text(
                      isRefreshingPass
                          ? 'Actualizando...'
                          : 'Actualizar estado',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGalleryView(BuildContext context) {
    if (isLoadingAlbum && photos.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (albumError != null && photos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: Color(0xFFB91C1C),
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    albumError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onRefreshAlbum,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (photos.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefreshAlbum,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 48),
            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      color: Color(0xFF64748B),
                      size: 52,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Álbum del Evento',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Aún no hay fotos en el álbum.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: onRefreshAlbum,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualizar'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Álbum del Evento',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '${photos.length} ${photos.length == 1 ? 'foto' : 'fotos'}',
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                tooltip: 'Actualizar álbum',
                onPressed: isLoadingAlbum ? null : onRefreshAlbum,
                icon: isLoadingAlbum
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        if (albumError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              albumError!,
              style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefreshAlbum,
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: photos.length,
              itemBuilder: (context, index) {
                final photo = photos[index];
                final resolvedUrl = resolvePhotoUrl(photo.url);

                return GestureDetector(
                  onTap: () => _openViewer(context, index),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(color: Color(0xFFE2E8F0)),
                      child: _buildPhotoImage(
                        context,
                        photo,
                        resolvedUrl,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoImage(
    BuildContext context,
    EventPhotoItem photo,
    String resolvedUrl, {
    required BoxFit fit,
  }) {
    if (photoBuilder != null) {
      return photoBuilder!(context, photo, resolvedUrl);
    }

    return Image.network(
      resolvedUrl,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }
        return const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return const Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: Color(0xFF64748B),
          ),
        );
      },
    );
  }

  void _openViewer(BuildContext context, int initialIndex) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EventPhotoViewerScreen(
          photos: photos,
          initialIndex: initialIndex,
          resolvePhotoUrl: resolvePhotoUrl,
          photoBuilder: photoBuilder,
        ),
      ),
    );
  }
}

class EventPhotoViewerScreen extends StatefulWidget {
  const EventPhotoViewerScreen({
    required this.photos,
    required this.initialIndex,
    required this.resolvePhotoUrl,
    this.photoBuilder,
    super.key,
  });

  final List<EventPhotoItem> photos;
  final int initialIndex;
  final String Function(String rawUrl) resolvePhotoUrl;
  final AlbumPhotoWidgetBuilder? photoBuilder;

  @override
  State<EventPhotoViewerScreen> createState() => _EventPhotoViewerScreenState();
}

class _EventPhotoViewerScreenState extends State<EventPhotoViewerScreen> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.photos.length,
        itemBuilder: (context, index) {
          final photo = widget.photos[index];
          final resolvedUrl = widget.resolvePhotoUrl(photo.url);

          return InteractiveViewer(
            minScale: 1.0,
            maxScale: 4.0,
            child: Center(
              child: widget.photoBuilder != null
                  ? widget.photoBuilder!(context, photo, resolvedUrl)
                  : Image.network(
                      resolvedUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) {
                          return child;
                        }
                        return const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white54,
                          size: 56,
                        );
                      },
                    ),
            ),
          );
        },
      ),
    );
  }
}
