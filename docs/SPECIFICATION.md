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
- **Medical History & Provenance Labels (`medical_history_tab_screen.dart`, `detailed_medical_history_screen.dart`):** Displays chronological timeline entries, digital prescriptions, and mutually exclusive source attribution (`Self-reported, unverified`, `AI-extracted`, or `Verified`).
- **Emergency SOS Dispatch (`sos_screen.dart`, `sos_controller.dart`):** One-tap panic SOS using saved campus hall/room or residential address, symptom category selection (with custom critical input validation), and emergency contact snapshot.
- **Blood Donor Directory (`blood_donor_directory.dart`):** Searchable and blood-group filterable campus donor directory showing only public fields and `Verified` / `Unverified` badges.

### 3. Medical Officer (Doctor) Portal
- **Patient Lookup by Student ID (`patient_lookup_screen.dart`, `student_department_directory.dart`):** Fast Student ID lookup and department-grouped student directory with immediate access to patient clinical history.
- **Allergy Safety & Conflict Checking (`doctor_allergies_banner.dart`, `drug_allergy_map.dart`):** Prominent doctor allergy banner displaying provenance (or explicit fallback when absent), paired with cross-reactive drug-family warnings (e.g., Penicillin vs. Amoxicillin) requiring explicit doctor confirmation before issuing.
- **Digital Prescriptions (`new_prescription_screen.dart`):** Supports 1–20 medicine items, diagnosis, advice, follow-up date, and atomic `WriteBatch` persistence of both the immutable prescription and an `access_logs` audit entry.
- **Paper Prescription Scanning:** Multimodal AI extraction pre-fills diagnosis and medicines with per-field `"AI-extracted - verify"` badges, patient name-mismatch checks, and full manual editing fallback.
- **PDF Prescription Export (`prescription_pdf_service.dart`):** Print/export formatted A4 prescriptions with embedded `NotoSansBengali` typography support for Bengali patient/clinical text.
- **Emergency Triage, Sick Leaves & Check-Ins (`doctor_dashboard_screen.dart`, `patient_checkin_log_screen.dart`):** Acknowledge active SOS alerts, dispatch BAUST ambulance, issue digital sick leave certificates mapped to student UIDs and canonical BAUST departments, and record patient check-ins.

### 4. Pharmacist / Nurse Portal
- **Pharmacy Inventory (`pharmacist_inventory_screen.dart`):** Add new medicines (brand, generic, dosage form, unit, initial stock, low-stock threshold, shelf rack), perform atomic `runTransaction` stock adjustments using `1x`–`20x` multipliers, filter low-stock warnings, and log patient check-ins.

### 5. Super Admin Portal
- **Staff Verification & Faculty Provisioning (`superadmin_dashboard.dart`):** Approve (`doctor`, `pharmacist`, `nurse`, `staff`) or reject pending accounts and provision institutional faculty roles.
- **Compliance Audit Trail:** Real-time read-only viewer for `access_logs` tracking doctor patient-history access and prescription issuance.

---

## Planned Backlog

1. **Official BAUST Emergency Numbers:** Populate verified medical center hotline and ambulance numbers once provided by university administration.
2. **Prescription-Linked Dispensing:** Link pharmacist medication deductions directly to active digital prescriptions.
3. **Patient Data Consent Page:** Explicit student consent management UI for clinical record sharing.
4. **Hall / Proctor Roles:** Dedicated workflows and RBAC scopes for Provosts, Hall Supervisors, and University Proctors.
5. **Server-Side AI Proxy:** Route Gemini requests through Firebase AI Logic or Cloud Functions so no API key is bundled in web assets.
6. **Clinical Verification Workflow:** Medical Officer sign-off workflow to verify self-reported blood groups and allergies (`bloodGroupVerified`).
7. **Native Android Push Notifications (FCM):** End-to-end verification of background SOS push alerts on physical Android hardware.
8. **Faculty Advisor Portal & Bulk Import:** Expanded advisor analytics and CSV/batch student roster import.
