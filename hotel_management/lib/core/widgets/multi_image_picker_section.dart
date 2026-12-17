import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/media_url.dart';
import 'package:image_picker/image_picker.dart';

/// Reusable up-to-5 photo picker & uploader for Hotel Admin and Vendor profiles.
class MultiImagePickerSection extends StatefulWidget {
  const MultiImagePickerSection({
    required this.images,
    required this.uploadEndpoint,
    required this.onChanged,
    this.maxImages = 5,
    this.title = 'Hotel Photos (up to 5)',
    this.addButtonLabel,
    this.previewWidth = 76,
    this.previewHeight = 64,
    super.key,
  });

  final List<String> images;
  final String uploadEndpoint;
  final ValueChanged<List<String>> onChanged;
  final int maxImages;
  final String title;
  final String? addButtonLabel;
  final double previewWidth;
  final double previewHeight;

  @override
  State<MultiImagePickerSection> createState() =>
      _MultiImagePickerSectionState();
}

class _MultiImagePickerSectionState extends State<MultiImagePickerSection> {
  final ImagePicker _picker = ImagePicker();
  bool _uploading = false;
  String? _error;

  String _mimeForPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  Future<void> _pickImages() async {
    final remaining = widget.maxImages - widget.images.length;
    if (remaining <= 0 || _uploading) return;

    final picked = await _picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;

    final toUpload = picked.take(remaining).toList();
    setState(() {
      _uploading = true;
      _error = null;
    });

    final next = List<String>.from(widget.images);
    try {
      final api = sl<ApiClient>();
      for (final file in toUpload) {
        final bytes = await file.readAsBytes();
        final b64 = base64Encode(bytes);
        final res = await api.post<Map<String, dynamic>>(
          widget.uploadEndpoint,
          data: {
            'mimeType': _mimeForPath(file.name.isNotEmpty ? file.name : file.path),
            'dataBase64': b64,
          },
        );
        final url = res.data?['data']?['url']?.toString();
        if (url != null && url.isNotEmpty && next.length < widget.maxImages) {
          next.add(url);
        }
      }
      widget.onChanged(next);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Upload failed: ${formatErrorMessage(e)}');
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${widget.title} (${widget.images.length}/${widget.maxImages})',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (widget.images.length < widget.maxImages)
              OutlinedButton.icon(
                onPressed: _uploading ? null : _pickImages,
                icon: _uploading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text(
                  _uploading
                      ? 'Uploading...'
                      : (widget.addButtonLabel ?? 'Add Photos'),
                ),
              ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(
            _error!,
            style: const TextStyle(color: AppColors.error, fontSize: 12),
          ),
        ],
        if (widget.images.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(widget.images.length, (i) {
              final url = widget.images[i];
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      resolveMediaUrl(url),
                      width: widget.previewWidth,
                      height: widget.previewHeight,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: widget.previewWidth,
                        height: widget.previewHeight,
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: InkWell(
                      onTap: () {
                        final next = List<String>.from(widget.images)
                          ..removeAt(i);
                        widget.onChanged(next);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.black87,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ],
    );
  }
}
