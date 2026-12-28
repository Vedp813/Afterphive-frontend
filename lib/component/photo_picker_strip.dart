import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';
import 'fun_widgets.dart';

/// Optional 1–2 hobby/profile photo picker that compresses on-device (~45 KB JPEG) for $0 storage.
class PhotoPickerStrip extends StatefulWidget {
  final List<String> photos;
  final ValueChanged<List<String>> onChanged;

  const PhotoPickerStrip({
    super.key,
    required this.photos,
    required this.onChanged,
  });

  @override
  State<PhotoPickerStrip> createState() => _PhotoPickerStripState();
}

class _PhotoPickerStripState extends State<PhotoPickerStrip> {
  final ImagePicker _picker = ImagePicker();
  bool _picking = false;

  Future<void> _pickPhoto(int slotIndex) async {
    if (_picking) return;

    ImageSource? source = ImageSource.gallery;
    if (!kIsWeb) {
      source = await showModalBottomSheet<ImageSource>(
        context: context,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from Library'),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined),
                  title: const Text('Take a Photo'),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (source == null || !mounted) return;

    setState(() => _picking = true);
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 900,
        imageQuality: 52,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 280 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Photo is a bit large — please pick a standard photo.'),
            ),
          );
        }
        return;
      }
      final dataUri = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      final next = [...widget.photos];
      if (slotIndex < next.length) {
        next[slotIndex] = dataUri;
      } else if (next.length < 2) {
        next.add(dataUri);
      }
      widget.onChanged(next);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open photos. Check photo permission in Settings.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removePhoto(int idx) {
    final next = [...widget.photos];
    if (idx >= 0 && idx < next.length) {
      next.removeAt(idx);
      widget.onChanged(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Text(
              'Profile / Activity Photos',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            SizedBox(width: 8),
            Text(
              'Optional · up to 2',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Add an action shot or casual portrait, or skip to use your monogram card.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildSlot(0, 'Main Photo'),
            const SizedBox(width: 12),
            _buildSlot(1, 'Activity Photo'),
          ],
        ),
      ],
    );
  }

  Widget _buildSlot(int idx, String label) {
    final hasPhoto = idx < widget.photos.length;
    final photoData = hasPhoto ? widget.photos[idx] : null;

    return Expanded(
      child: GestureDetector(
        onTap: () => _pickPhoto(idx),
        child: Container(
          height: 124,
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hasPhoto ? AppColors.brand.withValues(alpha: 0.4) : AppColors.border,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (photoData != null)
                  ProfilePhotoImage(photoData: photoData, fit: BoxFit.cover)
                else
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.add_a_photo_outlined,
                          size: 17,
                          color: AppColors.brand,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                if (hasPhoto)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: GestureDetector(
                      onTap: () => _removePhoto(idx),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
