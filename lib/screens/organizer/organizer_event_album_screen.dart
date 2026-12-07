/*
 * @empresa Bigbitbyte
 * @descripción Álbum fotográfico del administrador con metadatos de invitado, categoría y fecha/hora.
 */

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/organizer_models.dart';
import '../../services/api_service.dart';
import '../../services/organizer_api_service.dart';

typedef OrganizerAlbumPhotoBuilder =
    Widget Function(
      BuildContext context,
      OrganizerPhotoItem photo,
      String resolvedUrl,
      Map<String, String> headers,
    );

class OrganizerEventAlbumScreen extends StatefulWidget {
  const OrganizerEventAlbumScreen({
    required this.session,
    required this.event,
    this.photoBuilder,
    super.key,
  });

  final OrganizerAuthSession session;
  final OrganizerEvent event;
  final OrganizerAlbumPhotoBuilder? photoBuilder;

  @override
  State<OrganizerEventAlbumScreen> createState() =>
      _OrganizerEventAlbumScreenState();
}

class _OrganizerEventAlbumScreenState extends State<OrganizerEventAlbumScreen> {
  OrganizerAlbumResponse? _album;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await context
          .read<OrganizerApiService>()
          .fetchEventPhotos(widget.session.token, widget.event.id);
      if (!mounted) {
        return;
      }

      setState(() {
        _album = response;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _errorMessage = 'No fue posible cargar las fotografías del álbum.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final apiService = context.read<OrganizerApiService>();
    final photos = _album?.photos ?? const <OrganizerPhotoItem>[];
    final limit = _album?.limit ?? 200;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event.name),
        actions: [
          IconButton(
            tooltip: 'Actualizar álbum',
            onPressed: _isLoading ? null : _loadPhotos,
            icon: _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(child: _buildBody(apiService, photos, limit)),
    );
  }

  Widget _buildBody(
    OrganizerApiService apiService,
    List<OrganizerPhotoItem> photos,
    int limit,
  ) {
    if (_isLoading && _album == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _album == null) {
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
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _loadPhotos,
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
        onRefresh: _loadPhotos,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: const [
            SizedBox(height: 48),
            Card(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.photo_library_outlined,
                      color: Color(0xFF64748B),
                      size: 52,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Álbum vacío',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'No se capturaron fotografías para este evento.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final authHeaders = <String, String>{
      'Authorization': 'Bearer ${widget.session.token}',
    };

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
                '${photos.length} / $limit fotos',
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              _errorMessage!,
              style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadPhotos,
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.72,
              ),
              itemCount: photos.length,
              itemBuilder: (context, index) {
                final photo = photos[index];
                final resolvedUrl = apiService.resolvePhotoUrl(
                  photo.preferredPath,
                );
                final categoryColor = Color(
                  parseHexColorValue(photo.categoryColor) ?? 0xFF64748B,
                );

                return Card(
                  color: Colors.white,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openViewer(
                      context,
                      photos: photos,
                      initialIndex: index,
                      apiService: apiService,
                      authHeaders: authHeaders,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ColoredBox(
                            color: const Color(0xFFE2E8F0),
                            child: _buildPhotoImage(
                              context,
                              photo,
                              resolvedUrl,
                              authHeaders,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                photo.guestName ?? 'Invitado',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              if (photo.categoryName != null) ...[
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: categoryColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        photo.categoryName!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF475569),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (photo.takenAt != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _formatTakenAt(photo.takenAt!),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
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
    OrganizerPhotoItem photo,
    String resolvedUrl,
    Map<String, String> headers, {
    required BoxFit fit,
  }) {
    if (widget.photoBuilder != null) {
      return widget.photoBuilder!(context, photo, resolvedUrl, headers);
    }

    return Image.network(
      resolvedUrl,
      headers: headers,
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
            size: 36,
          ),
        );
      },
    );
  }

  void _openViewer(
    BuildContext context, {
    required List<OrganizerPhotoItem> photos,
    required int initialIndex,
    required OrganizerApiService apiService,
    required Map<String, String> authHeaders,
  }) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _OrganizerPhotoViewerScreen(
          photos: photos,
          initialIndex: initialIndex,
          resolveUrl: apiService.resolvePhotoUrl,
          authHeaders: authHeaders,
          photoBuilder: widget.photoBuilder,
        ),
      ),
    );
  }
}

class _OrganizerPhotoViewerScreen extends StatefulWidget {
  const _OrganizerPhotoViewerScreen({
    required this.photos,
    required this.initialIndex,
    required this.resolveUrl,
    required this.authHeaders,
    this.photoBuilder,
  });

  final List<OrganizerPhotoItem> photos;
  final int initialIndex;
  final String Function(String rawUrl) resolveUrl;
  final Map<String, String> authHeaders;
  final OrganizerAlbumPhotoBuilder? photoBuilder;

  @override
  State<_OrganizerPhotoViewerScreen> createState() =>
      _OrganizerPhotoViewerScreenState();
}

class _OrganizerPhotoViewerScreenState
    extends State<_OrganizerPhotoViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentPhoto = widget.photos[_currentIndex];
    final categoryColor = Color(
      parseHexColorValue(currentPhoto.categoryColor) ?? 0xFF94A3B8,
    );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('${_currentIndex + 1} / ${widget.photos.length}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.photos.length,
              onPageChanged: (index) {
                setState(() => _currentIndex = index);
              },
              itemBuilder: (context, index) {
                final photo = widget.photos[index];
                final resolvedUrl = widget.resolveUrl(photo.preferredPath);

                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Center(
                    child: widget.photoBuilder != null
                        ? widget.photoBuilder!(
                            context,
                            photo,
                            resolvedUrl,
                            widget.authHeaders,
                          )
                        : Image.network(
                            resolvedUrl,
                            headers: widget.authHeaders,
                            fit: BoxFit.contain,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) {
                                return child;
                              }
                              return const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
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
          ),
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              color: const Color(0xCC0F172A),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    currentPhoto.guestName ?? 'Invitado',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (currentPhoto.categoryName != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: categoryColor),
                          ),
                          child: Text(
                            currentPhoto.categoryName!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (currentPhoto.takenAt != null)
                        Text(
                          _formatTakenAt(currentPhoto.takenAt!),
                          style: const TextStyle(
                            color: Color(0xFFCBD5E1),
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatTakenAt(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return raw;
  }

  final local = parsed.toLocal();
  const months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year} · $hour:$minute';
}
