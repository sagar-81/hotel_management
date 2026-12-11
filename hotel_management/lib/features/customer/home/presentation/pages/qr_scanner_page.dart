import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Full-screen camera QR code scanner for scanning hotel table QR codes,
/// with graceful fallback for insecure HTTP web origins or missing cameras.
class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualController = TextEditingController();
  bool _handled = false;
  bool _analyzingImage = false;

  bool get _isInsecureWebOrigin {
    if (!kIsWeb) return false;
    final uri = Uri.base;
    final host = uri.host.toLowerCase();
    return uri.scheme == 'http' &&
        host != 'localhost' &&
        host != '127.0.0.1' &&
        host != '[::1]';
  }

  @override
  void dispose() {
    _controller.dispose();
    _manualController.dispose();
    super.dispose();
  }

  void _submitResult(String raw) {
    final trimmed = raw.trim();
    if (_handled || trimmed.isEmpty) return;
    _handled = true;
    Navigator.of(context).pop(trimmed);
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) {
        _submitResult(raw);
        return;
      }
    }
  }

  Future<void> _scanFromGallery() async {
    if (kIsWeb || _analyzingImage) return;
    setState(() => _analyzingImage = true);
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final capture = await _controller.analyzeImage(picked.path);
      final raw = capture?.barcodes
          .map((b) => b.rawValue?.trim() ?? '')
          .firstWhere((v) => v.isNotEmpty, orElse: () => '');
      if (raw != null && raw.isNotEmpty) {
        _submitResult(raw);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No QR code found in the selected image.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not scan QR from that image.')),
        );
      }
    } finally {
      if (mounted) setState(() => _analyzingImage = false);
    }
  }

  Future<void> _openManualDialog() async {
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Enter QR Link or Token'),
          content: TextField(
            controller: _manualController,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Paste /qr/... URL or table token',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(_manualController.text),
              child: const Text('Open Menu'),
            ),
          ],
        );
      },
    );
    if (value != null && value.trim().isNotEmpty && mounted) {
      _submitResult(value);
    }
  }

  Widget _buildFallbackView({
    required String title,
    required String subtitle,
    bool showRetry = false,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF141B2D),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.blueAccent.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: Colors.lightBlueAccent,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _manualController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Paste QR link or table token',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.06),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white24),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white24),
                    ),
                  ),
                  onSubmitted: _submitResult,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _submitResult(_manualController.text),
                    icon: const Icon(Icons.restaurant_menu_rounded),
                    label: const Text('Open Menu'),
                  ),
                ),
                if (showRetry) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => _controller.start(),
                    icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
                    label: const Text(
                      'Retry Camera',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
                if (!kIsWeb) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _analyzingImage ? null : _scanFromGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      _analyzingImage ? 'Scanning Image...' : 'Scan QR from Gallery',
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

  @override
  Widget build(BuildContext context) {
    final showCamera = !_isInsecureWebOrigin;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scan Table QR'),
        actions: [
          if (showCamera) ...[
            IconButton(
              tooltip: 'Toggle Flash',
              icon: const Icon(Icons.flash_on_outlined),
              onPressed: _controller.toggleTorch,
            ),
            IconButton(
              tooltip: 'Switch Camera',
              icon: const Icon(Icons.cameraswitch_outlined),
              onPressed: _controller.switchCamera,
            ),
          ],
          if (!kIsWeb)
            IconButton(
              tooltip: 'Scan from Gallery',
              icon: const Icon(Icons.photo_library_outlined),
              onPressed: _analyzingImage ? null : _scanFromGallery,
            ),
        ],
      ),
      body: showCamera
          ? Stack(
              alignment: Alignment.center,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) {
                    final isUnsupported =
                        error.errorCode == MobileScannerErrorCode.unsupported;
                    final title = isUnsupported
                        ? 'Browser Camera Not Available'
                        : 'Camera Permission Needed';
                    final subtitle = kIsWeb
                        ? 'This browser cannot access the camera here (live web camera requires HTTPS or localhost). You can scan the table QR directly with your phone\'s Camera app, or paste the QR link/token below.'
                        : (error.errorDetails?.message ??
                            'Please allow camera access or scan a QR image from your gallery.');
                    return _buildFallbackView(
                      title: title,
                      subtitle: subtitle,
                      showRetry: !isUnsupported,
                    );
                  },
                ),
                IgnorePointer(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 36,
                  left: 20,
                  right: 20,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Point your camera at the hotel table QR code',
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      ActionChip(
                        backgroundColor: Colors.white12,
                        side: const BorderSide(color: Colors.white24),
                        label: const Text(
                          'Enter QR Code',
                          style: TextStyle(color: Colors.white),
                        ),
                        avatar: const Icon(
                          Icons.keyboard_alt_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                        onPressed: _openManualDialog,
                      ),
                    ],
                  ),
                ),
              ],
            )
          : _buildFallbackView(
              title: 'Live Camera Blocked on HTTP',
              subtitle:
                  'Browsers block live camera video on http://${Uri.base.host} (HTTPS or localhost is required).\n\nOn your phone, open the native Camera app / Google Lens to scan the table QR directly, or paste the QR link/token below.',
            ),
    );
  }
}
