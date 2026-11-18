import 'package:flutter/material.dart';
import 'package:flutter_alarm_clock/flutter_alarm_clock.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/models/diary_entry.dart';
import '../../../core/services/diary_repository.dart';
import '../../editor/presentation/editor_page.dart';
import 'entry_details_sheet.dart';

class UpcomingEventsPage extends StatefulWidget {
  const UpcomingEventsPage({super.key});

  @override
  State<UpcomingEventsPage> createState() => _UpcomingEventsPageState();
}

class _UpcomingEventsPageState extends State<UpcomingEventsPage> {
  DateTime focusedDay = DateTime.now();
  DateTime selectedDay = DateTime.now();

  bool sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  // ഫോണിലെ ഡിഫോൾട്ട് അലാറം ക്ലോക്ക് വഴി ഇവന്റിന് റിമൈൻഡർ സെറ്റ് ചെയ്യുന്നു
  Future<void> _setEventReminder(DateTime eventDate, String eventTitle) async {
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (pickedTime != null) {
      final dateLabel = DateFormat('dd MMM').format(eventDate);
      FlutterAlarmClock.createAlarm(
        hour: pickedTime.hour,
        minutes: pickedTime.minute,
        title: '$eventTitle ($dateLabel)',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Alarm set in Phone Clock for ${pickedTime.format(context)}',
            ),
          ),
        );
      }
    }
  }

  // തിരഞ്ഞെടുത്ത ഭാവി തീയതിയിൽ ഇവന്റ് ടൈപ്പ് ചെയ്യാനും ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യാനും EditorPage തുറക്കുന്നു
  void _openEventEditor({DiaryEntry? entry, DateTime? date}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditorPage(
          existing: entry,
          initialDate: date ?? selectedDay,
        ),
      ),
    );
  }

  Future<void> _deleteEntry(DiaryEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete event?'),
        content: const Text('This will permanently remove this upcoming event.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await DiaryRepository.instance.delete(entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Upcoming Events',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: StreamBuilder<List<DiaryEntry>>(
        stream: DiaryRepository.instance.watchEntries(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final entries = snapshot.data!;
          final selectedEvents =
              entries.where((e) => sameDay(e.date, selectedDay)).toList();

          return SafeArea(
            child: Column(
              children: [
                // 1. ഭാവി തീയതികൾ തിരഞ്ഞെടുക്കാവുന്ന കലണ്ടർ (ഇന്ന് മുതൽ 2035 വരെ)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TableCalendar<DiaryEntry>(
                    firstDay: today,
                    lastDay: DateTime.utc(2035, 12, 31),
                    focusedDay: focusedDay.isBefore(today) ? today : focusedDay,
                    calendarFormat: CalendarFormat.month,
                    headerStyle: const HeaderStyle(
                      formatButtonVisible: false,
                      titleCentered: true,
                      titleTextStyle: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    selectedDayPredicate: (day) => sameDay(day, selectedDay),
                    eventLoader: (day) {
                      return entries
                          .where((entry) => sameDay(entry.date, day))
                          .toList();
                    },
                    onDaySelected: (day, focused) {
                      setState(() {
                        selectedDay = day;
                        focusedDay = focused;
                      });
                    },
                  ),
                ),

                const Divider(height: 24),

                // 2. തിരഞ്ഞെടുത്ത തീയതിയിലെ ഇവന്റ് വിവരങ്ങളും ബട്ടണുകളും
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Selected Date: ${DateFormat.yMMMd().format(selectedDay)}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF315EFB),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // ഇവന്റ് ഉണ്ടെങ്കിൽ അത് കാണിക്കുന്നു
                        if (selectedEvents.isNotEmpty)
                          Expanded(
                            child: ListView.builder(
                              itemCount: selectedEvents.length,
                              itemBuilder: (context, index) {
                                final event = selectedEvents[index];
                                return Card(
                                  elevation: 2,
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: ListTile(
                                    title: Text(
                                      event.description.isNotEmpty
                                          ? event.description
                                          : 'Scheduled Event',
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: const Text(
                                      'Tap to view photo & full details',
                                    ),
                                    onTap: () {
                                      showModalBottomSheet(
                                        context: context,
                                        isScrollControlled: true,
                                        builder: (_) => EntryDetailsSheet(
                                          entries: selectedEvents,
                                          onEdit: _openEventEditor,
                                          onDelete: _deleteEntry,
                                        ),
                                      );
                                    },
                                    trailing: IconButton(
                                      icon: const Icon(
                                        Icons.alarm_add,
                                        color: Color(0xFF315EFB),
                                      ),
                                      tooltip: 'Set Reminder in Phone Clock',
                                      onPressed: () => _setEventReminder(
                                        selectedDay,
                                        event.description.isNotEmpty
                                            ? event.description
                                            : 'Upcoming Event',
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        else
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              'No event added for this date yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),

                        // ഇവന്റ് ടൈപ്പ് ചെയ്യാനും ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യാനുമുള്ള ബട്ടൺ
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: () =>
                                _openEventEditor(date: selectedDay),
                            icon: const Icon(Icons.add_photo_alternate),
                            label: const Text(
                              'Add Event & Photo',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF315EFB),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // ഫോണിലെ നേറ്റീവ് ക്ലോക്കിൽ റിമൈൻഡർ സെറ്റ് ചെയ്യാനുള്ള ബട്ടൺ
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () => _setEventReminder(
                              selectedDay,
                              selectedEvents.isNotEmpty &&
                                      selectedEvents
                                          .first.description.isNotEmpty
                                  ? selectedEvents.first.description
                                  : 'Upcoming Event',
                            ),
                            icon: const Icon(Icons.alarm),
                            label: const Text(
                              'Set Reminder (Phone Clock)',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                width: 2,
                                color: Color(0xFF315EFB),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}