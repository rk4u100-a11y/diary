import 'package:flutter/material.dart';
import 'package:flutter_alarm_clock/flutter_alarm_clock.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/models/diary_entry.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/diary_repository.dart';
import '../../editor/presentation/editor_page.dart';
import 'entry_details_sheet.dart';
import 'upcoming_events_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime focusedDay = DateTime.now();
  DateTime selectedDay = DateTime.now();

  TimeOfDay? _dailyReminderTime; // യൂസർ സമയം സെലക്ട് ചെയ്യുന്നത് വരെ കാലിയായിരിക്കും

  @override
  void initState() {
    super.initState();
    _loadSavedReminderTime();
  }

  // മുൻപ് സേവ് ചെയ്ത സമയം ഉണ്ടെങ്കിൽ ലോഡ് ചെയ്യുന്നു
  Future<void> _loadSavedReminderTime() async {
    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getInt('reminder_hour');
    final minute = prefs.getInt('reminder_minute');
    if (hour != null && minute != null) {
      if (mounted) {
        setState(() {
          _dailyReminderTime = TimeOfDay(hour: hour, minute: minute);
        });
      }
    }
  }

  bool sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  void openEditor({
    DiaryEntry? entry,
    DateTime? date,
  }) {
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

  // ഇഷ്ടമുള്ള സമയം (AM/PM) തിരഞ്ഞെടുക്കാനും അലാറം സെറ്റ് ചെയ്യാനുമുള്ള ഫംഗ്ഷൻ
  Future<void> _setDailyReminder() async {
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: _dailyReminderTime ?? TimeOfDay.now(),
    );

    if (pickedTime != null) {
      setState(() => _dailyReminderTime = pickedTime);

      // സെലക്ട് ചെയ്ത സമയം ലോക്കലായി സേവ് ചെയ്യുന്നു
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('reminder_hour', pickedTime.hour);
      await prefs.setInt('reminder_minute', pickedTime.minute);

      // ഫോണിലെ ഒറിജിനൽ അലാറം ആപ്പിലേക്ക് അലാറം സെറ്റ് ചെയ്യുന്നു
      FlutterAlarmClock.createAlarm(
        hour: pickedTime.hour,
        minutes: pickedTime.minute,
        title: 'Daily Work Diary',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Alarm set for ${pickedTime.format(context)}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> deleteEntry(DiaryEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete diary entry?'),
          content: const Text(
            'This will permanently remove the entry and its photos.',
          ),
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
        );
      },
    );

    if (confirmed == true) {
      await DiaryRepository.instance.delete(entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: null,
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.grey),
            tooltip: 'Sign out',
            onPressed: AuthService.instance.signOut,
          ),
        ],
      ),
      body: StreamBuilder<List<DiaryEntry>>(
        stream: DiaryRepository.instance.watchEntries(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final entries = snapshot.data!;

          return SafeArea(
            child: Column(
              children: [
                // 1. മുകളിൽ സ്ക്രീനിന്റെ 60% വരുന്ന കലണ്ടർ
                Expanded(
                  flex: 6,
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TableCalendar<DiaryEntry>(
                        firstDay: DateTime.utc(2020),
                        lastDay: DateTime.utc(2100),
                        focusedDay: focusedDay,
                        calendarFormat: CalendarFormat.month,
                        headerStyle: const HeaderStyle(
                          formatButtonVisible: false,
                          titleCentered: true,
                          titleTextStyle: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        selectedDayPredicate: (day) =>
                            sameDay(day, selectedDay),
                        eventLoader: (day) {
                          return entries.where(
                            (entry) => sameDay(entry.date, day),
                          ).toList();
                        },
                        onDaySelected: (day, focused) {
                          final selectedEntries = entries.where(
                            (entry) => sameDay(entry.date, day),
                          ).toList();

                          setState(() {
                            selectedDay = day;
                            focusedDay = focused;
                          });

                          if (selectedEntries.isNotEmpty) {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) {
                                return EntryDetailsSheet(
                                  entries: selectedEntries,
                                  onEdit: openEditor,
                                  onDelete: deleteEntry,
                                );
                              },
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'No entry for ${DateFormat.yMMMd().format(day)}',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ),
                ),

                // 2. താഴെ ബട്ടണുകൾ
                Expanded(
                  flex: 4,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Today's Entry ബട്ടൺ
                            SizedBox(
                              width: 220,
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: () => openEditor(date: DateTime.now()),
                                icon: const Icon(Icons.today),
                                label: const Text(
                                  "Today's Entry",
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
                            const SizedBox(height: 12),

                            // Reminder ബട്ടൺ (യൂസർക്ക് ഏത് സമയവും തിരഞ്ഞെടുക്കാം)
                            SizedBox(
                              width: 220,
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: _setDailyReminder,
                                icon: const Icon(Icons.alarm),
                                label: Text(
                                  _dailyReminderTime != null
                                      ? _dailyReminderTime!.format(context)
                                      : 'Set Reminder',
                                  style: const TextStyle(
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
                            const SizedBox(height: 12),

                            // പുതിയ Upcoming Events ബട്ടൺ
                            SizedBox(
                              width: 220,
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const UpcomingEventsPage(),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.event_available),
                                label: const Text(
                                  'Upcoming Events',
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
                          ],
                        ),
                      ),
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