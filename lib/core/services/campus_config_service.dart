import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/baust_constants.dart';
import '../utils/date_format_utils.dart';

/// Live institutional Medical Center configuration stored at `campus_config/medical_center`.
class CampusMedicalConfig {
  final String medicalHotline;
  final String ambulancePhone;
  final String morningHours;
  final String eveningHours;
  final String emergencyCoverage;
  final String? updatedByName;
  final DateTime? updatedAt;

  const CampusMedicalConfig({
    this.medicalHotline = BaustEmergencyContacts.medicalHotline,
    this.ambulancePhone = BaustEmergencyContacts.ambulancePhone,
    this.morningHours = '08:00 AM - 02:00 PM',
    this.eveningHours = '05:00 PM - 08:00 PM',
    this.emergencyCoverage = '24/7 on Campus Call',
    this.updatedByName,
    this.updatedAt,
  });

  String get hotlineDisplay => medicalHotline.trim().isNotEmpty
      ? medicalHotline.trim()
      : BaustEmergencyContacts.hotlineDisplay;

  String get ambulanceDisplay => ambulancePhone.trim().isNotEmpty
      ? ambulancePhone.trim()
      : BaustEmergencyContacts.ambulanceDisplay;

  bool get hasConfiguredHotline => medicalHotline.trim().isNotEmpty;
  bool get hasConfiguredAmbulance => ambulancePhone.trim().isNotEmpty;

  factory CampusMedicalConfig.fromMap(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) {
      return const CampusMedicalConfig();
    }
    final rawMorning = data['morningHours']?.toString().trim();
    final rawEvening = data['eveningHours']?.toString().trim();
    final rawCoverage = data['emergencyCoverage']?.toString().trim();
    return CampusMedicalConfig(
      medicalHotline: data['medicalHotline']?.toString().trim() ?? BaustEmergencyContacts.medicalHotline,
      ambulancePhone: data['ambulancePhone']?.toString().trim() ?? BaustEmergencyContacts.ambulancePhone,
      morningHours: (rawMorning != null && rawMorning.isNotEmpty) ? rawMorning : '08:00 AM - 02:00 PM',
      eveningHours: (rawEvening != null && rawEvening.isNotEmpty) ? rawEvening : '05:00 PM - 08:00 PM',
      emergencyCoverage: (rawCoverage != null && rawCoverage.isNotEmpty) ? rawCoverage : '24/7 on Campus Call',
      updatedByName: data['updatedByName']?.toString(),
      updatedAt: DateFormatUtils.parseTimestamp(data['updatedAt']),
    );
  }
}

class CampusConfigService {
  static const String collection = 'campus_config';
  static const String medicalCenterDocId = 'medical_center';

  static Future<void> saveMedicalCenterConfig({
    required String medicalHotline,
    required String ambulancePhone,
    required String morningHours,
    required String eveningHours,
    required String emergencyCoverage,
    required String updatedByUid,
    required String updatedByName,
    FirebaseFirestore? firestore,
  }) async {
    final db = firestore ?? FirebaseFirestore.instance;
    await db.collection(collection).doc(medicalCenterDocId).set({
      'medicalHotline': medicalHotline.trim(),
      'ambulancePhone': ambulancePhone.trim(),
      'morningHours': morningHours.trim(),
      'eveningHours': eveningHours.trim(),
      'emergencyCoverage': emergencyCoverage.trim(),
      'updatedByUid': updatedByUid,
      'updatedByName': updatedByName,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

/// Real-time provider for BAUST Medical Center hotline, ambulance, and duty hours.
final campusConfigProvider = StreamProvider<CampusMedicalConfig>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream.value(const CampusMedicalConfig());
  }
  try {
    return FirebaseFirestore.instance
        .collection(CampusConfigService.collection)
        .doc(CampusConfigService.medicalCenterDocId)
        .snapshots()
        .map((snap) => CampusMedicalConfig.fromMap(snap.data()))
        .handleError((_) => const CampusMedicalConfig());
  } catch (_) {
    return Stream.value(const CampusMedicalConfig());
  }
});
