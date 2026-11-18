import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/diary_entry.dart';

class GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _client.send(request..headers.addAll(_headers));
  }
}

class DiaryRepository {
  DiaryRepository._();

  static final instance = DiaryRepository._();

  static const String _localKey = 'cached_diary_entries_v2';
  final _entriesController = StreamController<List<DiaryEntry>>.broadcast();
  List<DiaryEntry> _cachedEntries = [];

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveFileScope],
  );

  /// സുരക്ഷിതമായ ലോഗിൻ & ഡ്രൈവ് ആക്സസ്
  Future<drive.DriveApi?> _getDriveApi() async {
    try {
      GoogleSignInAccount? account = _googleSignIn.currentUser;
      account ??= await _googleSignIn.signInSilently();
      if (account == null) return null;

      final authHeaders = await account.authHeaders;
      return drive.DriveApi(GoogleAuthClient(authHeaders));
    } catch (_) {
      return null;
    }
  }

  Future<String?> _getOrCreateFolder(drive.DriveApi driveApi) async {
    try {
      final folderList = await driveApi.files.list(
        q: "mimeType = 'application/vnd.google-apps.folder' and name = 'MyDiary' and trashed = false",
        spaces: 'drive',
      );

      if (folderList.files != null && folderList.files!.isNotEmpty) {
        return folderList.files!.first.id;
      }

      final folder = drive.File()
        ..name = 'MyDiary'
        ..mimeType = 'application/vnd.google-apps.folder';

      final createdFolder = await driveApi.files.create(folder);
      return createdFolder.id;
    } catch (_) {
      return null;
    }
  }

  /// Entry-യെ JSON-ലേക്ക് മാറ്റാനുള്ള സുരക്ഷിതമായ കൺവെർട്ടർ
  Map<String, dynamic> _entryToJsonMap(DiaryEntry entry) {
    return {
      'id': entry.id,
      'date': entry.date.toIso8601String(),
      'entryTime': entry.entryTime.toIso8601String(),
      'description': entry.description,
      'createdAt': entry.createdAt.toIso8601String(),
      'locationLabel': entry.locationLabel,
      'latitude': entry.latitude,
      'longitude': entry.longitude,
      'reminderAt': entry.reminderAt?.toIso8601String(),
      'photoUrls': entry.photoUrls,
    };
  }

  /// JSON-ൽ നിന്ന് Entry ആക്കാനുള്ള കൺവെർട്ടർ
  DiaryEntry _entryFromJsonMap(Map<String, dynamic> map) {
    return DiaryEntry(
      id: map['id'] ?? '',
      date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
      entryTime: DateTime.tryParse(map['entryTime']?.toString() ?? '') ?? DateTime.now(),
      description: map['description'] ?? '',
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ?? DateTime.now(),
      locationLabel: map['locationLabel'],
      latitude: map['latitude'] != null ? (map['latitude'] as num).toDouble() : null,
      longitude: map['longitude'] != null ? (map['longitude'] as num).toDouble() : null,
      reminderAt: map['reminderAt'] != null ? DateTime.tryParse(map['reminderAt'].toString()) : null,
      photoUrls: List<String>.from(map['photoUrls'] ?? []),
    );
  }

  /// ലോക്കൽ ഡാറ്റ ആദ്യം കാണിക്കുകയും പിന്നീട് ഡ്രൈവിൽ നിന്ന് അപ്ഡേറ്റ് എടുക്കുകയും ചെയ്യുന്നു
  Stream<List<DiaryEntry>> watchEntries() {
    _loadFromLocalStorage().then((_) {
      _fetchFromDrive();
    });
    return _entriesController.stream;
  }

  Future<void> _loadFromLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final localJson = prefs.getString(_localKey);
      if (localJson != null && localJson.isNotEmpty) {
        final List<dynamic> jsonList = jsonDecode(localJson);
        _cachedEntries = jsonList.map((e) => _entryFromJsonMap(e as Map<String, dynamic>)).toList();
        _cachedEntries.sort((a, b) => b.date.compareTo(a.date));
        _entriesController.add(_cachedEntries);
      } else {
        _entriesController.add([]);
      }
    } catch (_) {
      _entriesController.add([]);
    }
  }

  Future<void> _saveToLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = _cachedEntries.map((e) => _entryToJsonMap(e)).toList();
      await prefs.setString(_localKey, jsonEncode(jsonList));
    } catch (_) {}
  }

  Future<void> _fetchFromDrive() async {
    try {
      final driveApi = await _getDriveApi();
      if (driveApi == null) return;

      final fileList = await driveApi.files.list(
        q: "name = 'diary_entries.json' and trashed = false",
        spaces: 'drive',
      );

      if (fileList.files == null || fileList.files!.isEmpty) return;

      final fileId = fileList.files!.first.id!;
      final drive.Media media = await driveApi.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      final List<int> dataStore = [];
      await for (final data in media.stream) {
        dataStore.addAll(data);
      }

      final jsonString = utf8.decode(dataStore);
      final List<dynamic> jsonList = jsonDecode(jsonString);

      _cachedEntries = jsonList.map((e) => _entryFromJsonMap(e as Map<String, dynamic>)).toList();
      _cachedEntries.sort((a, b) => b.date.compareTo(a.date));

      await _saveToLocalStorage();
      _entriesController.add(_cachedEntries);
    } catch (_) {}
  }

  /// ഇൻസ്റ്റന്റ് സേവ്: ലോക്കൽ ഫോണിൽ ഉടൻ സേവ് ചെയ്യുന്നു
  Future<void> save(DiaryEntry entry) async {
    _cachedEntries.removeWhere((e) => e.id == entry.id);
    _cachedEntries.insert(0, entry);
    _cachedEntries.sort((a, b) => b.date.compareTo(a.date));

    // തത്സമയം ഫോൺ മെമ്മറിയിൽ സേവ് ചെയ്യുന്നു
    await _saveToLocalStorage();
    _entriesController.add(_cachedEntries);

    unawaited(_syncToDrive(entry));
  }

  Future<void> _syncToDrive(DiaryEntry entry) async {
    try {
      final driveApi = await _getDriveApi();
      if (driveApi == null) return;

      final folderId = await _getOrCreateFolder(driveApi);
      final uploadedPhotoUrls = <String>[];

      for (final path in entry.photoUrls) {
        if (path.startsWith('http')) {
          uploadedPhotoUrls.add(path);
        } else {
          final file = File(path);
          if (await file.exists()) {
            final driveFile = drive.File()
              ..name = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg'
              ..parents = folderId != null ? [folderId] : null;

            final media = drive.Media(file.openRead(), await file.length());
            final uploaded = await driveApi.files.create(
              driveFile,
              uploadMedia: media,
              $fields: 'id, webContentLink, webViewLink',
            );

            // ഫോട്ടോകൾക്ക് പെർമിഷൻ നൽകുന്നു
            if (uploaded.id != null) {
              try {
                await driveApi.permissions.create(
                  drive.Permission(role: 'reader', type: 'anyone'),
                  uploaded.id!,
                );
              } catch (_) {}
            }

            // ഡയറക്റ്റ് ഇമേജ് പ്രിവ്യൂവിനും ഡൗൺലോഡിനും സഹായിക്കുന്ന ലിങ്ക്
            final directImageUrl = uploaded.id != null
                ? 'https://drive.google.com/uc?export=view&id=${uploaded.id}'
                : (uploaded.webContentLink ?? uploaded.webViewLink ?? path);

            uploadedPhotoUrls.add(directImageUrl);
          }
        }
      }

      final updatedEntry = DiaryEntry(
        id: entry.id,
        date: entry.date,
        entryTime: entry.entryTime,
        description: entry.description,
        createdAt: entry.createdAt,
        locationLabel: entry.locationLabel,
        latitude: entry.latitude,
        longitude: entry.longitude,
        reminderAt: entry.reminderAt,
        photoUrls: uploadedPhotoUrls,
      );

      _cachedEntries.removeWhere((e) => e.id == entry.id);
      _cachedEntries.insert(0, updatedEntry);
      _cachedEntries.sort((a, b) => b.date.compareTo(a.date));

      await _saveToLocalStorage();
      _entriesController.add(_cachedEntries);

      final jsonList = _cachedEntries.map((e) => _entryToJsonMap(e)).toList();
      final jsonString = jsonEncode(jsonList);
      final tempFile = File('${Directory.systemTemp.path}/diary_entries.json');
      await tempFile.writeAsString(jsonString);

      final fileList = await driveApi.files.list(
        q: "name = 'diary_entries.json' and trashed = false",
        spaces: 'drive',
      );

      final media = drive.Media(tempFile.openRead(), tempFile.lengthSync());

      if (fileList.files != null && fileList.files!.isNotEmpty) {
        await driveApi.files.update(drive.File(), fileList.files!.first.id!, uploadMedia: media);
      } else {
        final driveFile = drive.File()
          ..name = 'diary_entries.json'
          ..parents = folderId != null ? [folderId] : null;
        await driveApi.files.create(driveFile, uploadMedia: media);
      }
    } catch (_) {}
  }

  Future<void> delete(DiaryEntry entry) async {
    _cachedEntries.removeWhere((e) => e.id == entry.id);
    await _saveToLocalStorage();
    _entriesController.add(_cachedEntries);

    try {
      final driveApi = await _getDriveApi();
      if (driveApi == null) return;

      final jsonList = _cachedEntries.map((e) => _entryToJsonMap(e)).toList();
      final jsonString = jsonEncode(jsonList);
      final tempFile = File('${Directory.systemTemp.path}/diary_entries.json');
      await tempFile.writeAsString(jsonString);

      final fileList = await driveApi.files.list(
        q: "name = 'diary_entries.json' and trashed = false",
        spaces: 'drive',
      );

      if (fileList.files != null && fileList.files!.isNotEmpty) {
        final media = drive.Media(tempFile.openRead(), tempFile.lengthSync());
        await driveApi.files.update(drive.File(), fileList.files!.first.id!, uploadMedia: media);
      }
    } catch (_) {}
  }
}