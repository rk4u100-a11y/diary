import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/models/diary_entry.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/diary_repository.dart';
import '../../editor/presentation/editor_page.dart';
import 'entry_details_sheet.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime focusedDay = DateTime.now();
  DateTime selectedDay = DateTime.now();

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
        title: const Text('My Diary'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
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

          return Padding(
            padding: const EdgeInsets.all(12),
            child: TableCalendar<DiaryEntry>(
              firstDay: DateTime.utc(2020),
              lastDay: DateTime.utc(2100),
              focusedDay: focusedDay,
              selectedDayPredicate: (day) => sameDay(day, selectedDay),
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
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: OutlinedButton.icon(
              onPressed: () => openEditor(date: DateTime.now()),
              icon: const Icon(Icons.today),
              label: const Text("Today's Entry"),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(
                  width: 2.5,
                  color: Color(0xFF315EFB),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}