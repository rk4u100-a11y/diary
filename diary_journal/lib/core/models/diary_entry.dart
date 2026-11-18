import 'package:cloud_firestore/cloud_firestore.dart';

class DiaryEntry {
  const DiaryEntry({
    required this.id,
    required this.date,
    required this.entryTime,
    required this.description,
    required this.createdAt,
    this.locationLabel,
    this.latitude,
    this.longitude,
    this.reminderAt,
    this.photoUrls = const [],
  });

  final String id;
  final DateTime date;
  final DateTime entryTime;
  final String description;
  final DateTime createdAt;
  final String? locationLabel;
  final double? latitude;
  final double? longitude;
  final DateTime? reminderAt;
  final List<String> photoUrls;

  factory DiaryEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;

    return DiaryEntry(
      id: document.id,
      date: (data['date'] as Timestamp).toDate(),
      entryTime: (data['entryTime'] as Timestamp?)?.toDate() ??
          (data['date'] as Timestamp).toDate(),
      description: data['description'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ??
          DateTime.now(),
      locationLabel: data['locationLabel'] as String?,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      reminderAt: (data['reminderAt'] as Timestamp?)?.toDate(),
      photoUrls: List<String>.from(data['photoUrls'] as List? ?? []),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'date': Timestamp.fromDate(
        DateTime(date.year, date.month, date.day),
      ),
      'entryTime': Timestamp.fromDate(entryTime),
      'description': description,
      'createdAt': Timestamp.fromDate(createdAt),
      'locationLabel': locationLabel,
      'latitude': latitude,
      'longitude': longitude,
      'reminderAt':
          reminderAt == null ? null : Timestamp.fromDate(reminderAt!),
      'photoUrls': photoUrls,
    };
  }

  /// ഗൂഗിൾ ഡ്രൈവിൽ നിന്ന് വരുന്ന JSON/Map ഡാറ്റയെ DiaryEntry ഒബ്‌ജക്റ്റാക്കി മാറ്റുന്നു
  factory DiaryEntry.fromMap(Map<String, dynamic> map) {
    return DiaryEntry(
      id: map['id'] as String? ?? '',
      date: map['date'] != null
          ? DateTime.tryParse(map['date'] as String) ?? DateTime.now()
          : DateTime.now(),
      entryTime: map['entryTime'] != null
          ? DateTime.tryParse(map['entryTime'] as String) ?? DateTime.now()
          : DateTime.now(),
      description: map['description'] as String? ?? '',
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      locationLabel: map['locationLabel'] as String?,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      reminderAt: map['reminderAt'] != null
          ? DateTime.tryParse(map['reminderAt'] as String)
          : null,
      photoUrls: (map['photoUrls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }

  /// ഡ്രൈവിലേക്ക് സേവ് ചെയ്യുമ്പോൾ JSON ആക്കി മാറ്റാൻ
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'entryTime': entryTime.toIso8601String(),
      'description': description,
      'createdAt': createdAt.toIso8601String(),
      'locationLabel': locationLabel,
      'latitude': latitude,
      'longitude': longitude,
      'reminderAt': reminderAt?.toIso8601String(),
      'photoUrls': photoUrls,
    };
  }
}