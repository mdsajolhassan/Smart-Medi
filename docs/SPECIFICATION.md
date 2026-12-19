# Smart Medi (BAUST Medical Center) — Software Specification

Smart Medi is a role-based digital healthcare, emergency dispatch, and clinical record platform built for **Bangladesh Army University of Science and Technology (BAUST)** using Flutter (Web & Android), Riverpod, Firebase Authentication, Cloud Firestore, and Vercel.

## Architecture & UML Diagrams

Visual specifications are maintained in [`docs/DIAGRAMS.md`](DIAGRAMS.md):
- [1. Use Case Diagram](DIAGRAMS.md#1-use-case-diagram)
- [2. Activity Diagram – Scan Paper Prescription](DIAGRAMS.md#2-activity-diagram--scan-paper-prescription)
- [3. Activity Diagram – Student Medical History Upload](DIAGRAMS.md#3-activity-diagram--student-medical-history-upload)
- [4. Sequence Diagram – Scan Prescription with Key and Model Fallback](DIAGRAMS.md#4-sequence-diagram--scan-prescription-with-key-and-model-fallback)
- [5. Class Diagram](DIAGRAMS.md#5-class-diagram)

For defect tracking and enterprise audit status, see [`BUGS.md`](../BUGS.md).

---

## Implemented MVP Features by Role

### 1. Authentication, RBAC & Platform Security
- **Role-Based Login & Email Verification:** Institutional `@baust.edu.bd` student registration, staff/faculty login, Google Sign-In, email verification gating (`EmailVerificationScreen`), and role-isolated routing across Student, Doctor, Pharmacist/Nurse, Faculty/Staff, and Super Admin (`lib/app.dart`).
- **Pending Account Approval & Rejection Gate:** External/personal staff signups enter a `pending` state (`WaitingForApprovalScreen`) until reviewed by Super Admin; rejected accounts see a dedicated rejection view.
- **Firestore Security Rules & Release Deployment:** Strict least-privilege rules in `firestore.rules` verified by **25 emulator tests** (`rules_tests/firestore-rules.test.js`) and deployed as a production Flutter Web SPA on Vercel.

### 2. Student Portal
- **Profile Setup & Emergency Location (`profile_setup_screen.dart`, `profile_tab_screen.dart`):** Captures student ID, department, academic batch/term, phone, residential hall & room (or non-residential district/upazila/address), and blood donor availability opt-in.
- **Medical Onboarding & Self-Reported History (`medical_onboarding_screen.dart`, `manual_medical_history_modal.dart`):** Supports AI-assisted clinical document extraction with multi-key/model fallback (`gemini-3.5-flash`, `gemini-3.1-flash-lite`, `gemini-flash-lite-latest`, `gemini-flash-latest`), a skip option for students without prior records, and a manual self-report form for blood group, allergies, chronic conditions, and current medications.
- **Medical History & Provenance Labels (`medical_history_tab_screen.dart`, `detailed_medical_history_screen.dart`, `medical_dossier_pdf_service.dart`):** Displays chronological timeline entries, digital prescriptions, issued medical sick leave certificates with A4 PDF download (`sick_leave_pdf_service.dart`), full A4 medical dossier PDF export, and mutually exclusive source attribution (`Self-reported, unverified`, `AI-extracted`, or `Verified by Medical Officer`).
- **Emergency SOS Dispatch (`sos_screen.dart`, `sos_controller.dart`):** One-tap panic SOS using saved campus hall/room or residential address, symptom category selection, emergency contact snapshot, and live ambulance dispatch status tracking.
- **Blood Donor Directory & Urgent Requests (`blood_donor_directory.dart`):** Searchable and blood-group filterable campus donor directory showing minimal public fields, `Verified` / `Unverified` badges, clipboard dial/hotline support, and Firestore-backed urgent `blood_requests` notifications & acknowledgements.

### 3. Medical Officer (Doctor) Portal
- **Patient Lookup by Student ID (`patient_lookup_screen.dart`, `student_department_directory.dart`):** Fast Student ID lookup and department-grouped student directory with immediate access to patient clinical history.
- **Clinical Blood Group & Record Verification (`detailed_medical_history_screen.dart`):** Medical Officer sign-off dialog atomically verifying a student's blood group across clinical profile, medical history, user record, and donor directory with an immutable `verify_record` audit log.
- **Allergy Safety & Conflict Checking (`doctor_allergies_banner.dart`, `drug_allergy_map.dart`):** Prominent doctor allergy banner displaying provenance (or explicit fallback when absent), paired with cross-reactive drug-family warnings (e.g., Penicillin vs. Amoxicillin) requiring explicit doctor confirmation before issuing.
- **Digital Prescriptions (`new_prescription_screen.dart`):** Supports 1–20 medicine items, diagnosis, advice, follow-up date, and atomic `WriteBatch` persistence of both the immutable prescription (`dispenseStatus: 'PENDING'`) and an `access_logs` audit entry.
- **Paper Prescription Scanning:** Multimodal AI extraction pre-fills diagnosis and medicines with per-field `"AI-extracted - verify"` badges, patient name-mismatch checks, and full manual editing fallback.
- **PDF Prescription & Sick Leave Export (`prescription_pdf_service.dart`, `sick_leave_pdf_service.dart`):** Print/export formatted A4 prescriptions and official Medical Leave Certificates with embedded `NotoSansBengali` typography support.
- **Emergency Triage, Sick Leaves & Check-Ins (`doctor_dashboard_screen.dart`, `patient_checkin_log_screen.dart`):** Acknowledge active SOS alerts, dispatch BAUST ambulance, issue digital sick leave certificates mapped to student UIDs and canonical BAUST departments, view dynamic OPD hours, and record patient check-ins.

### 4. Pharmacist / Nurse Portal
- **Pharmacy Inventory & Rx Dispense Queue (`pharmacist_inventory_screen.dart`):** Add new medicines, perform atomic `runTransaction` stock adjustments using `1x`–`20x` multipliers, filter low-stock warnings, dispense pending digital prescriptions with atomic stock deduction and one-way `PENDING` -> `DISPENSED` tracking, and log patient check-ins.

### 5. Faculty / Academic Leadership & Super Admin Portals
- **Department / VC / Proctor Sick Leave Monitoring (`staff_dashboard_screen.dart`):** Real-time department-scoped student & medical sick leave visibility, printable Certificate PDFs, and one-click CSV export for academic attendance & examination offices.
- **Staff Verification, Live Users & Campus Config (`superadmin_dashboard.dart`, `campus_config_service.dart`):** Approve/reject pending accounts, manage user roles, review live `users`, pharmacy & sick-leave operational counts, review `access_logs` audit trails, provision institutional faculty roles, and configure official BAUST Medical Center hotline, ambulance phone, and OPD hours (`campus_config/medical_center`).

---

## Planned Backlog

1. **Official BAUST Emergency Numbers:** Configure verified hotline and ambulance numbers in Super Admin Medical Center Configuration once finalized by university administration.
2. **Patient Data Consent Page:** Explicit student consent management UI for clinical record sharing.
3. **Hall / Proctor Dedicated Login Flows:** Expanded hall-provost and proctorial disciplinary clearance screens.
4. **Native Android Push Notifications (FCM):** End-to-end verification of background SOS push alerts on physical Android hardware.
5. **Bulk Student CSV Roster Import:** Registrar-level CSV/Excel roster ingestion tool for automated cohort onboarding.
