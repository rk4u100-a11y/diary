import 'dart:io';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:image_picker/image_picker.dart';

class PhotoService {
  PhotoService._();

  static final instance = PhotoService._();

  final ImagePicker picker = ImagePicker();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [
      'email',
      drive.DriveApi.driveFileScope,
    ],
  );

  // ഗാലറിയിൽ നിന്ന് ഫോട്ടോ എടുക്കാൻ
  Future<XFile?> selectPhoto() {
    return picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );
  }

  // ബാക്ക് ക്യാമറ ഡിഫോൾട്ടായി ഓൺ ആക്കി ഫോട്ടോ എടുക്കാൻ
  Future<XFile?> takePhoto() {
    return picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear, // ⬅️ ബാക്ക് ക്യാമറ തുറക്കുന്നു
      imageQuality: 80,
      maxWidth: 1600,
    );
  }

  Future<String> uploadPhoto({
    required XFile file,
    required String entryId,
  }) async {
    var httpClient = await _googleSignIn.authenticatedClient();
    if (httpClient == null) {
      await _googleSignIn.signIn();
      httpClient = await _googleSignIn.authenticatedClient();
    }

    if (httpClient == null) {
      throw Exception('Google Drive authentication failed');
    }

    final driveApi = drive.DriveApi(httpClient);

    final fileName = 'diary_${entryId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final driveFile = drive.File()
      ..name = fileName
      ..description = 'Diary entry photo';

    final localFile = File(file.path);
    final media = drive.Media(localFile.openRead(), localFile.lengthSync());

    final uploadedFile = await driveApi.files.create(
      driveFile,
      uploadMedia: media,
      $fields: 'id, webViewLink, webContentLink',
    );

    // ആപ്പിൽ ഫോട്ടോ കാണാൻ ലിങ്ക് പെർമിഷൻ നൽകുന്നു
    if (uploadedFile.id != null) {
      await driveApi.permissions.create(
        drive.Permission(role: 'reader', type: 'anyone'),
        uploadedFile.id!,
      );
    }

    return 'https://lh3.googleusercontent.com/u/0/d/${uploadedFile.id}';
  }

  // എൻട്രിയുമായി ബന്ധപ്പെട്ട ഫയലുകൾ ഡ്രൈവിൽ നിന്ന് നീക്കം ചെയ്യാൻ
  Future<void> deleteEntryPhotos(String entryId) async {
    try {
      var httpClient = await _googleSignIn.authenticatedClient();
      if (httpClient == null) return;

      final driveApi = drive.DriveApi(httpClient);
      
      final fileList = await driveApi.files.list(
        q: "name contains 'diary_$entryId'",
        $fields: 'files(id, name)',
      );

      if (fileList.files != null) {
        for (var file in fileList.files!) {
          if (file.id != null) {
            await driveApi.files.delete(file.id!);
          }
        }
      }
    } catch (_) {}
  }
}