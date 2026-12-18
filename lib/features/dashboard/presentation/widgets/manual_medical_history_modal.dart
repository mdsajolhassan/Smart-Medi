import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/baust_constants.dart';
import '../../../auth_rbac/presentation/controllers/auth_controller.dart';

/// Shows the bottom sheet / dialog for entering or updating medical history manually
Future<bool?> showManualMedicalHistoryModal({
  required BuildContext context,
  required WidgetRef ref,
  required UserProfile user,
  Map<String, dynamic>? currentData,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ManualMedicalHistorySheet(
      ref: ref,
      user: user,
      currentData: currentData,
    ),
  );
}

class _ManualMedicalHistorySheet extends StatefulWidget {
  final WidgetRef ref;
  final UserProfile user;
  final Map<String, dynamic>? currentData;

  const _ManualMedicalHistorySheet({
    required this.ref,
    required this.user,
    this.currentData,
  });

  @override
  State<_ManualMedicalHistorySheet> createState() => _ManualMedicalHistorySheetState();
}

class _ManualMedicalHistorySheetState extends State<_ManualMedicalHistorySheet> {
  final _formKey = GlobalKey<FormState>();
  late String _selectedBloodGroup;
  late final TextEditingController _allergiesController;
  late final TextEditingController _conditionsController;
  late final TextEditingController _medicationsController;
  bool _isSaving = false;

  static const List<String> _bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
    'Unknown',
  ];

  @override
  void initState() {
    super.initState();
    final currentBg = widget.currentData?['bloodGroup']?.toString().trim() ??
        widget.user.bloodGroup?.trim() ??
        'Unknown';
    _selectedBloodGroup = _bloodGroups.contains(currentBg) ? currentBg : 'Unknown';

    final initialAllergies = widget.currentData?['knownAllergies'];
    String allergiesText = '';
    if (initialAllergies is List) {
      allergiesText = initialAllergies.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).join(', ');
    }
    _allergiesController = TextEditingController(text: allergiesText);

    final initialConditions = widget.currentData?['historicalProblems'];
    String conditionsText = '';
    if (initialConditions is List) {
      conditionsText = initialConditions.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).join(', ');
    }
    _conditionsController = TextEditingController(text: conditionsText);

    final initialMedications = widget.currentData?['activeIssues'];
    String medicationsText = '';
    if (initialMedications is List) {
      medicationsText = initialMedications.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).join(', ');
    }
    _medicationsController = TextEditingController(text: medicationsText);
  }

  @override
  void dispose() {
    _allergiesController.dispose();
    _conditionsController.dispose();
    _medicationsController.dispose();
    super.dispose();
  }

  List<String> _parseCsv(String input) {
    return input
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  }

  Future<void> _handleSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final allergies = _parseCsv(_allergiesController.text);
      final conditions = _parseCsv(_conditionsController.text);
      final medications = _parseCsv(_medicationsController.text);

      await widget.ref.read(authControllerProvider.notifier).saveManualMedicalHistory(
            bloodGroup: _selectedBloodGroup,
            knownAllergies: allergies,
            chronicConditions: conditions,
            currentMedications: medications,
          );

      if (!mounted) return;
      Navigator.of(context).pop(true);

      messenger.showSnackBar(
        const SnackBar(
          backgroundColor: BaustColors.successGreen,
          content: Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white),
              SizedBox(width: 8),
              Expanded(
                child: Text('Medical history saved successfully (Self-reported, unverified).'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: BaustColors.emergencyRed,
          content: Text('Failed to save medical history: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: BaustColors.primaryArmyGreen.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.edit_note_rounded, color: BaustColors.primaryArmyGreen, size: 24),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Manual Medical History Entry',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: BaustColors.textDark),
                            ),
                            Text(
                              'Enter your clinical profile directly without document upload',
                              style: TextStyle(fontSize: 11, color: BaustColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Regulatory / Verification Notice Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 18, color: Colors.amber.shade900),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Self-Reported Entry: Entries saved here will be marked as "Self-reported, unverified" until verified by a BAUST Medical Officer. Drug allergies entered here directly inform doctor prescription safety warnings.',
                            style: TextStyle(fontSize: 11, height: 1.35, color: Colors.amber.shade900),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Blood Group Dropdown
                  DropdownButtonFormField<String>(
                    initialValue: _selectedBloodGroup,
                    decoration: InputDecoration(
                      labelText: 'Blood Group (রক্তের গ্রুপ) *',
                      prefixIcon: const Icon(Icons.bloodtype_outlined, color: BaustColors.emergencyRed),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: _bloodGroups
                        .map(
                          (bg) => DropdownMenuItem(
                            value: bg,
                            child: Text(
                              bg == 'Unknown' ? 'Unknown / Pending Test' : bg,
                              style: TextStyle(
                                fontWeight: bg == 'Unknown' ? FontWeight.normal : FontWeight.bold,
                                color: bg == 'Unknown' ? Colors.grey.shade700 : BaustColors.textDark,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedBloodGroup = val);
                      }
                    },
                  ),

                  const SizedBox(height: 14),

                  // Known Allergies
                  TextFormField(
                    controller: _allergiesController,
                    decoration: InputDecoration(
                      labelText: 'Known Drug & Food Allergies',
                      hintText: 'e.g. Penicillin, Sulfa, Peanuts, Aspirin',
                      helperText: 'Separate multiple allergens with commas. Used for cross-allergy checks.',
                      helperMaxLines: 2,
                      prefixIcon: const Icon(Icons.warning_amber_rounded, color: BaustColors.emergencyRed),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Chronic Conditions
                  TextFormField(
                    controller: _conditionsController,
                    decoration: InputDecoration(
                      labelText: 'Chronic Conditions & Diagnoses',
                      hintText: 'e.g. Asthma, Hypertension, Diabetes, Migraine',
                      helperText: 'Separate conditions with commas.',
                      prefixIcon: Icon(Icons.healing_outlined, color: Colors.blue.shade700),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Active Medications
                  TextFormField(
                    controller: _medicationsController,
                    decoration: InputDecoration(
                      labelText: 'Current Regular Medications',
                      hintText: 'e.g. Salbutamol Inhaler, Omeprazole 20mg, Napa',
                      helperText: 'Regular prescription or daily medications separated by commas.',
                      prefixIcon: const Icon(Icons.medication_outlined, color: BaustColors.primaryArmyGreen),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BaustColors.primaryArmyGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        _isSaving ? 'SAVING RECORD...' : 'SAVE MEDICAL HISTORY',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      onPressed: _isSaving ? null : _handleSave,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
