/*
 * @empresa Bigbitbyte
 * @descripción Módulo de cámara del evento, previsualización, cupo de fotos y cooldown.
 */

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/guest_invitation_models.dart';
import '../utils/image_compressor.dart';

Future<bool> showPhotoPreviewDialog({
  required BuildContext context,
  required File imageFile,
  required int fileSizeBytes,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Previsualizar fotografía'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: Image.file(
                    imageFile,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox(
                        height: 180,
                        child: Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            size: 48,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Imagen comprimida lista para enviar (${ImageCompressor.formatBytes(fileSizeBytes)}).',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF475569), fontSize: 13),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Descartar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('Subir foto'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
            ),
          ),
        ],
      );
    },
  );

  return confirmed ?? false;
}

class EventPhotoCameraSection extends StatelessWidget {
  const EventPhotoCameraSection({
    required this.checkedIn,
    required this.canUploadPhotos,
    required this.photoQuota,
    required this.cooldownSecondsRemaining,
    required this.isRefreshingPass,
    required this.isProcessingPhoto,
    required this.onRefreshPass,
    required this.onCapturePhoto,
    this.processingStatusText,
    this.feedbackMessage,
    this.errorMessage,
    super.key,
  });

  final bool checkedIn;
  final bool canUploadPhotos;
  final PhotoQuota? photoQuota;
  final int cooldownSecondsRemaining;
  final bool isRefreshingPass;
  final bool isProcessingPhoto;
  final String? processingStatusText;
  final String? feedbackMessage;
  final String? errorMessage;
  final VoidCallback onRefreshPass;
  final VoidCallback onCapturePhoto;

  @override
  Widget build(BuildContext context) {
    if (!checkedIn) {
      return _buildCheckInPendingCard();
    }

    if (canUploadPhotos && photoQuota != null) {
      return _buildActiveCameraCard(photoQuota!);
    }

    return _buildUnavailableCameraCard();
  }

  Widget _buildCheckInPendingCard() {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: Color(0xFFB45309),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Cámara del Evento',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Tu cámara se desbloqueará cuando escaneen tu código QR en la entrada del evento.',
              style: TextStyle(color: Color(0xFF475569), height: 1.45),
            ),
            const SizedBox(height: 16),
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
                isRefreshingPass ? 'Actualizando...' : 'Actualizar estado',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveCameraCard(PhotoQuota quota) {
    final guestExhausted = quota.guestRemaining <= 0;
    final eventExhausted = quota.remainingTotal <= 0;
    final inCooldown = cooldownSecondsRemaining > 0;
    final canTapCapture =
        !isProcessingPhoto &&
        !isRefreshingPass &&
        !inCooldown &&
        !guestExhausted &&
        !eventExhausted;

    final progress = quota.limitTotal > 0
        ? (quota.usedTotal / quota.limitTotal).clamp(0.0, 1.0)
        : 0.0;

    final String buttonLabel;
    if (isProcessingPhoto) {
      buttonLabel = processingStatusText ?? 'Procesando fotografía...';
    } else if (eventExhausted || guestExhausted) {
      buttonLabel = 'Límite alcanzado';
    } else if (inCooldown) {
      buttonLabel = 'Espera ${cooldownSecondsRemaining}s';
    } else {
      buttonLabel = 'Tomar foto';
    }

    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.photo_camera_outlined,
                    color: Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Cámara del Evento',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar estado',
                  onPressed: isRefreshingPass || isProcessingPhoto
                      ? null
                      : onRefreshPass,
                  icon: isRefreshingPass
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Te quedan ${quota.guestRemaining} de ${quota.guestLimit} fotos',
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        '${quota.usedTotal} / ${quota.limitTotal} fotos en el evento',
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFE2E8F0),
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                ],
              ),
            ),
            if (inCooldown) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.timer_outlined,
                      color: Color(0xFFB45309),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Espera ${cooldownSecondsRemaining}s para tomar otra fotografía.',
                        style: const TextStyle(
                          color: Color(0xFFB45309),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (eventExhausted) ...[
              const SizedBox(height: 12),
              Text(
                'El evento alcanzó el límite máximo de ${quota.limitTotal} fotografías.',
                style: const TextStyle(color: Color(0xFFB45309)),
              ),
            ] else if (guestExhausted) ...[
              const SizedBox(height: 12),
              Text(
                'Alcanzaste tu límite de ${quota.guestLimit} fotografías para este evento.',
                style: const TextStyle(color: Color(0xFFB45309)),
              ),
            ],
            if (feedbackMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                feedbackMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF15803D),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFB91C1C),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: canTapCapture ? onCapturePhoto : null,
              icon: isProcessingPhoto
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.camera_alt_rounded),
              label: Text(buttonLabel),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnavailableCameraCard() {
    final quota = photoQuota;
    final String description;

    if (quota == null) {
      description =
          'La cámara del evento no está habilitada para este pase o plan.';
    } else if (!quota.hasAnyCheckIn) {
      description =
          'La cámara se habilitará cuando se registre el primer ingreso en recepción.';
    } else if (quota.remainingTotal <= 0) {
      description =
          'Se alcanzó el límite máximo de ${quota.limitTotal} fotografías del evento.';
    } else if (quota.guestRemaining <= 0) {
      description =
          'Alcanzaste tu límite de ${quota.guestLimit} fotografías para este evento.';
    } else {
      description = 'La captura de fotografías no está disponible en este momento.';
    }

    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Cámara del Evento',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: const TextStyle(color: Color(0xFF475569), height: 1.45),
            ),
            const SizedBox(height: 14),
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
                isRefreshingPass ? 'Actualizando...' : 'Actualizar estado',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
