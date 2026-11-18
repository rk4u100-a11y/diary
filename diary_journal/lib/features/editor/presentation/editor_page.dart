import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/diary_entry.dart';
import '../../../core/services/diary_repository.dart';
import '../../../core/services/location_service.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    this.existing,
    required this.initialDate,
  });

  final DiaryEntry? existing;
  final DateTime initialDate;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController manualLocationController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<XFile> newPhotos = [];

  late DateTime selectedDate;
  late TimeOfDay selectedTime;
  late List<String> savedPhotoUrls;

  CapturedLocation? capturedLocation;
  bool geoTagEnabled = false;
  bool loadingLocation = false;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.existing;

    selectedDate = entry?.date ?? widget.initialDate;
    selectedTime = TimeOfDay.fromDateTime(entry?.entryTime ?? DateTime.now());
    descriptionController.text = entry?.description ?? '';
    savedPhotoUrls = [...(entry?.photoUrls ?? [])];

    if (entry?.latitude != null && entry?.longitude != null) {
      geoTagEnabled = true;
      capturedLocation = CapturedLocation(
        latitude: entry!.latitude!,
        longitude: entry.longitude!,
        label: entry.locationLabel ?? 'Saved location',
      );
      manualLocationController.text = entry.locationLabel ?? '';
    } else if (entry?.locationLabel != null) {
      manualLocationController.text = entry!.locationLabel!;
    }
  }

  @override
  void dispose() {
    descriptionController.dispose();
    manualLocationController.dispose();
    super.dispose();
  }

  Future<void> captureLocation() async {
    if (!geoTagEnabled) return;
    setState(() => loadingLocation = true);
    final location = await LocationService.capture();
    if (mounted) {
      setState(() {
        capturedLocation = location;
        loadingLocation = false;
      });
    }
  }

  Future<void> selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date != null) setState(() => selectedDate = date);
  }

  Future<void> selectEntryTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: selectedTime,
    );
    if (time != null) setState(() => selectedTime = time);
  }

  Future<void> selectPhotoFromGallery() async {
    final photo = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1600,
    );
    if (photo != null && mounted) setState(() => newPhotos.add(photo));
  }

  // ബാക്ക് ക്യാമറ നിർബന്ധമാക്കി ഫോട്ടോ എടുക്കുന്നു
  Future<void> capturePhotoFromCamera() async {
    final photo = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
      imageQuality: 75,
      maxWidth: 1600,
    );
    if (photo != null && mounted) setState(() => newPhotos.add(photo));
  }

  Future<void> saveEntry() async {
    if (descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write something before saving.')),
      );
      return;
    }

    setState(() => saving = true);

    try {
      final entryId = widget.existing?.id ?? const Uuid().v4();
      final localPhotoPaths = newPhotos.map((p) => p.path).toList();
      final entryTime = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );

      final entry = DiaryEntry(
        id: entryId,
        date: selectedDate,
        entryTime: entryTime,
        description: descriptionController.text.trim(),
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
        locationLabel: geoTagEnabled
            ? capturedLocation?.label
            : (manualLocationController.text.trim().isEmpty
                ? null
                : manualLocationController.text.trim()),
        latitude: geoTagEnabled ? capturedLocation?.latitude : null,
        longitude: geoTagEnabled ? capturedLocation?.longitude : null,
        reminderAt: widget.existing?.reminderAt,
        photoUrls: [...savedPhotoUrls, ...localPhotoPaths],
      );

      await DiaryRepository.instance.save(entry);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save entry: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Today’s Diary' : 'Edit Diary Entry'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            Row(
              children: [
                Expanded(
                  child: InfoTile(
                    icon: Icons.calendar_month,
                    title: 'Date',
                    value: DateFormat.yMMMd().format(selectedDate),
                    onTap: selectDate,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InfoTile(
                    icon: Icons.access_time,
                    title: 'Time',
                    value: selectedTime.format(context),
                    onTap: selectEntryTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.location_on_outlined, color: Colors.redAccent),
                      title: geoTagEnabled
                          ? Text(
                              loadingLocation
                                  ? 'Capturing location...'
                                  : capturedLocation?.label ?? 'Location unavailable',
                              style: const TextStyle(fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : TextField(
                              controller: manualLocationController,
                              style: const TextStyle(fontSize: 13),
                              decoration: const InputDecoration(
                                hintText: 'Enter location',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                      trailing: geoTagEnabled
                          ? IconButton(
                              iconSize: 20,
                              onPressed: loadingLocation ? null : captureLocation,
                              icon: const Icon(Icons.refresh),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: capturePhotoFromCamera,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.camera_alt_outlined,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                      size: 26,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Geo-tag location', style: TextStyle(fontSize: 14)),
              value: geoTagEnabled,
              onChanged: (enabled) {
                setState(() => geoTagEnabled = enabled);
                if (enabled) captureLocation();
              },
            ),
            const SizedBox(height: 12),
            Text('Description', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: descriptionController,
              minLines: 6,
              maxLines: 10,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Write about your day...',
              ),
            ),
            const SizedBox(height: 16),
            Text('Upload photo', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: selectPhotoFromGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Select photo from gallery'),
            ),
            const SizedBox(height: 12),
            if (savedPhotoUrls.isNotEmpty || newPhotos.isNotEmpty)
              SizedBox(
                height: 100,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ...savedPhotoUrls.map(
                      (url) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: url.startsWith('http')
                              ? Image.network(url, width: 100, height: 100, fit: BoxFit.cover)
                              : Image.file(File(url), width: 100, height: 100, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                    ...newPhotos.map(
                      (photo) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(File(photo.path), width: 100, height: 100, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: saving ? null : saveEntry,
                icon: const Icon(Icons.save_outlined),
                label: Text(
                  saving ? 'Saving...' : 'Save entry',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon),
              const SizedBox(height: 8),
              Text(title, style: Theme.of(context).textTheme.labelMedium),
              Text(value, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}