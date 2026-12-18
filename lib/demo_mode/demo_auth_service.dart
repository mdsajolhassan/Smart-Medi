import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/auth_rbac/presentation/controllers/auth_controller.dart';
import 'demo_config.dart';

/// Service responsible for One-Click Demo provisioning and authentication
class DemoAuthService {
  final FirebaseAuth? _injectedAuth;
  final FirebaseFirestore? _injectedFirestore;

  DemoAuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _injectedAuth = auth,
        _injectedFirestore = firestore;

  FirebaseAuth? get auth {
    if (_injectedAuth != null) return _injectedAuth;
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? get firestore {
    if (_injectedFirestore != null) return _injectedFirestore;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  /// Logs in as the selected demo role.
  /// Handles auto-provisioning in Firebase Auth and seeding necessary Firestore docs.
  Future<UserProfile> loginAsDemoRole(DemoRole role, WidgetRef ref) async {
    final profileData = DemoProfileData.forRole(role);
    UserCredential? credential;
    String uid = 'demo_${profileData.roleKey}_uid';

    try {
      final safeAuth = auth;
      // 1. Attempt login with known demo credentials if Firebase Auth is available
      if (safeAuth != null) {
        try {
          credential = await safeAuth.signInWithEmailAndPassword(
            email: profileData.email,
            password: DemoConfig.demoPassword,
          );
        } on FirebaseAuthException catch (e) {
          if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
            // 2. Auto-provision demo account if it doesn't exist
            try {
              credential = await safeAuth.createUserWithEmailAndPassword(
                email: profileData.email,
                password: DemoConfig.demoPassword,
              );
            } catch (createErr) {
              debugPrint('[DemoAuthService] Create account notice: $createErr');
            }
          } else {
            debugPrint('[DemoAuthService] SignIn notice: ${e.code} - ${e.message}');
          }
        } catch (e) {
          debugPrint('[DemoAuthService] Auth attempt notice: $e');
        }
      }

      if (credential?.user != null) {
        uid = credential!.user!.uid;
      }

      // 3. Seed / Update Firestore document with clean BAUST schema
      final safeFirestore = firestore;
      if (safeFirestore != null) {
        try {
          await _seedFirestoreDemoProfile(safeFirestore, uid, profileData);
        } catch (dbErr) {
          debugPrint('[DemoAuthService] Firestore profile seed notice: $dbErr');
        }
      }
    } catch (e) {
      debugPrint('[DemoAuthService] Demo login notice: $e');
    }

    // 4. Construct type-safe UserProfile
    final userProfile = UserProfile(
      uid: uid,
      email: profileData.email,
      displayName: profileData.displayName,
      role: profileData.roleKey,
      designation: profileData.designation,
      accessLevel: profileData.accessLevel,
      department: profileData.department,
      studentRoll: profileData.studentRoll,
      residencyStatus: 'residential',
      residentialHall: profileData.residentialHall,
      roomNumber: profileData.roomNumber,
      onboardingStatus: 'COMPLETED',
      profileCompleted: true,
      level: 'Level 4',
      term: 'Term 1',
      phone: profileData.phone,
      emailType: 'university',
      verificationStatus: 'verified',
      isWillingToDonateBlood: role == DemoRole.student,
      bloodGroup: profileData.bloodGroup,
      bloodGroupSource: 'Self-reported, unverified',
      bloodGroupVerified: false,
    );

    // 5. Update application Auth state
    ref.read(authControllerProvider.notifier).setDemoAuthenticatedProfile(userProfile);

    return userProfile;
  }

  /// Seeds all matching collections so the demo user has immediate, full functionality
  Future<void> _seedFirestoreDemoProfile(
    FirebaseFirestore db,
    String uid,
    DemoProfileData data,
  ) async {
    // A. Users collection
    await db.collection('users').doc(uid).set({
      'uid': uid,
      'email': data.email,
      'displayName': data.displayName,
      'role': data.roleKey,
      'designation': data.designation,
      'accessLevel': data.accessLevel,
      'department': data.department,
      'studentRoll': data.studentRoll,
      'residencyStatus': 'residential',
      'residentialHall': data.residentialHall,
      'roomNumber': data.roomNumber,
      'onboardingStatus': 'COMPLETED',
      'profileCompleted': true,
      'level': 'Level 4',
      'term': 'Term 1',
      'phone': data.phone,
      'emailType': 'university',
      'verificationStatus': 'verified',
      'approved': true,
      'isWillingToDonateBlood': data.role == DemoRole.student,
      'bloodGroup': data.bloodGroup,
      'bloodGroupSource': 'Self-reported, unverified',
      'bloodGroupVerified': false,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // B. Student & Medical History collections (for student role)
    if (data.role == DemoRole.student) {
      await db.collection('students').doc(uid).set({
        'uid': uid,
        'displayName': data.displayName,
        'studentRoll': data.studentRoll,
        'studentId': data.studentRoll,
        'department': data.department,
        'level': 'Level 4',
        'term': 'Term 1',
        'residentialHall': data.residentialHall,
        'roomNumber': data.roomNumber,
        'phone': data.phone,
        'bloodGroup': data.bloodGroup,
        'bloodGroupSource': 'Self-reported, unverified',
        'bloodGroupVerified': false,
        'criticalFlags': ['Penicillin'],
        'onboardingStatus': 'COMPLETED',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await db.collection('medical_histories').doc(uid).set({
        'studentId': uid,
        'bloodGroup': data.bloodGroup,
        'bloodGroupSource': 'Self-reported, unverified',
        'bloodGroupVerified': false,
        'knownAllergies': ['Penicillin'],
        'historicalProblems': ['Asthma / Bronchial Hypersensitivity'],
        'activeIssues': ['Salbutamol Inhaler 100mcg PRN'],
        'clinicalSummary': 'Demo student clinical record. Regular inhaler used for cold-induced asthma.',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }
}
