import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:intl/intl.dart';

import '../../../core/models/diary_entry.dart';

class EntryDetailsSheet extends StatelessWidget {
  const EntryDetailsSheet({
    super.key,
    required this.entries,
    required this.onEdit,
    required this.onDelete,
  });

  final List<DiaryEntry> entries;

  final void Function({
    DiaryEntry? entry,
    DateTime? date,
  }) onEdit;

  final Future<void> Function(DiaryEntry entry) onDelete;

  Future<void> downloadPhoto(
    BuildContext context,
    String photoUrl,
  ) async {
    try {
      final response = await Dio().get<List<int>>(
        photoUrl,
        options: Options(
          responseType: ResponseType.bytes,
        ),
      );

      final bytes = response.data;

      if (bytes == null) {
        throw Exception('No image data');
      }

      await ImageGallerySaverPlus.saveImage(
        Uint8List.fromList(bytes),
        quality: 100,
        name: 'my_diary_${DateTime.now().millisecondsSinceEpoch}',
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo saved to your gallery.'),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not download this photo.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.76,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (_, controller) {
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              for (final entry in entries) ...[
                Text(
                  DateFormat.yMMMMd().format(entry.date),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                DetailRow(
                  icon: Icons.access_time,
                  label: 'Time',
                  value: DateFormat.jm().format(entry.entryTime),
                ),
                DetailRow(
                  icon: Icons.location_on_outlined,
                  label: 'Location',
                  value: entry.locationLabel ?? 'Not saved',
                ),
                const SizedBox(height: 14),
                Text(
                  'Description',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(entry.description),
                if (entry.photoUrls.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    'Photos',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 218,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: entry.photoUrls.length,
                      separatorBuilder: (_, __) {
                        return const SizedBox(width: 10);
                      },
                      itemBuilder: (_, index) {
                        final photoUrl = entry.photoUrls[index];

                        return SizedBox(
                          width: 240,
                          child: Column(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    photoUrl,
                                    width: 240,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) {
                                      return const Center(
                                        child: Icon(Icons.broken_image),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  downloadPhoto(context, photoUrl);
                                },
                                icon: const Icon(
                                  Icons.download_outlined,
                                ),
                                label: const Text('Download photo'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 6,
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          onEdit(entry: entry);
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await onDelete(entry);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                      ),
                    ],
                  ),
                ),
                if (entry != entries.last)
                  const Divider(height: 34),
              ],
            ],
          );
        },
      ),
    );
  }
}

class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 10),
          Text(
            '$label: ',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}