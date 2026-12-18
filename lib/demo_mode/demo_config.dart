/// Master Configuration for Peer QA & Demo Login System
/// 
/// Set [kEnableDemoLogin] to false or delete the `lib/demo_mode/` directory
/// to completely deactivate or remove demo mode.
class DemoConfig {
  /// Master toggle for One-Click Demo Mode
  static const bool kEnableDemoLogin = true;

  /// Default demo account password
  static const String demoPassword = r'Demo@Baust2026!';

  /// Whitelisted Demo Account Emails
  static const String studentEmail = 'demo.student@baust.edu.bd';
  static const String doctorEmail = 'demo.doctor@baust.edu.bd';
  static const String pharmacistEmail = 'demo.pharmacist@baust.edu.bd';
  static const String adminEmail = 'demo.admin@baust.edu.bd';

  /// List of all whitelisted demo emails
  static const List<String> allDemoEmails = [
    studentEmail,
    doctorEmail,
    pharmacistEmail,
    adminEmail,
  ];

  /// Checks if an email belongs to a strictly whitelisted demo account
  static bool isDemoEmail(String? email) {
    if (email == null) return false;
    final lower = email.trim().toLowerCase();
    return allDemoEmails.contains(lower);
  }
}

/// Predefined profiles for instant one-click demo login
enum DemoRole {
  student,
  doctor,
  pharmacist,
  admin,
}

class DemoProfileData {
  final DemoRole role;
  final String email;
  final String displayName;
  final String roleKey;
  final String? designation;
  final String? accessLevel;
  final String? department;
  final String? studentRoll;
  final String? phone;
  final String? bloodGroup;
  final String residentialHall;
  final String roomNumber;

  const DemoProfileData({
    required this.role,
    required this.email,
    required this.displayName,
    required this.roleKey,
    this.designation,
    this.accessLevel,
    this.department,
    this.studentRoll,
    this.phone,
    this.bloodGroup,
    this.residentialHall = 'Shaheed Dr. Zikrul Haque Hall (SDZHH)',
    this.roomNumber = '402-B',
  });

  static const DemoProfileData student = DemoProfileData(
    role: DemoRole.student,
    email: DemoConfig.studentEmail,
    displayName: 'MD. Sajol Hassan (Demo Student)',
    roleKey: 'student',
    department: 'Computer Science & Engineering (CSE)',
    studentRoll: '0802420205101137',
    phone: '01712-345678',
    bloodGroup: 'B+',
    residentialHall: 'Shaheed Dr. Zikrul Haque Hall (SDZHH)',
    roomNumber: '402-B',
  );

  static const DemoProfileData doctor = DemoProfileData(
    role: DemoRole.doctor,
    email: DemoConfig.doctorEmail,
    displayName: 'Dr. Fowzia Jahan (Senior Medical Officer)',
    roleKey: 'doctor',
    designation: 'Senior Medical Officer',
    accessLevel: 'Doctor',
    department: 'BAUST Medical Center',
    phone: '01769-675576',
    bloodGroup: 'O+',
  );

  static const DemoProfileData pharmacist = DemoProfileData(
    role: DemoRole.pharmacist,
    email: DemoConfig.pharmacistEmail,
    displayName: 'Md. Mozaffor Hossain (Pharmacist / Nurse)',
    roleKey: 'pharmacist',
    designation: 'Medical Assistant / Pharmacist',
    accessLevel: 'Pharmacist',
    department: 'BAUST Medical Center',
    phone: '01712-645975',
    bloodGroup: 'A+',
  );

  static const DemoProfileData admin = DemoProfileData(
    role: DemoRole.admin,
    email: DemoConfig.adminEmail,
    displayName: 'MD. Sajol Hassan (Super Admin)',
    roleKey: 'superadmin',
    designation: 'Super Administrator',
    accessLevel: 'SuperAdmin',
    department: 'Central Administration',
    phone: '01711-000000',
    bloodGroup: 'B+',
  );

  static DemoProfileData forRole(DemoRole role) {
    switch (role) {
      case DemoRole.student:
        return student;
      case DemoRole.doctor:
        return doctor;
      case DemoRole.pharmacist:
        return pharmacist;
      case DemoRole.admin:
        return admin;
    }
  }
}
