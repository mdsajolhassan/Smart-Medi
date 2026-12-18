import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../../../core/constants/baust_constants.dart';
import '../../data/models/patient_checkin_model.dart';

class PatientCheckInNotifier extends Notifier<List<PatientCheckIn>> {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  FirebaseFirestore? get _firestore {
    if (Firebase.apps.isEmpty) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  @override
  List<PatientCheckIn> build() {
    ref.onDispose(() {
      _subscription?.cancel();
      _subscription = null;
    });
    _loadFromFirestore();
    return const [];
  }

  void _loadFromFirestore() {
    final firestore = _firestore;
    if (firestore == null) return;
    _subscription?.cancel();
    _subscription = firestore
        .collection(FirestoreCollections.patientCheckins)
        .orderBy('arrivalTime', descending: true)
        .limit(100)
        .snapshots()
        .listen(
      (snapshot) {
        state = snapshot.docs
            .map((doc) => PatientCheckIn.fromFirestore(doc.id, doc.data()))
            .toList();
      },
      onError: (e) {
        debugPrint('[PatientCheckIn] Stream error: $e');
      },
    );
  }

  Future<void> addCheckIn({
    required String studentId,
    required String studentName,
    required String purpose,
    required String recordedBy,
    String? notes,
    String? status,
    String? department,
    DateTime? arrivalTime,
  }) async {
    final entryTime = arrivalTime ?? DateTime.now();
    final newId = 'chk_${entryTime.millisecondsSinceEpoch}';

    final checkIn = PatientCheckIn(
      id: newId,
      studentId: studentId.trim(),
      studentName: studentName.trim(),
      arrivalTime: entryTime,
      purpose: purpose.trim(),
      recordedBy: recordedBy.trim(),
      notes: notes?.trim(),
      status: status ?? 'Completed',
      department: department?.trim(),
    );

    final previousState = state;
    // Update state immediately for instant responsive UI
    state = [checkIn, ...state];

    final firestore = _firestore;
    if (firestore == null) return;

    // Persist to Firestore when Firebase is active; rollback & surface failure if write fails
    try {
      await firestore
          .collection(FirestoreCollections.patientCheckins)
          .doc(newId)
          .set(checkIn.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      state = previousState;
      rethrow;
    }
  }

  Future<void> logFromEmergencyAlert({
    required String studentId,
    required String studentName,
    required String symptom,
    required String recordedBy,
    String? hall,
    String? room,
  }) async {
    final locationInfo = (hall != null && room != null) ? 'Location: $hall, Room $room. ' : '';
    await addCheckIn(
      studentId: studentId,
      studentName: studentName,
      purpose: 'Emergency SOS: $symptom',
      recordedBy: recordedBy,
      status: 'Emergency Processed',
      notes: '${locationInfo}Emergency alert processed and documented at BAUST Medical Center.',
    );
  }
}

final patientCheckInProvider =
    NotifierProvider<PatientCheckInNotifier, List<PatientCheckIn>>(PatientCheckInNotifier.new);
