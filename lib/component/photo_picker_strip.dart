import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';
import 'fun_widgets.dart';

/// Optional 1–2 hobby/profile photo picker that EXIF-strips & compresses on-device (~45 KB JPEG) for $0 storage.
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
    final palette = AppPalette.of(context);

    ImageSource? source = ImageSource.gallery;
    if (!kIsWeb) {
      source = await showModalBottomSheet<ImageSource>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: palette.card,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  minVerticalPadding: 14,
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from Library'),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
                ListTile(
                  minVerticalPadding: 14,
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
        requestFullMetadata: false, // EXIF-stripped privacy-safe pick
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 280 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('Photo is a bit large — please pick a standard photo.'),
            ),
          );
        }
        return;
      }
      String mime = 'image/jpeg';
      if (bytes.length >= 4 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        mime = 'image/png';
      } else if (bytes.length >= 12 &&
          bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46 &&
          bytes[8] == 0x57 &&
          bytes[9] == 0x45 &&
          bytes[10] == 0x42 &&
          bytes[11] == 0x50) {
        mime = 'image/webp';
      }
      final dataUri = 'data:$mime;base64,${base64Encode(bytes)}';
      final next = [...widget.photos];
      if (slotIndex < next.length) {
        next[slotIndex] = dataUri;
      } else if (next.length < 2) {
        next.add(dataUri);
      }
      widget.onChanged(next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Could not open photos. Check photo permission in Settings.'),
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
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Profile / Activity Photos',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            Text(
              'Optional · up to 2',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Add an action shot or casual portrait, or skip to use your monogram card.',
          style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildSlot(context, 0, 'Main Photo'),
            const SizedBox(width: 12),
            _buildSlot(context, 1, 'Activity Photo'),
          ],
        ),
      ],
    );
  }

  Widget _buildSlot(BuildContext context, int idx, String label) {
    final palette = AppPalette.of(context);
    final hasPhoto = idx < widget.photos.length;
    final photoData = hasPhoto ? widget.photos[idx] : null;

    return Expanded(
      child: Semantics(
        button: true,
        label: hasPhoto ? 'Change $label' : 'Add $label',
        child: GestureDetector(
          onTap: () => _pickPhoto(idx),
          child: Container(
            height: 126,
            decoration: BoxDecoration(
              color: palette.subtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hasPhoto
                    ? AppColors.brand.withValues(alpha: 0.45)
                    : palette.border,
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
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: palette.card,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.add_a_photo_outlined,
                            size: 18,
                            color: AppColors.brand,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (hasPhoto)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Semantics(
                        button: true,
                        label: 'Remove $label',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _removePhoto(idx),
                          child: Container(
                            width: 48,
                            height: 48,
                            alignment: Alignment.topRight,
                            padding: const EdgeInsets.all(8),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
