/*
 * @empresa Bigbitbyte
 * @descripción Control de llegada del evento de hoy: lista de invitados y escáner QR continuo.
 */

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../models/organizer_models.dart';
import '../../services/api_service.dart';
import '../../services/organizer_api_service.dart';

typedef OrganizerScannerBuilder =
    Widget Function(BuildContext context, void Function(String rawValue) onDetect);

class OrganizerEventDayScreen extends StatefulWidget {
  const OrganizerEventDayScreen({
    required this.session,
    required this.event,
    this.scannerBuilder,
    super.key,
  });

  final OrganizerAuthSession session;
  final OrganizerEvent event;
  final OrganizerScannerBuilder? scannerBuilder;

  @override
  State<OrganizerEventDayScreen> createState() =>
      _OrganizerEventDayScreenState();
}

class _OrganizerEventDayScreenState extends State<OrganizerEventDayScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  MobileScannerController? _scannerController;
  List<OrganizerGuest> _guests = const <OrganizerGuest>[];
  bool _isLoadingGuests = true;
  String? _guestsError;
  String _searchQuery = '';

  bool _isProcessingScan = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    _loadGuests();
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    _scannerController?.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) {
      return;
    }

    if (_tabController.index == 1) {
      _ensureScannerStarted();
    } else {
      _scannerController?.stop();
    }
    if (mounted) {
      setState(() {});
    }
  }

  MobileScannerController _getOrCreateScannerController() {
    return _scannerController ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.qrCode],
    );
  }

  Future<void> _ensureScannerStarted() async {
    if (widget.scannerBuilder != null || _isProcessingScan) {
      return;
    }
    try {
      await _getOrCreateScannerController().start();
    } on Exception {
      // El widget MobileScanner maneja el inicio automático si el controlador aún se está montando.
    }
  }

  Future<void> _loadGuests() async {
    setState(() {
      _isLoadingGuests = true;
      _guestsError = null;
    });

    try {
      final guests = await context
          .read<OrganizerApiService>()
          .fetchEventGuests(widget.session.token, widget.event.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _guests = guests;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _guestsError = error.message);
      }
    } on Exception {
      if (mounted) {
        setState(() {
          _guestsError = 'No fue posible cargar la lista de invitados.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingGuests = false);
      }
    }
  }

  Future<void> _handleQrValue(String rawValue) async {
    if (_isProcessingScan) {
      return;
    }

    final qrToken = extractQrUuid(rawValue);
    if (qrToken == null) {
      _isProcessingScan = true;
      if (widget.scannerBuilder == null) {
        await _scannerController?.stop();
      }
      if (mounted) {
        await _showScanErrorDialog(
          'El código escaneado no contiene un token UUID válido.',
        );
      }
      _isProcessingScan = false;
      if (mounted && _tabController.index == 1) {
        await _ensureScannerStarted();
      }
      return;
    }

    final organizerApi = context.read<OrganizerApiService>();
    setState(() => _isProcessingScan = true);
    if (widget.scannerBuilder == null) {
      await _scannerController?.stop();
    }

    try {
      final result = await organizerApi.checkInQr(
        widget.session.token,
        widget.event.id,
        qrToken,
      );
      if (!mounted) {
        return;
      }

      _applyCheckInToLocalList(result.guest, qrToken);
      await _showArrivalSuccessDialog(result);
    } on ApiException catch (error) {
      if (mounted) {
        await _showScanErrorDialog(error.message);
      }
    } on Exception {
      if (mounted) {
        await _showScanErrorDialog(
          'No fue posible conectar con el servidor para validar el QR.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessingScan = false);
        if (_tabController.index == 1) {
          await _ensureScannerStarted();
        }
      }
    }
  }

  void _applyCheckInToLocalList(OrganizerGuest checkedGuest, String qrToken) {
    final attendedAt =
        checkedGuest.attendedAt ?? DateTime.now().toIso8601String();
    final updatedList = List<OrganizerGuest>.from(_guests);
    final index = updatedList.indexWhere(
      (g) =>
          (checkedGuest.id != 0 && g.id == checkedGuest.id) ||
          (qrToken.isNotEmpty &&
              g.qrToken.toLowerCase() == qrToken.toLowerCase()),
    );

    if (index >= 0) {
      final existing = updatedList[index];
      updatedList[index] = existing.copyWith(
        name: checkedGuest.name.isNotEmpty ? checkedGuest.name : existing.name,
        attendedAt: attendedAt,
        category: checkedGuest.category ?? existing.category,
        tableNumber: checkedGuest.tableNumber ?? existing.tableNumber,
        seatNumber: checkedGuest.seatNumber ?? existing.seatNumber,
      );
    } else {
      updatedList.insert(0, checkedGuest.copyWith(attendedAt: attendedAt));
    }

    setState(() {
      _guests = updatedList;
    });
  }

  Future<void> _showArrivalSuccessDialog(CheckInQrResult result) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ArrivalSuccessDialog(result: result),
    );
  }

  Future<void> _showScanErrorDialog(String message) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: Color(0xFFB91C1C)),
              SizedBox(width: 8),
              Expanded(child: Text('No se pudo validar el QR')),
            ],
          ),
          content: Text(message),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Seguir escaneando'),
            ),
          ],
        );
      },
    );
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    if (_isProcessingScan) {
      return;
    }

    final raw = capture.barcodes
        .map((barcode) => barcode.rawValue)
        .whereType<String>()
        .map((value) => value.trim())
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');

    if (raw.isEmpty) {
      return;
    }

    _handleQrValue(raw);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event.name),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(
              icon: Icon(Icons.people_outline),
              text: 'Lista de Invitados',
            ),
            Tab(
              icon: Icon(Icons.qr_code_scanner_rounded),
              text: 'Escanear QR',
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [_buildGuestsListTab(), _buildScannerTab()],
        ),
      ),
    );
  }

  Widget _buildGuestsListTab() {
    final normalizedQuery = _searchQuery.trim().toLowerCase();
    final filteredGuests = normalizedQuery.isEmpty
        ? _guests
        : _guests
              .where(
                (guest) => guest.name.toLowerCase().contains(normalizedQuery),
              )
              .toList(growable: false);

    final arrivedCount = _guests.where((g) => g.hasAttended).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() => _searchQuery = value);
                      },
                      decoration: InputDecoration(
                        hintText: 'Buscar invitado por nombre',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: () => _tabController.animateTo(1),
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('Escanear QR'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Asistencia: $arrivedCount de ${_guests.length} invitados',
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Actualizar lista',
                    onPressed: _isLoadingGuests ? null : _loadGuests,
                    icon: const Icon(Icons.refresh, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(child: _buildGuestsBody(filteredGuests)),
      ],
    );
  }

  Widget _buildGuestsBody(List<OrganizerGuest> filteredGuests) {
    if (_isLoadingGuests && _guests.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_guestsError != null && _guests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _guestsError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFB91C1C)),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadGuests,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (filteredGuests.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadGuests,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 36),
            Center(
              child: Text(
                _searchQuery.isEmpty
                    ? 'Aún no hay invitados registrados en este evento.'
                    : 'No se encontraron invitados que coincidan con "$_searchQuery".',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF64748B)),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadGuests,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        itemCount: filteredGuests.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final guest = filteredGuests[index];
          return _GuestCheckInCard(guest: guest);
        },
      ),
    );
  }

  Widget _buildScannerTab() {
    if (widget.scannerBuilder != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          widget.scannerBuilder!(context, _handleQrValue),
          if (_isProcessingScan) _buildProcessingOverlay(),
        ],
      );
    }

    final controller = _getOrCreateScannerController();

    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(controller: controller, onDetect: _onBarcodeDetect),
        IgnorePointer(
          child: Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ),
        Positioned(
          top: 16,
          right: 16,
          child: CircleAvatar(
            backgroundColor: Colors.black54,
            child: IconButton(
              tooltip: 'Activar o desactivar flash',
              color: Colors.white,
              onPressed: controller.toggleTorch,
              icon: ValueListenableBuilder<MobileScannerState>(
                valueListenable: controller,
                builder: (context, state, child) {
                  return Icon(
                    state.torchState == TorchState.on
                        ? Icons.flash_on
                        : Icons.flash_off,
                  );
                },
              ),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 28,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Apunta la cámara al QR del invitado para registrar su entrada',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        if (_isProcessingScan) _buildProcessingOverlay(),
      ],
    );
  }

  Widget _buildProcessingOverlay() {
    return Container(
      color: Colors.black54,
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 12),
            Text(
              'Validando pase QR...',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestCheckInCard extends StatelessWidget {
  const _GuestCheckInCard({required this.guest});

  final OrganizerGuest guest;

  @override
  Widget build(BuildContext context) {
    final category = guest.category;
    final categoryColor = Color(
      parseHexColorValue(category?.color) ?? 0xFF64748B,
    );
    final hasArrived = guest.hasAttended;

    final tableParts = <String>[];
    if (guest.tableNumber != null) {
      tableParts.add('Mesa ${guest.tableNumber}');
      if (guest.seatNumber != null) {
        tableParts.add('Silla ${guest.seatNumber}');
      }
    }

    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    guest.name,
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (category != null && category.name.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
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
                              Text(
                                category.name,
                                style: TextStyle(
                                  color: categoryColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (tableParts.isNotEmpty)
                        Text(
                          tableParts.join(' · '),
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: hasArrived
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                hasArrived ? 'Llegó' : 'Pendiente',
                style: TextStyle(
                  color: hasArrived
                      ? const Color(0xFF15803D)
                      : const Color(0xFF64748B),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArrivalSuccessDialog extends StatefulWidget {
  const _ArrivalSuccessDialog({required this.result});

  final CheckInQrResult result;

  @override
  State<_ArrivalSuccessDialog> createState() => _ArrivalSuccessDialogState();
}

class _ArrivalSuccessDialogState extends State<_ArrivalSuccessDialog> {
  Timer? _autoCloseTimer;

  @override
  void initState() {
    super.initState();
    _autoCloseTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  void dispose() {
    _autoCloseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guest = widget.result.guest;
    final details = <String>[];
    if (guest.category != null && guest.category!.name.isNotEmpty) {
      details.add(guest.category!.name);
    }
    if (guest.tableNumber != null) {
      final seatText = guest.seatNumber != null
          ? ' · Silla ${guest.seatNumber}'
          : '';
      details.add('Mesa ${guest.tableNumber}$seatText');
    }

    return Dialog(
      backgroundColor: const Color(0xFF16A34A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 56,
            ),
            const SizedBox(height: 12),
            Text(
              '${guest.name} llegó',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (widget.result.alreadyCheckedIn) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'Ya tenía check-in registrado',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (details.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                details.join(' · '),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFDCFCE7),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  _autoCloseTimer?.cancel();
                  Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF15803D),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text(
                  'Siguiente',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
