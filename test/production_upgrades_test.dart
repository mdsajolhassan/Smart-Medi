import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_medi/core/services/campus_config_service.dart';
import 'package:smart_medi/core/utils/date_format_utils.dart';
import 'package:smart_medi/features/admin_portal/presentation/screens/superadmin_dashboard.dart';
import 'package:smart_medi/features/advisor_portal/presentation/screens/staff_dashboard_screen.dart';
import 'package:smart_medi/features/auth_rbac/presentation/controllers/auth_controller.dart';
import 'package:smart_medi/features/blood_bank/presentation/screens/blood_donor_directory.dart';
import 'package:smart_medi/features/dashboard/data/services/medical_dossier_pdf_service.dart';
import 'package:smart_medi/features/dashboard/presentation/screens/detailed_medical_history_screen.dart';
import 'package:smart_medi/features/emergency_sos/presentation/screens/sos_screen.dart';
import 'package:smart_medi/features/medical_operations/data/models/prescription_model.dart';
import 'package:smart_medi/features/medical_operations/data/services/prescription_pdf_service.dart';
import 'package:smart_medi/features/medical_operations/data/services/sick_leave_pdf_service.dart';
import 'package:smart_medi/features/medical_operations/presentation/screens/doctor_dashboard_screen.dart';
import 'package:smart_medi/features/medical_operations/presentation/screens/pharmacist_inventory_screen.dart';

class _MockProdAuthNotifier extends AuthNotifier {
  final AuthState _initialState;
  _MockProdAuthNotifier(this._initialState);

  @override
  AuthState build() => _initialState;
}

void main() {
  group('Production Readiness Upgrades Tests', () {
    test('DateFormatUtils converts UTC timestamps to Asia/Dhaka (+06:00) and pads dd/MM/yyyy cleanly', () {
      final utcInstant = DateTime.utc(2026, 4, 5, 19, 30); // 19:30 UTC -> 01:30 AM next day (06/04/2026) in Dhaka
      expect(DateFormatUtils.formatDate(utcInstant), equals('06/04/2026'));
      expect(DateFormatUtils.formatDateTime(utcInstant), equals('06/04/2026 • 01:30 AM'));

      final localInstant = DateTime(2026, 12, 19, 14, 5);
      expect(DateFormatUtils.formatDate(localInstant), equals('19/12/2026'));
      expect(DateFormatUtils.formatDateTime(localInstant), equals('19/12/2026 • 02:05 PM'));
      expect(DateFormatUtils.formatDate(null), equals('Not available'));
    });

    test('CampusMedicalConfig parses institutional hotlines and falls back safely', () {
      const emptyCfg = CampusMedicalConfig();
      expect(emptyCfg.hasConfiguredHotline, isFalse);
      expect(emptyCfg.hotlineDisplay, equals('Coming soon'));
      expect(emptyCfg.morningHours, equals('08:00 AM - 02:00 PM'));

      final configured = CampusMedicalConfig.fromMap({
        'medicalHotline': '01769675576',
        'ambulancePhone': '01712645975',
        'morningHours': '08:30 AM - 02:30 PM',
        'eveningHours': '05:00 PM - 09:00 PM',
        'emergencyCoverage': '24/7 Campus Ambulance',
      });
      expect(configured.hasConfiguredHotline, isTrue);
      expect(configured.hotlineDisplay, equals('01769675576'));
      expect(configured.ambulanceDisplay, equals('01712645975'));
      expect(configured.morningHours, equals('08:30 AM - 02:30 PM'));
      expect(configured.emergencyCoverage, equals('24/7 Campus Ambulance'));
    });

    test('PrescriptionModel tracks dispensing state and PDF generators produce valid %PDF documents', () async {
      final rx = PrescriptionModel(
        id: 'rx_prod_1',
        studentUid: 'stu_1',
        studentId: '0802420205101137',
        studentName: 'মোঃ সজল হাসান (Sajol)',
        doctorUid: 'doc_1',
        doctorName: 'Dr. Fowzia Jahan',
        doctorDesignation: 'Senior Medical Officer',
        diagnosis: 'Acute Viral Fever',
        items: const [
          PrescriptionItem(name: 'Napa 500mg', dose: '1 tab', frequency: '1+0+1', duration: '3 days'),
        ],
        dispenseStatus: 'DISPENSED',
        dispensedByName: 'Md. Mozaffor Hossain',
        createdAt: DateTime(2026, 12, 19),
        studentDepartment: 'Computer Science & Engineering (CSE)',
        studentBloodGroup: 'B+',
        isBloodGroupVerified: true,
      );
      expect(rx.isDispensed, isTrue);

      final rxPdf = await PrescriptionPdfService.generatePdf(rx);
      expect(String.fromCharCodes(rxPdf.take(5)), equals('%PDF-'));

      const leave = SickLeaveRecord(
        leaveId: 'SL-9901',
        studentId: 'stu_1',
        studentRoll: '0802420205101137',
        studentName: 'MD. Sajol Hassan',
        department: 'Computer Science & Engineering (CSE)',
        days: 3,
        startDate: '19/12/2026',
        endDate: '22/12/2026',
        diagnosis: 'Viral Fever',
        doctorNote: 'Rest recommended.',
        doctorName: 'Dr. Fowzia Jahan',
      );
      final leavePdf = await SickLeavePdfService.generatePdf(leave);
      expect(String.fromCharCodes(leavePdf.take(5)), equals('%PDF-'));

      final dossierPdf = await MedicalDossierPdfService.generatePdf(
        patientName: 'MD. Sajol Hassan',
        studentRoll: '0802420205101137',
        department: 'Computer Science & Engineering (CSE)',
        locationSummary: 'SDZHH, Room 402-B',
        bloodGroup: 'B+',
        isBloodGroupVerified: true,
        provenanceLabel: 'Verified by Medical Officer',
        knownAllergies: const ['Penicillin'],
        chronicConditions: const ['Asthma'],
        activeMedications: const ['Salbutamol Inhaler'],
        surgeries: const [{'name': 'Appendectomy', 'date': '14/08/2022'}],
        prescriptions: [rx],
      );
      expect(String.fromCharCodes(dossierPdf.take(5)), equals('%PDF-'));
    });

    testWidgets('DetailedMedicalHistoryScreen Doctor View shows Verify Group control and confirmation dialog', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      const doctorState = AuthState(
        status: AuthStatus.authenticated,
        userProfile: UserProfile(
          uid: 'doc_uid_1',
          email: 'medicalcenter@baust.edu.bd',
          displayName: 'Dr. Fowzia Jahan',
          role: 'doctor',
          designation: 'Senior Medical Officer',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(() => _MockProdAuthNotifier(doctorState)),
          ],
          child: const MaterialApp(
            home: DetailedMedicalHistoryScreen(
              isDoctorView: true,
              studentUid: 'stu_uid_1',
              patientProfile: {
                'displayName': 'MD. Sajol Hassan',
                'studentRoll': '0802420205101137',
                'department': 'Computer Science & Engineering (CSE)',
                'bloodGroup': 'B+',
                'bloodGroupVerified': false,
              },
              initialData: {
                'bloodGroup': 'B+',
                'bloodGroupVerified': false,
                'bloodGroupSource': 'Self-reported, unverified',
                'entrySource': 'self_reported',
                'knownAllergies': ['Penicillin'],
              },
              initialPrescriptions: [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unverified'), findsOneWidget);
      expect(find.text('Verify Group'), findsOneWidget);

      await tester.tap(find.text('Verify Group'));
      await tester.pumpAndSettle();

      expect(find.text('Clinical Blood Group Verification'), findsOneWidget);
      await tester.tap(find.text('Verify & Sign Off'));
      await tester.pumpAndSettle();

      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Update Verified'), findsOneWidget);
    });

    testWidgets('PharmacistInventoryScreen Rx Queue matches stock and dispenses prescription cleanly', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final pendingRx = PrescriptionModel(
        id: 'rx_queue_1',
        studentUid: 'stu_1',
        studentId: '0802420205101137',
        studentName: 'MD. Sajol Hassan',
        doctorUid: 'doc_1',
        doctorName: 'Dr. Fowzia Jahan',
        doctorDesignation: 'Senior Medical Officer',
        diagnosis: 'Fever',
        items: const [
          PrescriptionItem(name: 'Napa 500mg', dose: '1 tab', frequency: '1+0+1', duration: '3 days'),
        ],
        createdAt: DateTime(2026, 12, 19),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: PharmacistInventoryScreen(prescriptionsOverride: [pendingRx]),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rx Queue (1)'), findsOneWidget);
      await tester.tap(find.text('Rx Queue (1)'));
      await tester.pumpAndSettle();

      expect(find.text('MD. Sajol Hassan (0802420205101137)'), findsOneWidget);
      expect(find.text('Dispense & Deduct'), findsOneWidget);

      await tester.tap(find.text('Dispense & Deduct'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Napa 500mg (20 avail.)'), findsOneWidget);
      await tester.tap(find.text('CONFIRM DISPENSE & UPDATE STOCK'));
      await tester.pumpAndSettle();

      expect(find.text('Rx Queue (0)'), findsOneWidget);
    });

    testWidgets('Updated portals render at 360px mobile width with zero overflow exceptions', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      const adminState = AuthState(
        status: AuthStatus.authenticated,
        userProfile: UserProfile(
          uid: 'superadmin_uid',
          email: 'mdsajolhasan5@gmail.com',
          displayName: 'MD. Sajol Hasan',
          role: 'superadmin',
        ),
      );

      for (final screen in <Widget>[
        const SosScreen(),
        const DoctorDashboardScreen(),
        const PharmacistInventoryScreen(),
        const BloodDonorDirectoryScreen(),
        const StaffDashboardScreen(),
        const SuperAdminDashboard(),
      ]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(() => _MockProdAuthNotifier(adminState)),
            ],
            child: MaterialApp(home: screen),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.takeException(),
          isNull,
          reason: 'Unexpected overflow/exception at 360px on ${screen.runtimeType}',
        );
      }
    });
  });
}
