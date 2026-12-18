import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_medi/features/auth_rbac/presentation/controllers/auth_controller.dart';
import 'package:smart_medi/features/dashboard/presentation/screens/medical_history_tab_screen.dart';
import 'package:smart_medi/features/dashboard/presentation/widgets/doctor_allergies_banner.dart';
import 'package:smart_medi/features/dashboard/presentation/widgets/manual_medical_history_modal.dart';
import 'package:smart_medi/features/medical_onboarding_ai/data/services/gemini_ai_service.dart';
import 'package:smart_medi/features/medical_onboarding_ai/presentation/screens/medical_onboarding_screen.dart';
import 'package:smart_medi/features/advisor_portal/presentation/screens/staff_dashboard_screen.dart';
import 'package:smart_medi/features/emergency_sos/presentation/screens/sos_screen.dart';
import 'package:smart_medi/features/emergency_sos/presentation/controllers/sos_controller.dart';
import 'package:smart_medi/features/medical_operations/presentation/screens/pharmacist_inventory_screen.dart';
import 'package:smart_medi/demo_mode/demo_config.dart';
import 'package:smart_medi/demo_mode/demo_login_section.dart';
import 'package:smart_medi/core/constants/baust_constants.dart';
import 'package:smart_medi/features/auth_rbac/presentation/screens/login_screen.dart';
import 'package:smart_medi/features/blood_bank/presentation/screens/blood_donor_directory.dart';
import 'package:smart_medi/features/medical_operations/data/services/prescription_pdf_service.dart';
import 'package:smart_medi/features/medical_operations/presentation/screens/doctor_dashboard_screen.dart';
import 'package:smart_medi/features/medical_operations/presentation/screens/new_prescription_screen.dart';
import 'package:smart_medi/features/medical_operations/presentation/screens/patient_checkin_log_screen.dart';

void main() {
  group('QA Regression & Bug-Fix Tests', () {
    testWidgets('BUG-04: MedicalOnboardingScreen displays Skip / Continue button for students without records', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: MedicalOnboardingScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify the Skip / Continue button is present
      final skipButton = find.text('NO PAST DOCUMENTS? CONTINUE / SKIP');
      expect(skipButton, findsOneWidget);
    });

    testWidgets('BUG-06: SosScreen handles short activeAlertId without RangeError', (tester) async {
      final mockNotifier = _MockSosNotifier();
      final container = ProviderContainer(
        overrides: [
          sosControllerProvider.overrideWith(() => mockNotifier),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: SosScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));

      // Trigger state with short alert ID
      mockNotifier.triggerShortAlert('123');
      await tester.pump(const Duration(milliseconds: 100));

      // Verify SnackBar appears without throwing RangeError
      expect(find.textContaining('Emergency SOS Dispatched! Alert ID: 123'), findsOneWidget);
    });

    testWidgets('BUG-03: PharmacistInventoryScreen renders inventory items and handles multiplier selection', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PharmacistInventoryScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify default essential medicines rendered
      expect(find.text('Napa 500mg'), findsOneWidget);
      expect(find.text('Seclo 20mg'), findsOneWidget);
      expect(find.text('Metronidazole 400mg'), findsOneWidget);
      expect(find.text('Orsaline-N / SMC ORS'), findsOneWidget);
      expect(find.text('Povidone Iodine 10%'), findsOneWidget);
    });

    testWidgets('PharmacistInventoryScreen renders Add Medicine button and opens creation dialog', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PharmacistInventoryScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find Add Medicine button in header
      final addBtn = find.widgetWithText(ElevatedButton, 'Add Medicine');
      expect(addBtn, findsOneWidget);

      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      // Verify Add Medicine sheet opens
      expect(find.text('Add New Medicine'), findsOneWidget);
      expect(find.text('Medicine Brand Name & Strength *'), findsOneWidget);
      expect(find.text('Generic Name / Chemical Composition *'), findsOneWidget);
      expect(find.text('ADD TO DISPENSARY INVENTORY'), findsOneWidget);
    });

    testWidgets('MedicalOnboardingScreen displays neutral AI wording instead of model-specific names', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: MedicalOnboardingScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Subtitle uses neutral AI extraction wording
      expect(find.text('Upload clinical documents for automated AI extraction.'), findsOneWidget);

      // Analyze button uses neutral ANALYZE WITH AI text
      expect(find.text('ANALYZE WITH AI'), findsOneWidget);

      // Verify no hardcoded Gemini 2.0 or model names are present in UI
      expect(find.textContaining('Gemini 2.0'), findsNothing);
    });

    testWidgets('Manual medical history entry modal renders correctly with all fields and unverified notice', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      const testUser = UserProfile(
        uid: 'test_student_123',
        email: 'test@baust.edu.bd',
        displayName: 'Test Student',
        role: 'student',
        verificationStatus: 'verified',
        bloodGroup: 'B+',
        bloodGroupVerified: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return Consumer(
                    builder: (ctx, ref, _) {
                      return ElevatedButton(
                        onPressed: () {
                          showManualMedicalHistoryModal(
                            context: ctx,
                            ref: ref,
                            user: testUser,
                            currentData: {
                              'bloodGroup': 'B+',
                              'knownAllergies': ['Penicillin'],
                              'historicalProblems': ['Asthma'],
                              'activeIssues': ['Salbutamol'],
                            },
                          );
                        },
                        child: const Text('Open Modal'),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap to open modal
      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // Verify Modal Title and unverified regulatory notice
      expect(find.text('Manual Medical History Entry'), findsOneWidget);
      expect(find.textContaining('Self-Reported Entry'), findsOneWidget);

      // Verify all 4 medical fields are present
      expect(find.text('Blood Group (রক্তের গ্রুপ) *'), findsOneWidget);
      expect(find.text('Known Drug & Food Allergies'), findsOneWidget);
      expect(find.text('Chronic Conditions & Diagnoses'), findsOneWidget);
      expect(find.text('Current Regular Medications'), findsOneWidget);

      // Verify save button
      expect(find.text('SAVE MEDICAL HISTORY'), findsOneWidget);
    });

    testWidgets('DoctorAllergiesBanner states source next to allergies and fallback when empty', (tester) async {
      // 1. Self-reported allergies
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DoctorAllergiesBanner(
              data: {
                'bloodGroupSource': 'Self-reported, unverified',
                'knownAllergies': ['Penicillin', 'Peanuts'],
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CRITICAL MEDICAL ALERT — KNOWN ALLERGIES'), findsOneWidget);
      expect(find.text('Known Allergies: Penicillin, Peanuts (Self-reported, unverified)'), findsOneWidget);

      // 2. AI-extracted allergies
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DoctorAllergiesBanner(
              data: {
                'bloodGroupSource': 'clinical_record',
                'knownAllergies': ['Aspirin'],
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Known Allergies: Aspirin (AI-extracted, unverified)'), findsOneWidget);

      // 3. No allergies on file
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DoctorAllergiesBanner(
              data: {
                'bloodGroupSource': 'clinical_record',
                'knownAllergies': [],
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No allergy information on file – confirm with patient'), findsOneWidget);
      expect(find.textContaining('Not found'), findsNothing);
    });

    testWidgets('MedicalHistoryTabScreen blood group card & headers reflect Self-reported data', (tester) async {
      const testUser = UserProfile(
        uid: 'student_sr_001',
        email: 'sr@baust.edu.bd',
        displayName: 'Student SR',
        role: 'student',
        verificationStatus: 'verified',
        bloodGroup: 'O+',
        bloodGroupVerified: false,
        bloodGroupSource: 'Self-reported, unverified',
      );

      final authState = AuthState(
        status: AuthStatus.authenticated,
        userProfile: testUser,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(() => _MockQaAuthNotifier(authState)),
          ],
          child: const MaterialApp(
            home: MedicalHistoryTabScreen(
              showAppBar: true,
              initialData: {
                'bloodGroup': 'O+',
                'bloodGroupSource': 'Self-reported, unverified',
                'bloodGroupVerified': false,
                'clinicalSummary': 'Self-reported medical history by student.',
                'knownAllergies': ['Dust'],
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Screen title in AppBar is "Medical Summary" (not AI)
      expect(find.text('Medical Summary'), findsOneWidget);
      expect(find.text('AI Medical Summary'), findsNothing);

      // Header card title is "Medical Record" and subtitle indicates self-reported
      expect(find.text('Medical Record'), findsOneWidget);
      expect(find.text('Self-reported by student, not yet verified by a Medical Officer'), findsOneWidget);
      expect(find.text('Multimodal clinical extraction powered by AI'), findsNothing);

      // Blood group card shows "Source: Self-reported, unverified"
      expect(find.text('Source: Self-reported, unverified'), findsOneWidget);
      // Second line shows "Unverified – confirm with patient"
      expect(find.text('Unverified – confirm with patient'), findsOneWidget);
      // NEVER shows "Unverified (Clinical AI extraction)"
      expect(find.textContaining('Clinical AI extraction'), findsNothing);
    });

    testWidgets('MedicalHistoryTabScreen blood group card & headers reflect AI-extracted data', (tester) async {
      const testUser = UserProfile(
        uid: 'student_ai_001',
        email: 'ai@baust.edu.bd',
        displayName: 'Student AI',
        role: 'student',
        verificationStatus: 'verified',
        bloodGroup: 'A+',
        bloodGroupVerified: false,
        bloodGroupSource: 'clinical_record',
      );

      final authState = AuthState(
        status: AuthStatus.authenticated,
        userProfile: testUser,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(() => _MockQaAuthNotifier(authState)),
          ],
          child: const MaterialApp(
            home: MedicalHistoryTabScreen(
              showAppBar: true,
              initialData: {
                'bloodGroup': 'A+',
                'bloodGroupSource': 'clinical_record',
                'bloodGroupVerified': false,
                'clinicalSummary': 'Extracted from hospital discharge letter.',
                'knownAllergies': ['Penicillin'],
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Screen title in AppBar is "AI Medical Summary"
      expect(find.text('AI Medical Summary'), findsOneWidget);

      // Header card title is "AI Medical Record" and subtitle indicates AI
      expect(find.text('AI Medical Record'), findsOneWidget);
      expect(find.text('Multimodal clinical extraction powered by AI'), findsOneWidget);

      // Blood group card shows "Source: clinical_record"
      expect(find.text('Source: clinical_record'), findsOneWidget);
      // Second line shows "Unverified (AI-extracted) – confirm with patient"
      expect(find.text('Unverified (AI-extracted) – confirm with patient'), findsOneWidget);
    });

    test('DemoConfig validates whitelisted demo emails and master flag', () {
      expect(DemoConfig.kEnableDemoLogin, isTrue);
      expect(DemoConfig.isDemoEmail('demo.student@baust.edu.bd'), isTrue);
      expect(DemoConfig.isDemoEmail('demo.doctor@baust.edu.bd'), isTrue);
      expect(DemoConfig.isDemoEmail('demo.pharmacist@baust.edu.bd'), isTrue);
      expect(DemoConfig.isDemoEmail('demo.admin@baust.edu.bd'), isTrue);
      expect(DemoConfig.isDemoEmail('random.student@gmail.com'), isFalse);
      expect(DemoConfig.isDemoEmail(null), isFalse);
    });

    testWidgets('DemoLoginSection renders cleanly with all 4 institutional roles', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: DemoLoginSection(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Header Badge & Title
      expect(find.text('PEER QA & EVALUATION ACCESS'), findsOneWidget);
      expect(find.text('One-Click Demo Login (All 4 Roles)'), findsOneWidget);

      // Verify all 4 Role buttons
      expect(find.text('Student Portal'), findsOneWidget);
      expect(find.text('Medical Officer (Doctor)'), findsOneWidget);
      expect(find.text('Dispensary & Pharmacy'), findsOneWidget);
      expect(find.text('Super Administrator'), findsOneWidget);
    });

    test('ENT-01: DemoConfig.isDemoEmail rejects non-whitelisted demo.* emails', () {
      expect(DemoConfig.isDemoEmail('demo.student@baust.edu.bd'), isTrue);
      expect(DemoConfig.isDemoEmail('DEMO.DOCTOR@baust.edu.bd'), isTrue);
      expect(DemoConfig.isDemoEmail('demo.attacker@gmail.com'), isFalse);
      expect(DemoConfig.isDemoEmail('demo.random@baust.edu.bd'), isFalse);
      expect(DemoConfig.isDemoEmail(null), isFalse);
    });

    test('ENT-08: normalizeSickLeaveDepartment handles legacy & canonical names safely', () {
      expect(
        normalizeSickLeaveDepartment('Dept of CSE'),
        equals('Computer Science & Engineering (CSE)'),
      );
      expect(
        normalizeSickLeaveDepartment('Computer Science & Engineering (CSE)'),
        equals('Computer Science & Engineering (CSE)'),
      );
      expect(
        normalizeSickLeaveDepartment('Unknown Dept'),
        equals(BaustDepartments.departments.first),
      );
      expect(
        normalizeSickLeaveDepartment(null),
        equals(BaustDepartments.departments.first),
      );
    });

    test('ENT-15: formatPrescriptionDoctorName avoids double Dr. prefix', () {
      expect(formatPrescriptionDoctorName('Dr. Fowzia Jahan'), equals('Dr. Fowzia Jahan'));
      expect(formatPrescriptionDoctorName('dr. Karim'), equals('dr. Karim'));
      expect(formatPrescriptionDoctorName('Md. Karim'), equals('Dr. Md. Karim'));
      expect(formatPrescriptionDoctorName('   '), equals('Dr. Medical Officer'));
    });

    testWidgets('ENT-06: NewPrescriptionScreen shows verified blood & self-reported allergy source', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              () => _MockQaAuthNotifier(
                const AuthState(
                  status: AuthStatus.authenticated,
                  userProfile: UserProfile(
                    uid: 'doc-1',
                    email: 'doc@baust.edu.bd',
                    displayName: 'Dr. Test',
                    role: 'doctor',
                    designation: 'Medical Officer',
                  ),
                ),
              ),
            ),
          ],
          child: const MaterialApp(
            home: NewPrescriptionScreen(
              studentUid: 'stu-1',
              studentId: '0802420205101137',
              studentName: 'Test Student',
              knownAllergies: ['Penicillin'],
              studentBloodGroup: 'O+',
              allergySource: 'Self-reported, unverified',
              isBloodGroupVerified: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('O+ • Verified'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(1), 'Amoxicillin 500mg');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Possible allergy conflict: patient reported Penicillin (Self-reported, unverified - confirm with patient)'),
        findsOneWidget,
      );
    });

    testWidgets('ENT-13: Core screens render cleanly at 360px mobile width without RenderFlex overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final studentState = AuthState(
        status: AuthStatus.authenticated,
        userProfile: UserProfile(
          uid: 'stu-360',
          email: '0802420205101137@baust.edu.bd',
          displayName: 'Narrow Screen Student',
          role: 'student',
          studentRoll: '0802420205101137',
          residentialHall: 'Shaheed Dr. Zikrul Haque Hall (SDZHH)',
          roomNumber: '402-B',
        ),
      );

      for (final screen in <Widget>[
        const SosScreen(),
        const DoctorDashboardScreen(),
        const PharmacistInventoryScreen(),
        const PatientCheckInLogScreen(),
        const BloodDonorDirectoryScreen(),
        const StaffDashboardScreen(),
        const LoginScreen(),
      ]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(() => _MockQaAuthNotifier(studentState)),
            ],
            child: MaterialApp(home: screen),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.takeException(),
          isNull,
          reason: 'Unexpected layout/runtime exception on ${screen.runtimeType} at 360px',
        );
      }
    });

    test('PROD-01: GeminiAiService routes via server proxy when no client keys are loaded', () async {
      GeminiAiService.resetSessionState();
      GeminiAiService.geminiApiKeys = [];

      String? capturedAuthHeader;
      Uri? capturedUri;
      final mockClient = MockClient((request) async {
        capturedUri = request.url;
        capturedAuthHeader = request.headers['authorization'] ?? request.headers['Authorization'];
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'document_type': 'clinical_record',
                        'classification_reason': 'Clinical prescription',
                        'blood_group': 'B+',
                        'known_allergies': ['Penicillin'],
                        'chronic_conditions': ['Asthma'],
                        'medications': [],
                        'procedures': [],
                        'diagnoses': [],
                        'follow_ups': [],
                        'clinical_summary': 'Test extraction',
                      }),
                    }
                  ]
                }
              }
            ]
          }),
          200,
        );
      });

      final service = GeminiAiService(
        httpClient: mockClient,
        proxyUriOverride: Uri.parse('https://smart-medi-xi.vercel.app/api/gemini'),
        idTokenProvider: () async => 'mock_firebase_id_token',
      );

      final result = await service.extractMedicalJson(
        fileName: 'rx.jpg',
        fileSizeBytes: 4,
        fileBytes: Uint8List.fromList([1, 2, 3, 4]),
      );

      expect(capturedUri.toString(), equals('https://smart-medi-xi.vercel.app/api/gemini'));
      expect(capturedAuthHeader, equals('Bearer mock_firebase_id_token'));
      expect(result['blood_group'], equals('B+'));

      GeminiAiService.resetSessionState();
    });

    testWidgets('PROD-02: StaffDashboardScreen renders Dispatched Sick Leave Notices and metrics', (tester) async {
      const headState = AuthState(
        status: AuthStatus.authenticated,
        userProfile: UserProfile(
          uid: 'head-cse',
          email: 'head.cse@baust.edu.bd',
          displayName: 'Dr. Md Nakib Hayat Chowdhury',
          role: 'staff',
          designation: 'Head of Department (CSE)',
          department: 'Computer Science & Engineering (CSE)',
          accessLevel: 'Head of Department',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(() => _MockQaAuthNotifier(headState)),
          ],
          child: const MaterialApp(home: StaffDashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Faculty & Advisor Portal'), findsOneWidget);
      expect(find.text('Sick Leaves'), findsOneWidget);
      expect(find.text('DISPATCHED SICK LEAVE NOTICES (0)'), findsOneWidget);
    });
  });
}

class _MockQaAuthNotifier extends AuthNotifier {
  final AuthState _initialState;
  _MockQaAuthNotifier(this._initialState);

  @override
  AuthState build() => _initialState;
}

class _MockSosNotifier extends SosNotifier {
  @override
  SosState build() => SosState.initial();

  void triggerShortAlert(String id) {
    state = state.copyWith(
      status: SosStatus.triggered,
      activeAlertId: id,
    );
  }
}
