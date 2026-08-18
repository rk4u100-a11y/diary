import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/diary_entry.dart';
import '../../../core/services/diary_repository.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/photo_service.dart';
import '../../../core/services/speech_service.dart';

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
  final TextEditingController descriptionController =
      TextEditingController();

  final TextEditingController manualLocationController =
      TextEditingController();

  final SpeechService speechService = SpeechService();

  final List<XFile> newPhotos = [];

  late DateTime selectedDate;
  late TimeOfDay selectedTime;
  late List<String> savedPhotoUrls;

  CapturedLocation? capturedLocation;
  DateTime? reminderTime;

  bool geoTagEnabled = true;
  bool loadingLocation = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();

    final entry = widget.existing;

    selectedDate = entry?.date ?? widget.initialDate;

    selectedTime = TimeOfDay.fromDateTime(
      entry?.entryTime ?? DateTime.now(),
    );

    descriptionController.text = entry?.description ?? '';
    reminderTime = entry?.reminderAt;
    savedPhotoUrls = [...(entry?.photoUrls ?? [])];

    if (entry?.latitude != null && entry?.longitude != null) {
      capturedLocation = CapturedLocation(
        latitude: entry!.latitude!,
        longitude: entry.longitude!,
        label: entry.locationLabel ?? 'Saved location',
      );

      manualLocationController.text = entry.locationLabel ?? '';
      loadingLocation = false;
    } else if (entry?.locationLabel != null) {
      geoTagEnabled = false;
      manualLocationController.text = entry!.locationLabel!;
      loadingLocation = false;
    } else {
      captureLocation();
    }
  }

  @override
  void dispose() {
    descriptionController.dispose();
    manualLocationController.dispose();
    super.dispose();
  }

  Future<void> captureLocation() async {
    if (!geoTagEnabled) {
      return;
    }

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

    if (date != null) {
      setState(() => selectedDate = date);
    }
  }

  Future<void> selectEntryTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: selectedTime,
    );

    if (time != null) {
      setState(() => selectedTime = time);
    }
  }

  Future<void> selectReminder() async {
    final initialTime = TimeOfDay.fromDateTime(
      reminderTime ?? DateTime.now().add(const Duration(hours: 1)),
    );

    final time = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );

    if (time == null) {
      return;
    }

    var reminder = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      time.hour,
      time.minute,
    );

    if (reminder.isBefore(DateTime.now())) {
      reminder = DateTime.now().add(
        const Duration(minutes: 1),
      );
    }

    setState(() => reminderTime = reminder);
  }

  Future<void> selectPhoto() async {
    final photo = await PhotoService.instance.selectPhoto();

    if (photo != null && mounted) {
      setState(() => newPhotos.add(photo));
    }
  }

  Future<void> toggleVoiceTyping() async {
    if (speechService.isListening) {
      await speechService.stop();

      if (mounted) {
        setState(() {});
      }

      return;
    }

    final oldText = descriptionController.text;

    final started = await speechService.start((words) {
      final newText = oldText.isEmpty ? words : '$oldText $words';

      descriptionController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: newText.length,
        ),
      );

      if (mounted) {
        setState(() {});
      }
    });

    if (!started && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Voice typing is unavailable. Allow microphone permission.',
          ),
        ),
      );
    }

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> saveEntry() async {
    if (descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Write something before saving.'),
        ),
      );
      return;
    }

    setState(() => saving = true);

    try {
      final entryId = widget.existing?.id ?? const Uuid().v4();

      final uploadedPhotoUrls = await Future.wait(
        newPhotos.map(
          (photo) {
            return PhotoService.instance.uploadPhoto(
              file: photo,
              entryId: entryId,
            );
          },
        ),
      );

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
        latitude: geoTagEnabled
            ? capturedLocation?.latitude
            : null,
        longitude: geoTagEnabled
            ? capturedLocation?.longitude
            : null,
        reminderAt: reminderTime,
        photoUrls: [
          ...savedPhotoUrls,
          ...uploadedPhotoUrls,
        ],
      );

      await DiaryRepository.instance.save(entry);

      if (reminderTime != null &&
          reminderTime!.isAfter(DateTime.now())) {
        await NotificationService.instance.schedule(
          id: entry.id.hashCode,
          when: reminderTime!,
          body: entry.description,
        );
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save entry: $error'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null
              ? 'Today’s Diary'
              : 'Edit Diary Entry',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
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
              IconButton(
                onPressed: selectPhoto,
                tooltip: 'Select photo',
                icon: const Icon(
                  Icons.add_photo_alternate_outlined,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: selectReminder,
              icon: const Icon(Icons.alarm_add_outlined),
              label: Text(
                reminderTime == null
                    ? 'Add reminder'
                    : 'Reminder: ${DateFormat.jm().format(reminderTime!)}',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: geoTagEnabled
                  ? Text(
                      loadingLocation
                          ? 'Capturing current location...'
                          : capturedLocation?.label ??
                              'Location unavailable',
                    )
                  : TextField(
                      controller: manualLocationController,
                      decoration: const InputDecoration(
                        hintText: 'Enter location manually',
                        border: InputBorder.none,
                      ),
                    ),
              subtitle: geoTagEnabled && capturedLocation == null
                  ? const Text(
                      'Enable location or tap refresh.',
                    )
                  : null,
              trailing: geoTagEnabled
                  ? IconButton(
                      onPressed:
                          loadingLocation ? null : captureLocation,
                      icon: const Icon(Icons.refresh),
                    )
                  : null,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Geo-tag location'),
            subtitle: Text(
              geoTagEnabled
                  ? 'ON — current location is automatic'
                  : 'OFF — enter location manually',
            ),
            value: geoTagEnabled,
            onChanged: (enabled) {
              setState(() => geoTagEnabled = enabled);

              if (enabled) {
                captureLocation();
              }
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Description',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: descriptionController,
            minLines: 7,
            maxLines: 12,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Write about your day...',
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: toggleVoiceTyping,
              icon: Icon(
                speechService.isListening
                    ? Icons.stop_circle_outlined
                    : Icons.mic_none,
              ),
              label: Text(
                speechService.isListening
                    ? 'Stop voice typing'
                    : 'Voice type',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Upload photo',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: selectPhoto,
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Select photo from gallery'),
          ),
          if (savedPhotoUrls.isNotEmpty || newPhotos.isNotEmpty)
            SizedBox(
              height: 112,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ...savedPhotoUrls.map(
                    (url) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Image.network(
                        url,
                        width: 112,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  ...newPhotos.map(
                    (photo) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Image.file(
                        File(photo.path),
                        width: 112,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: saving ? null : saveEntry,
            icon: const Icon(Icons.save_outlined),
            label: Text(
              saving ? 'Saving...' : 'Save entry',
            ),
          ),
        ],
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
              Text(
                title,
                style: Theme.of(context).textTheme.labelMedium,
              ),
              Text(
                value,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}