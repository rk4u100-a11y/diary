import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class PhotoService {
  PhotoService._();

  static final instance = PhotoService._();

  final ImagePicker picker = ImagePicker();

  Future<XFile?> selectPhoto() {
    return picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1920,
    );
  }

  Future<String> uploadPhoto({
    required XFile file,
    required String entryId,
  }) async {
    final userId = FirebaseAuth.instance.currentUser!.uid;

    final reference = FirebaseStorage.instance.ref(
      'users/$userId/entries/$entryId/'
      '${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    await reference.putFile(
      File(file.path),
      SettableMetadata(contentType: 'image/jpeg'),
    );

    return reference.getDownloadURL();
  }

  Future<void> deleteEntryPhotos(String entryId) async {
    final userId = FirebaseAuth.instance.currentUser!.uid;

    final folder = FirebaseStorage.instance.ref(
      'users/$userId/entries/$entryId',
    );

    final files = await folder.listAll();

    await Future.wait(
      files.items.map((file) => file.delete()),
    );
  }
}