import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/baust_constants.dart';
import '../../../../core/services/campus_config_service.dart';
import '../../../auth_rbac/presentation/controllers/auth_controller.dart';

/// Minimal public donor profile representation in the campus blood bank directory (H2)
/// Adheres strictly to minimal public fields:
/// NEVER exposes studentId/roll, allergies, conditions, medications, or clinical history.
class BloodDonorRecord {
  final String id;
  final String displayName;
  final String bloodGroup;
  final bool bloodGroupVerified;
  final String department;
  final String hall;
  final bool isAvailable;
  final String? phone; // Optional: only if user explicitly opted in (default hidden)
  final DateTime? updatedAt;

  const BloodDonorRecord({
    required this.id,
    required this.displayName,
    required this.bloodGroup,
    required this.bloodGroupVerified,
    required this.department,
    required this.hall,
    required this.isAvailable,
    this.phone,
    this.updatedAt,
  });

  factory BloodDonorRecord.fromFirestore(String id, Map<String, dynamic> data) {
    DateTime? updated;
    if (data['updatedAt'] is Timestamp) {
      updated = (data['updatedAt'] as Timestamp).toDate();
    }

    return BloodDonorRecord(
      id: id,
      displayName: data['displayName']?.toString() ?? 'Anonymous Volunteer',
      bloodGroup: data['bloodGroup']?.toString() ?? 'Unknown',
      bloodGroupVerified: data['bloodGroupVerified'] as bool? ?? false,
      department: data['department']?.toString() ?? 'General',
      hall: data['hall']?.toString() ?? 'Campus Resident',
      isAvailable: data['isAvailable'] as bool? ?? true,
      phone: data['phone']?.toString(),
      updatedAt: updated,
    );
  }
}

class BloodDonorDirectoryScreen extends ConsumerStatefulWidget {
  final bool showAppBar;

  const BloodDonorDirectoryScreen({
    super.key,
    this.showAppBar = true,
  });

  @override
  ConsumerState<BloodDonorDirectoryScreen> createState() =>
      _BloodDonorDirectoryScreenState();
}

class _BloodDonorDirectoryScreenState
    extends ConsumerState<BloodDonorDirectoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedBloodGroup = 'All';

  final List<String> _bloodGroups = [
    'All',
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _callDonor(BloodDonorRecord donor) {
    final hasPhone = donor.phone != null && donor.phone!.trim().isNotEmpty;
    final campusConfig =
        ref.read(campusConfigProvider).asData?.value ?? const CampusMedicalConfig();
    final messenger = ScaffoldMessenger.of(context);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.phone, color: BaustColors.emergencyRed),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Contact Blood Donor', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              donor.displayName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(
              '${donor.department} • ${donor.hall}',
              style: const TextStyle(fontSize: 12, color: BaustColors.textMuted),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    hasPhone ? Icons.phone_android : Icons.privacy_tip_outlined,
                    size: 20,
                    color: hasPhone ? BaustColors.primaryArmyGreen : Colors.amber.shade800,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasPhone ? donor.phone! : 'Phone hidden by donor for privacy',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: hasPhone ? BaustColors.textDark : Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Donor Blood Group: ${donor.bloodGroup} (${donor.bloodGroupVerified ? "Verified" : "Unverified"})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: BaustColors.emergencyRed,
              ),
            ),
            if (!hasPhone) ...[
              const SizedBox(height: 8),
              Text(
                'This volunteer has hidden their personal number. Coordinate through BAUST Medical Center (${campusConfig.hotlineDisplay}) or send an SOS Request.',
                style: const TextStyle(fontSize: 11, color: BaustColors.textMuted),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: BaustColors.primaryArmyGreen,
              foregroundColor: Colors.white,
            ),
            icon: Icon(hasPhone ? Icons.copy : Icons.local_hospital, size: 16),
            label: Text(hasPhone
                ? 'Copy Number'
                : (campusConfig.hasConfiguredHotline ? 'Copy Hotline' : 'Send SOS Instead')),
            onPressed: () {
              Navigator.pop(ctx);
              if (hasPhone) {
                Clipboard.setData(ClipboardData(text: donor.phone!.trim()));
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: BaustColors.primaryArmyGreen,
                    content: Text(
                      'Copied ${donor.displayName}\'s number (${donor.phone!.trim()}) to clipboard.',
                    ),
                  ),
                );
              } else if (campusConfig.hasConfiguredHotline) {
                Clipboard.setData(ClipboardData(text: campusConfig.medicalHotline.trim()));
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: BaustColors.primaryArmyGreen,
                    content: Text(
                      'Copied BAUST Medical Center hotline (${campusConfig.hotlineDisplay}) to clipboard.',
                    ),
                  ),
                );
              } else {
                _sendEmergencyRequest(donor);
              }
            },
          ),
        ],
      ),
    );
  }

  void _sendEmergencyRequest(BloodDonorRecord donor) {
    final locationController = TextEditingController(text: 'BAUST Medical Center, Saidpur');
    final noteController = TextEditingController();
    String selectedUrgency = 'URGENT';
    bool isSubmitting = false;
    final messenger = ScaffoldMessenger.of(context);
    final authUser = ref.read(authControllerProvider).userProfile;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.emergency_outlined, color: BaustColors.emergencyRed),
              SizedBox(width: 8),
              Expanded(
                child: Text('Emergency Blood Request', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Send an urgent campus blood request to ${donor.displayName} (${donor.bloodGroup}) at ${donor.hall}.',
                  style: const TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedUrgency,
                  decoration: const InputDecoration(
                    labelText: 'Urgency Level',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'CRITICAL', child: Text('CRITICAL (Immediate Need)')),
                    DropdownMenuItem(value: 'URGENT', child: Text('URGENT (Today)')),
                    DropdownMenuItem(value: 'NORMAL', child: Text('NORMAL (Scheduled)')),
                  ],
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedUrgency = val);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationController,
                  decoration: const InputDecoration(
                    labelText: 'Reporting Location *',
                    hintText: 'e.g. BAUST Medical Center / Combined Military Hospital',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Clinical / Ward Note (Optional)',
                    hintText: 'e.g. Whole blood needed for emergency stabilization',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: BaustColors.emergencyRed,
                foregroundColor: Colors.white,
              ),
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final location = locationController.text.trim().isNotEmpty
                          ? locationController.text.trim()
                          : 'BAUST Medical Center';
                      setDialogState(() => isSubmitting = true);

                      try {
                        if (Firebase.apps.isNotEmpty) {
                          final requesterUid =
                              FirebaseAuth.instance.currentUser?.uid ??
                              authUser?.uid ??
                              '';
                          if (requesterUid.isEmpty) {
                            throw StateError('Please sign in first to dispatch a blood request.');
                          }
                          final docRef = FirebaseFirestore.instance
                              .collection('blood_requests')
                              .doc();
                          await docRef.set({
                            'requestId': docRef.id,
                            'requesterUid': requesterUid,
                            'requesterName': authUser?.displayName ?? 'BAUST Member',
                            'requesterRole': authUser?.role ?? 'student',
                            'targetDonorUid': donor.id,
                            'targetDonorName': donor.displayName,
                            'bloodGroup': donor.bloodGroup,
                            'hospitalLocation': location,
                            'urgency': selectedUrgency,
                            if (noteController.text.trim().isNotEmpty)
                              'note': noteController.text.trim(),
                            'status': 'OPEN',
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                        }

                        if (ctx.mounted) Navigator.pop(ctx);
                        messenger.showSnackBar(
                          SnackBar(
                            backgroundColor: BaustColors.successGreen,
                            content: Text(
                              'Emergency blood request recorded and sent to ${donor.displayName} (${donor.bloodGroup}).',
                            ),
                          ),
                        );
                      } catch (e) {
                        if (dialogCtx.mounted) setDialogState(() => isSubmitting = false);
                        messenger.showSnackBar(
                          SnackBar(
                            backgroundColor: BaustColors.emergencyRed,
                            content: Text('Failed to dispatch request: $e'),
                          ),
                        );
                      }
                    },
              child: Text(isSubmitting ? 'SENDING...' : 'SEND SOS REQUEST'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      locationController.dispose();
      noteController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    Stream<QuerySnapshot<Map<String, dynamic>>>? donorStream;
    if (Firebase.apps.isNotEmpty) {
      try {
        donorStream = FirebaseFirestore.instance
            .collection('blood_donors')
            .where('isAvailable', isEqualTo: true)
            .limit(100)
            .snapshots();
      } catch (_) {
        donorStream = null;
      }
    }

    return Scaffold(
      backgroundColor: BaustColors.surfaceBg,
      appBar: widget.showAppBar
          ? AppBar(
              title: const Text('Blood Donor Directory — BAUST'),
            )
          : null,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: donorStream,
        builder: (context, snapshot) {
          final List<BloodDonorRecord> allDonors = [];

          if (snapshot.hasData && snapshot.data != null) {
            for (final doc in snapshot.data!.docs) {
              allDonors.add(BloodDonorRecord.fromFirestore(doc.id, doc.data()));
            }
          }

          // Search and filter
          final query = _searchController.text.trim().toLowerCase();
          final displayedDonors = allDonors.where((donor) {
            final matchesGroup = _selectedBloodGroup == 'All' ||
                donor.bloodGroup.toUpperCase() == _selectedBloodGroup.toUpperCase();

            final matchesQuery = query.isEmpty ||
                donor.displayName.toLowerCase().contains(query) ||
                donor.hall.toLowerCase().contains(query) ||
                donor.department.toLowerCase().contains(query);

            return matchesGroup && matchesQuery;
          }).toList();

          final rareCount = allDonors.where((d) => d.bloodGroup.contains('-')).length;

          return Column(
            children: [
              // Header Overview Card
              Container(
                color: BaustColors.primaryArmyGreen,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.volunteer_activism,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Blood Donor Directory',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Self-reported blood groups - confirm before transfusion',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.shield, color: Colors.white, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                '${allDonors.length} Active',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Search input
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search by volunteer name, dept, or hall...',
                          hintStyle: const TextStyle(fontSize: 13, color: BaustColors.textMuted),
                          prefixIcon: const Icon(Icons.search, color: BaustColors.primaryArmyGreen),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Blood Group Filter Chips
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: _bloodGroups.map((group) {
                      final isSelected = _selectedBloodGroup == group;
                      final isNegative = group.contains('-');

                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: isSelected,
                          showCheckmark: false,
                          label: Text(
                            group,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isSelected
                                  ? Colors.white
                                  : (isNegative ? BaustColors.emergencyRed : BaustColors.textDark),
                            ),
                          ),
                          backgroundColor: isNegative ? Colors.red.shade50 : const Color(0xFFF1F5F9),
                          selectedColor: isNegative ? BaustColors.emergencyRed : BaustColors.primaryArmyGreen,
                          side: BorderSide(
                            color: isSelected
                                ? Colors.transparent
                                : (isNegative ? Colors.red.shade200 : Colors.grey.shade300),
                          ),
                          onSelected: (selected) {
                            setState(() {
                              _selectedBloodGroup = group;
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // Filter Summary Banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.security, size: 15, color: BaustColors.successGreen),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Minimal registry ($rareCount rare Rh-negative). Medical records private.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      '${displayedDonors.length} found',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: BaustColors.primaryArmyGreen,
                      ),
                    ),
                  ],
                ),
              ),

              // Incoming Urgent Blood Requests addressed to signed-in donor
              if (Firebase.apps.isNotEmpty &&
                  (ref.watch(authControllerProvider).userProfile?.uid ?? '').isNotEmpty)
                _buildIncomingRequestsBanner(
                  ref.watch(authControllerProvider).userProfile!.uid,
                ),

              // Donors List
              Expanded(
                child: snapshot.hasError
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Unable to load blood donors: ${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: BaustColors.emergencyRed, fontSize: 13),
                          ),
                        ),
                      )
                    : (snapshot.connectionState == ConnectionState.waiting &&
                            !snapshot.hasData &&
                            donorStream != null)
                        ? const Center(child: CircularProgressIndicator())
                        : displayedDonors.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.bloodtype_outlined,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                allDonors.isEmpty
                                    ? 'No active donors registered yet'
                                    : 'No donors found for "$_selectedBloodGroup"',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: BaustColors.textDark,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Students who volunteer in their Profile Settings appear here with protected privacy.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: BaustColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: displayedDonors.length,
                        itemBuilder: (context, index) {
                          final donor = displayedDonors[index];
                          final isRare = donor.bloodGroup.contains('-');
                          final hasPhone = donor.phone != null && donor.phone!.trim().isNotEmpty;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            elevation: 1,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: isRare ? Colors.red.shade200 : Colors.grey.shade200,
                                width: isRare ? 1.5 : 1.0,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Blood Group Avatar
                                      Container(
                                        width: 54,
                                        height: 54,
                                        decoration: BoxDecoration(
                                          color: isRare ? Colors.red.shade700 : BaustColors.emergencyRed,
                                          borderRadius: BorderRadius.circular(12),
                                          boxShadow: [
                                            BoxShadow(
                                              color: BaustColors.emergencyRed.withValues(alpha: 0.25),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: Text(
                                            donor.bloodGroup,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),

                                      // Donor Details
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    donor.displayName,
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 15,
                                                      color: BaustColors.textDark,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: donor.bloodGroupVerified
                                                        ? Colors.green.shade50
                                                        : Colors.amber.shade50,
                                                    borderRadius: BorderRadius.circular(4),
                                                    border: Border.all(
                                                      color: donor.bloodGroupVerified
                                                          ? Colors.green.shade400
                                                          : Colors.amber.shade400,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    donor.bloodGroupVerified ? 'Verified' : 'Unverified',
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.bold,
                                                      color: donor.bloodGroupVerified
                                                          ? BaustColors.successGreen
                                                          : Colors.amber.shade900,
                                                    ),
                                                  ),
                                                ),
                                                if (isRare) ...[
                                                  const SizedBox(width: 4),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                        horizontal: 6, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: Colors.red.shade50,
                                                      borderRadius: BorderRadius.circular(4),
                                                      border: Border.all(color: Colors.red.shade300),
                                                    ),
                                                    child: const Text(
                                                      'RARE RH-',
                                                      style: TextStyle(
                                                        fontSize: 9,
                                                        fontWeight: FontWeight.bold,
                                                        color: BaustColors.emergencyRed,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              donor.department,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: BaustColors.textMuted,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.apartment,
                                                  size: 13,
                                                  color: BaustColors.primaryArmyGreen,
                                                ),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    donor.hall,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w500,
                                                      color: BaustColors.textDark,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 12),
                                  const Divider(height: 1),
                                  const SizedBox(height: 10),

                                  // Action Row (wraps gracefully on narrow 360px screens)
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            hasPhone ? Icons.phone : Icons.phone_disabled,
                                            size: 13,
                                            color: hasPhone ? BaustColors.successGreen : Colors.grey,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            hasPhone ? 'Contact available' : 'Phone hidden',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: hasPhone ? BaustColors.successGreen : Colors.grey.shade600,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              side: BorderSide(
                                                color: hasPhone ? BaustColors.primaryArmyGreen : Colors.grey.shade400,
                                              ),
                                              foregroundColor:
                                                  hasPhone ? BaustColors.primaryArmyGreen : Colors.grey.shade700,
                                            ),
                                            icon: Icon(hasPhone ? Icons.call : Icons.info_outline, size: 14),
                                            label: Text(hasPhone ? 'Contact' : 'Details', style: const TextStyle(fontSize: 12)),
                                            onPressed: () => _callDonor(donor),
                                          ),
                                          const SizedBox(width: 8),
                                          ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              backgroundColor: BaustColors.emergencyRed,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            ),
                                            icon: const Icon(Icons.emergency_outlined, size: 14),
                                            label: const Text('SOS Request', style: TextStyle(fontSize: 12)),
                                            onPressed: () => _sendEmergencyRequest(donor),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildIncomingRequestsBanner(String donorUid) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('blood_requests')
          .where('targetDonorUid', isEqualTo: donorUid)
          .limit(10)
          .snapshots(),
      builder: (context, reqSnap) {
        final docs = (reqSnap.data?.docs ?? const [])
            .where((d) => (d.data()['status'] ?? '') == 'OPEN')
            .toList();
        if (docs.isEmpty) return const SizedBox.shrink();

        final messenger = ScaffoldMessenger.of(context);
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: BaustColors.emergencyRed),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.notifications_active, color: BaustColors.emergencyRed, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'URGENT BLOOD REQUESTS FOR YOU (${docs.length})',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: BaustColors.emergencyRed,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final doc in docs.take(2))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${doc.data()['urgency']} • ${doc.data()['bloodGroup']} needed at ${doc.data()['hospitalLocation']} (by ${doc.data()['requesterName']})',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: BaustColors.emergencyRed,
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        ),
                        onPressed: () async {
                          try {
                            await doc.reference.update({
                              'status': 'ACKNOWLEDGED',
                              'respondedAt': FieldValue.serverTimestamp(),
                            });
                            messenger.showSnackBar(
                              const SnackBar(
                                backgroundColor: BaustColors.successGreen,
                                content: Text('Response sent! Please report to the requester location.'),
                              ),
                            );
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(
                                backgroundColor: BaustColors.emergencyRed,
                                content: Text('Unable to respond: $e'),
                              ),
                            );
                          }
                        },
                        child: const Text('Respond', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
