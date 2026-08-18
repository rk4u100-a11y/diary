import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/diary_entry.dart';
import 'photo_service.dart';

class DiaryRepository {
  DiaryRepository._();

  static final instance = DiaryRepository._();

  CollectionReference<Map<String, dynamic>> entries(
    String userId,
  ) {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('entries');
  }

  Stream<List<DiaryEntry>> watchEntries() {
    final userId = FirebaseAuth.instance.currentUser!.uid;

    return entries(userId)
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(DiaryEntry.fromFirestore)
              .toList(),
        );
  }

  Future<void> save(DiaryEntry entry) {
    final userId = FirebaseAuth.instance.currentUser!.uid;

    return entries(userId)
        .doc(entry.id)
        .set(entry.toFirestore());
  }

  Future<void> delete(DiaryEntry entry) async {
    final userId = FirebaseAuth.instance.currentUser!.uid;

    await PhotoService.instance.deleteEntryPhotos(entry.id);

    await entries(userId).doc(entry.id).delete();
  }
}