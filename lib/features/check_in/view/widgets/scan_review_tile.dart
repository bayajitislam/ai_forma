import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ai_forma/core/material.dart';
import 'package:ai_forma/core/theme/app_colors.dart';
import 'package:ai_forma/core/widgets/app_loader.dart';
import 'package:ai_forma/features/check_in/constants/check_in_strings.dart';
import 'package:ai_forma/features/check_in/models/scan_validation_model.dart';
import 'package:ai_forma/features/check_in/view/pages/camera_capture_view.dart';

class ScanReviewTile extends StatelessWidget {
  const ScanReviewTile({
    super.key,
    required this.label,
    this.angle,
    this.file,
    this.imagePath,
    this.checkDetail,
    this.isValidating = false,
  });

  final String label;
  final ScanAngle? angle;
  final File? file;
  final String? imagePath;
  final ViewCheckDetail? checkDetail;
  final bool isValidating;

  @override
  Widget build(BuildContext context) {
    final bool hasResult = checkDetail != null && !isValidating;
    final bool isValid = hasResult && checkDetail!.isValid;
    final bool hasError = hasResult && !checkDetail!.isValid;

    Widget imageContent;
    if (file != null) {
      imageContent = _UploadedImageThumb(file: file!, label: label);
    } else if (imagePath != null && imagePath!.isNotEmpty) {
      imageContent = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.asset(imagePath!, fit: BoxFit.cover),
      );
    } else {
      imageContent = const Icon(Icons.image, color: AppColors.textSecondary);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasError
              ? Colors.redAccent.withValues(alpha: 0.5)
              : AppColors.cardBorder,
          width: hasError ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: imageContent,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (isValidating)
                      const Text(
                        CheckInStrings.checkingImageQuality,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (isValidating)
                const AppLoader(color: AppColors.brandTeal, size: 20)
              else if (isValid)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.brandTeal,
                  size: 24,
                )
              else if (hasError)
                const Icon(
                  Icons.cancel_rounded,
                  color: Colors.redAccent,
                  size: 24,
                )
              else
                const Icon(
                  Icons.check_circle_outline,
                  color: AppColors.textSecondary,
                  size: 24,
                ),
            ],
          ),
          if (hasError && checkDetail != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 14,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      checkDetail!.displayReason,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Thumbnail of the exact bytes that are uploaded for validation.
///
/// Reads the file fresh instead of using [Image.file], whose cache is keyed by
/// path: Android's picker reuses names like `scaled_60.jpg`, which could show
/// an older image than the one actually sent. Tap to view it full screen.
class _UploadedImageThumb extends StatefulWidget {
  const _UploadedImageThumb({required this.file, required this.label});

  final File file;
  final String label;

  @override
  State<_UploadedImageThumb> createState() => _UploadedImageThumbState();
}

class _UploadedImageThumbState extends State<_UploadedImageThumb> {
  late Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = widget.file.readAsBytes();
  }

  @override
  void didUpdateWidget(covariant _UploadedImageThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A retake sets a new File, so re-read the bytes.
    if (!identical(oldWidget.file, widget.file)) {
      _bytes = widget.file.readAsBytes();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return const Center(
            child: AppLoader(color: AppColors.brandTeal, size: 16),
          );
        }
        return GestureDetector(
          onTap: () => _UploadedImageViewer.show(context, widget.label, bytes),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: Colors.black,
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Icon(
                      Icons.zoom_in_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Full-screen, zoomable view of the uploaded bytes with their pixel size
/// and file size.
class _UploadedImageViewer extends StatelessWidget {
  const _UploadedImageViewer({required this.label, required this.bytes});

  final String label;
  final Uint8List bytes;

  static Future<void> show(
    BuildContext context,
    String label,
    Uint8List bytes,
  ) {
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _UploadedImageViewer(label: label, bytes: bytes),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizeKb = (bytes.lengthInBytes / 1024).toStringAsFixed(0);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(label),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: FutureBuilder<ui.Image>(
                future: decodeImageFromList(bytes),
                builder: (context, snapshot) {
                  final img = snapshot.data;
                  final dims = img == null
                      ? ''
                      : '${img.width}x${img.height} px · ';
                  return Text(
                    'Image sent for validation · $dims$sizeKb KB',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
