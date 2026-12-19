import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/baust_constants.dart';
import '../../../../core/widgets/smart_medi_drawer.dart';
import '../../../auth_rbac/presentation/controllers/auth_controller.dart';
import '../../../medical_operations/data/services/sick_leave_pdf_service.dart';
import '../../../medical_operations/presentation/screens/doctor_dashboard_screen.dart';

class StaffDashboardScreen extends ConsumerStatefulWidget {
  const StaffDashboardScreen({super.key});

  @override
  ConsumerState<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends ConsumerState<StaffDashboardScreen> {
  // Live university student roster & department sick-leave feed from Firestore
  final List<Map<String, dynamic>> _allUniversityStudents = [];
  final List<Map<String, dynamic>> _departmentSickLeaves = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _studentsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sickLeavesSub;
  bool _isLoadingData = false;
  String? _streamError;

  late String _activeHierarchyTier;
  String _departmentFilter = 'All Departments';
  String _batchFilter = 'All Batches';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _activeHierarchyTier = 'Head of Department';
    _listenToLivePortalData();
  }

  @override
  void dispose() {
    _studentsSub?.cancel();
    _sickLeavesSub?.cancel();
    super.dispose();
  }

  void _listenToLivePortalData() {
    if (Firebase.apps.isEmpty) return;
    _isLoadingData = true;
    try {
      _studentsSub = FirebaseFirestore.instance
          .collection(FirestoreCollections.students)
          .limit(150)
          .snapshots()
          .listen(
        (snap) {
          if (!mounted) return;
          final loaded = snap.docs.map((doc) {
            final data = doc.data();
            final rawDept = data['department']?.toString();
            final dept = rawDept != null && rawDept.trim().isNotEmpty
                ? normalizeSickLeaveDepartment(rawDept)
                : BaustDepartments.departments.first;
            return <String, dynamic>{
              'uid': doc.id,
              'name': (data['displayName'] ?? data['name'] ?? 'BAUST Student').toString(),
              'roll': (data['studentRoll'] ?? data['studentId'] ?? 'N/A').toString(),
              'department': dept,
              'batch': (data['batch'] ?? data['level'] ?? 'Undergraduate').toString(),
              'hall': (data['residentialHall'] ?? 'Campus Resident').toString(),
              'room': (data['roomNumber'] ?? 'N/A').toString(),
              'blood': (data['bloodGroup'] ?? 'Unverified').toString(),
              'bloodVerified': data['bloodGroupVerified'] == true,
              'advisor': (data['advisorName'] ?? data['advisorId'] ?? 'Department Advisor').toString(),
              'flags': List<String>.from(data['criticalFlags'] ?? const []),
              'hasEmergency': data['hasActiveEmergency'] == true,
            };
          }).toList();
          setState(() {
            _isLoadingData = false;
            _streamError = null;
            _allUniversityStudents
              ..clear()
              ..addAll(loaded);
          });
        },
        onError: (e) {
          if (!mounted) return;
          setState(() {
            _isLoadingData = false;
            _streamError = 'Notice loading student roster: $e';
          });
        },
      );

      _sickLeavesSub = FirebaseFirestore.instance
          .collection('sick_leaves')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .listen(
        (snap) {
          if (!mounted) return;
          final leaves = snap.docs.map((doc) {
            final data = doc.data();
            final rawDept = data['department']?.toString();
            return <String, dynamic>{
              'leaveId': data['leaveId'] ?? doc.id,
              'studentName': (data['studentName'] ?? 'Unknown Student').toString(),
              'studentRoll': (data['studentRoll'] ?? 'N/A').toString(),
              'department': normalizeSickLeaveDepartment(rawDept),
              'days': data['days'] ?? 1,
              'startDate': (data['startDate'] ?? '').toString(),
              'endDate': (data['endDate'] ?? '').toString(),
              'diagnosis': (data['diagnosis'] ?? '').toString(),
              'doctorNote': (data['doctorNote'] ?? '').toString(),
              'doctorName': (data['doctorName'] ?? 'Medical Officer').toString(),
              'doctorDesignation': (data['doctorDesignation'] ?? 'BAUST Medical Center').toString(),
              'createdAt': data['createdAt'],
              'status': (data['status'] ?? 'APPROVED & DISPATCHED').toString(),
            };
          }).toList();
          setState(() {
            _departmentSickLeaves
              ..clear()
              ..addAll(leaves);
          });
        },
        onError: (e) {
          if (!mounted) return;
          setState(() {
            _streamError ??= 'Notice loading sick leaves: $e';
          });
        },
      );
    } catch (e) {
      _isLoadingData = false;
      _streamError = 'Unable to attach live faculty streams: $e';
    }
  }

  List<Map<String, dynamic>> _getFilteredSickLeaves(UserProfile? user) {
    final staffDept = normalizeSickLeaveDepartment(user?.department);
    return _departmentSickLeaves.where((leave) {
      if (_activeHierarchyTier == 'VC / Proctor') {
        if (_departmentFilter != 'All Departments') {
          return leave['department'] == _departmentFilter;
        }
        return true;
      }
      return leave['department'] == staffDept;
    }).toList();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = ref.read(authControllerProvider).userProfile;
    if (user != null && user.accessLevel != null) {
      final role = user.accessLevel!;
      if (role.contains('VC') || role.contains('Vice Chancellor') || role.contains('Proctor')) {
        _activeHierarchyTier = 'VC / Proctor';
      } else if (role.contains('Head')) {
        _activeHierarchyTier = 'Head of Department';
      } else if (role.contains('Coordinator')) {
        _activeHierarchyTier = 'Batch Coordinator';
      } else {
        _activeHierarchyTier = 'Advisor';
      }
    }
  }

  List<Map<String, dynamic>> _getFilteredStudents(UserProfile? user) {
    final staffDept = normalizeSickLeaveDepartment(user?.department);
    final staffName = user?.displayName ?? 'Faculty / Advisor';

    List<Map<String, dynamic>> results = List.from(_allUniversityStudents);

    // 1. Hierarchical Access Scope Filtering
    switch (_activeHierarchyTier) {
      case 'VC / Proctor':
        // University-wide: All students accessible, can filter by department
        if (_departmentFilter != 'All Departments') {
          results = results.where((s) => s['department'] == _departmentFilter).toList();
        }
        break;

      case 'Head of Department':
        // Department View: Strictly limited to the Head's department
        results = results.where((s) => s['department'] == staffDept).toList();
        if (_batchFilter != 'All Batches') {
          results = results.where((s) => s['batch'] == _batchFilter).toList();
        }
        break;

      case 'Batch Coordinator':
        // Batch View: Limited to Coordinator's department and selected batch filter
        results = results.where((s) {
          final matchesDept = s['department'] == staffDept;
          final matchesBatch = _batchFilter == 'All Batches' || s['batch'] == _batchFilter;
          return matchesDept && matchesBatch;
        }).toList();
        break;

      case 'Advisor':
      default:
        // Advisor View: Strictly assigned students
        results = results.where((s) {
          final advisorName = (s['advisor'] ?? '') as String;
          return advisorName.toLowerCase().contains(staffName.toLowerCase()) ||
              staffName.toLowerCase().contains(advisorName.toLowerCase());
        }).toList();
        break;
    }

    // 2. Search Query Filter
    if (_searchQuery.trim().isNotEmpty) {
      final query = _searchQuery.toLowerCase().trim();
      results = results.where((s) {
        final name = (s['name'] as String).toLowerCase();
        final roll = (s['roll'] as String).toLowerCase();
        final hall = (s['hall'] as String).toLowerCase();
        return name.contains(query) || roll.contains(query) || hall.contains(query);
      }).toList();
    }

    return results;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.userProfile;
    final filteredList = _getFilteredStudents(user);
    final filteredLeaves = _getFilteredSickLeaves(user);

    final criticalFlagCount =
        filteredList.where((s) => (s['flags'] as List).isNotEmpty).length;

    return Scaffold(
      backgroundColor: BaustColors.surfaceBg,
      drawer: const SmartMediDrawer(),
      appBar: AppBar(
        leading: Builder(
          builder: (context) {
            final canPop = ModalRoute.of(context)?.canPop ?? false;
            if (canPop) {
              return IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              );
            }
            return IconButton(
              tooltip: 'Open navigation drawer',
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            );
          },
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: Image.asset(
                'assets/branding/smart_medi_icon_1024.png',
                height: 28,
                width: 28,
                fit: BoxFit.contain,
              ),
            ),
            const Flexible(
              child: Text(
                'Faculty & Advisor Portal',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Faculty Profile Summary Header Card
            _buildFacultyProfileHeader(user),

            const SizedBox(height: 16),

            // Dynamic Hierarchy Tier Switcher (Interactive for testing all 4 roles)
            _buildHierarchyScopeBanner(),

            const SizedBox(height: 16),

            // Metrics Summary Row
            _buildMetricsRow(
              totalCount: filteredList.length,
              sickLeaveCount: filteredLeaves.length,
              criticalCount: criticalFlagCount,
            ),

            if (_streamError != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  _streamError!,
                  style: const TextStyle(fontSize: 12, color: BaustColors.emergencyRed),
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Live Dispatched Digital Sick Leave Notices
            _buildDepartmentSickLeavesSection(filteredLeaves),

            const SizedBox(height: 16),

            // Search and Tier-Specific Filter Controls
            _buildFiltersCard(),

            const SizedBox(height: 16),

            // Student Roster Section Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'ACTIVE COHORT STUDENTS (${filteredList.length})',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: BaustColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _activeHierarchyTier,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: BaustColors.primaryNavy,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Student Cards List
            if (_isLoadingData && filteredList.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filteredList.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.search_off, size: 48, color: BaustColors.textMuted),
                    SizedBox(height: 8),
                    Text(
                      'No students assigned yet.',
                      style: TextStyle(color: BaustColors.textMuted),
                    ),
                  ],
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredList.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  return _buildStudentCard(filteredList[index]);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFacultyProfileHeader(UserProfile? user) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: BaustColors.primaryNavy.withValues(alpha: 0.1),
            child: const Icon(Icons.person_pin, size: 34, color: BaustColors.primaryNavy),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.displayName ?? 'Faculty / Academic Staff',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: BaustColors.textDark,
                  ),
                ),
                Text(
                  '${user?.designation ?? "Academic Advisor"} • ${user?.department ?? "BAUST Faculty"}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 4),
                Text(
                  user?.email != null && user!.email.isNotEmpty
                      ? 'Official Email: ${user.email}'
                      : 'Official Email: Not found - confirm with patient',
                  style: const TextStyle(fontSize: 11, color: BaustColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHierarchyScopeBanner() {
    final isExecutive = _activeHierarchyTier == 'VC / Proctor';
    final isHead = _activeHierarchyTier == 'Head of Department';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isExecutive
              ? [const Color(0xFF1E3A8A), const Color(0xFF1E40AF)]
              : isHead
                  ? [const Color(0xFF0F766E), const Color(0xFF115E59)]
                  : [const Color(0xFF1E293B), const Color(0xFF334155)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isExecutive ? Icons.military_tech : Icons.security,
                    color: Colors.amberAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Flexible(
                    child: Text(
                      'Active RBAC Governance Tier:',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (kDebugMode || const bool.fromEnvironment('SHOW_DEV_SANDBOX', defaultValue: false))
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: DropdownButton<String>(
                    value: _activeHierarchyTier,
                    isExpanded: true,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    underline: const SizedBox.shrink(),
                    icon: const Icon(Icons.arrow_drop_down, color: Colors.amberAccent),
                    items: const [
                      DropdownMenuItem(value: 'VC / Proctor', child: Text('VC / Proctor (University)', overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 'Head of Department', child: Text('Head of Department', overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 'Batch Coordinator', child: Text('Batch Coordinator', overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 'Advisor', child: Text('Advisor (Guide Teacher)', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _activeHierarchyTier = val);
                    },
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _activeHierarchyTier,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _getScopeDescription(),
            style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.3),
          ),
        ],
      ),
    );
  }

  String _getScopeDescription() {
    switch (_activeHierarchyTier) {
      case 'VC / Proctor':
        return 'University-Wide Authority: Full visibility across all faculties, residential halls, and critical health incidents.';
      case 'Head of Department':
        return 'Department Leadership: Aggregated clinical data across all batches within your engineering department.';
      case 'Batch Coordinator':
        return 'Batch Cohort Scope: Focused on your assigned academic batch with mentor assignment breakdown.';
      case 'Advisor':
      default:
        return 'Guide Advisor Scope: Medical profiles and emergency alerts isolated strictly to your assigned advisees.';
    }
  }

  Widget _buildMetricsRow({
    required int totalCount,
    required int sickLeaveCount,
    required int criticalCount,
  }) {
    return Row(
      children: [
        _buildMetricTile('Cohort Total', '$totalCount', BaustColors.primaryNavy, Icons.school),
        const SizedBox(width: 10),
        _buildMetricTile(
          'Sick Leaves',
          '$sickLeaveCount',
          sickLeaveCount > 0 ? BaustColors.primaryArmyGreen : Colors.grey,
          Icons.assignment_turned_in_outlined,
        ),
        const SizedBox(width: 10),
        _buildMetricTile('Critical Flags', '$criticalCount', Colors.amber.shade800, Icons.flag),
      ],
    );
  }

  Widget _buildDepartmentSickLeavesSection(List<Map<String, dynamic>> leaves) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.assignment_turned_in, color: BaustColors.primaryArmyGreen, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'DISPATCHED SICK LEAVE NOTICES (${leaves.length})',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: BaustColors.primaryArmyGreen,
                  ),
                ),
              ),
              if (leaves.isNotEmpty)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: BaustColors.primaryNavy,
                  ),
                  icon: const Icon(Icons.copy_all_outlined, size: 15),
                  label: const Text('Copy CSV', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  onPressed: () {
                    String csvCell(String v) => '"${v.replaceAll('"', '""')}"';
                    final buffer = StringBuffer('LeaveID,StudentName,Roll,Department,Days,StartDate,EndDate,Diagnosis,Status\n');
                    for (final l in leaves) {
                      buffer.writeln([
                        csvCell((l['leaveId'] ?? '').toString()),
                        csvCell((l['studentName'] ?? '').toString()),
                        csvCell((l['studentRoll'] ?? '').toString()),
                        csvCell((l['department'] ?? '').toString()),
                        '${l['days'] ?? 1}',
                        csvCell((l['startDate'] ?? '').toString()),
                        csvCell((l['endDate'] ?? '').toString()),
                        csvCell((l['diagnosis'] ?? '').toString()),
                        csvCell((l['status'] ?? '').toString()),
                      ].join(','));
                    }
                    Clipboard.setData(ClipboardData(text: buffer.toString()));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: BaustColors.successGreen,
                        content: Text('Copied ${leaves.length} sick leave record(s) as CSV for reporting.'),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (leaves.isEmpty)
            const Text(
              'No medical sick leave certificates dispatched for this scope yet.',
              style: TextStyle(fontSize: 12, color: BaustColors.textMuted),
            )
          else
            ...leaves.take(10).map((leave) {
              final days = leave['days'] ?? 1;
              return Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${leave['studentName']} (${leave['studentRoll']})',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: BaustColors.primaryArmyGreen.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$days ${days == 1 ? "Day" : "Days"}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: BaustColors.primaryArmyGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${leave['department']} • ${leave['startDate']} to ${leave['endDate']}',
                      style: const TextStyle(fontSize: 11, color: BaustColors.textMuted),
                    ),
                    if ((leave['diagnosis'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Clinical Basis: ${leave['diagnosis']}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: BaustColors.primaryNavy,
                          side: const BorderSide(color: BaustColors.primaryNavy),
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        ),
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 14),
                        label: const Text('Certificate PDF', style: TextStyle(fontSize: 11)),
                        onPressed: () {
                          final record = SickLeaveRecord.fromMap(
                            (leave['leaveId'] ?? 'leave').toString(),
                            Map<String, dynamic>.from(leave),
                          );
                          SickLeavePdfService.printOrShare(record);
                        },
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildMetricTile(String title, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
            ),
            Text(
              title,
              style: const TextStyle(fontSize: 10, color: BaustColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFiltersCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          // Search Input
          TextField(
            decoration: InputDecoration(
              hintText: 'Search student name, roll, or hall...',
              prefixIcon: const Icon(Icons.search, color: BaustColors.primaryNavy),
              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (val) => setState(() => _searchQuery = val),
          ),

          // Department selector for VC/Proctor tier
          if (_activeHierarchyTier == 'VC / Proctor') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _departmentFilter,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Filter by Department',
                prefixIcon: Icon(Icons.filter_alt_outlined, color: BaustColors.primaryNavy),
                contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              ),
              items: [
                'All Departments',
                ...BaustDepartments.departments,
              ]
                  .map((d) => DropdownMenuItem(
                        value: d,
                        child: Text(
                          d,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _departmentFilter = val);
              },
            ),
          ],

          // Batch selector for Head of Dept & Batch Coordinator tiers
          if (_activeHierarchyTier == 'Head of Department' ||
              _activeHierarchyTier == 'Batch Coordinator') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _batchFilter,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Filter by Academic Batch',
                prefixIcon: Icon(Icons.calendar_today_outlined, color: BaustColors.primaryNavy),
                contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              ),
              items: const [
                DropdownMenuItem(value: 'All Batches', child: Text('All Department Batches', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: '10th Batch', child: Text('10th Batch (Senior)', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: '11th Batch', child: Text('11th Batch (Junior)', overflow: TextOverflow.ellipsis)),
                DropdownMenuItem(value: '12th Batch', child: Text('12th Batch (Freshmen)', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _batchFilter = val);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> student) {
    final hasEmergency = student['hasEmergency'] == true;
    final flags = student['flags'] as List;

    return Card(
      elevation: hasEmergency ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: hasEmergency ? BaustColors.emergencyRed : Colors.transparent,
          width: hasEmergency ? 2 : 0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: hasEmergency
                      ? Colors.red.shade100
                      : BaustColors.primaryNavy.withValues(alpha: 0.1),
                  child: Icon(
                    hasEmergency ? Icons.notification_important : Icons.person,
                    color: hasEmergency ? BaustColors.emergencyRed : BaustColors.primaryNavy,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              student['name'],
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                          if (hasEmergency) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: BaustColors.emergencyRed,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'ACTIVE SOS',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        'Roll: ${student['roll']} • ${student['batch']}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    student['bloodVerified'] == true
                        ? '${student['blood']} Verified'
                        : student['blood'],
                    style: TextStyle(
                      color: student['bloodVerified'] == true
                          ? BaustColors.successGreen
                          : BaustColors.emergencyRed,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            Row(
              children: [
                const Icon(Icons.apartment, size: 15, color: BaustColors.textMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${student['hall']}, Room ${student['room']}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.co_present, size: 15, color: BaustColors.textMuted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Advisor: ${student['advisor']}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: BaustColors.textMuted),
                  ),
                ),
              ],
            ),
            if (flags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: flags.map((flag) {
                  return Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Colors.amber.shade100,
                    label: Text(
                      flag.toString(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.brown.shade900,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
