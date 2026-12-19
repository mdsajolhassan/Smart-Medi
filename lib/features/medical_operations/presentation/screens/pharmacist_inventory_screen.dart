import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../../../core/constants/baust_constants.dart';
import '../../../../core/utils/date_format_utils.dart';
import '../../../../core/widgets/modal_controller_scope.dart';
import '../../../../core/widgets/smart_medi_drawer.dart';
import '../../../auth_rbac/presentation/controllers/auth_controller.dart';
import '../../data/models/prescription_model.dart';
import 'doctor_dashboard_screen.dart';
import 'patient_checkin_log_screen.dart';

class PharmacistInventoryScreen extends ConsumerStatefulWidget {
  final bool showAppBar;
  final List<PrescriptionModel>? prescriptionsOverride;
  const PharmacistInventoryScreen({
    super.key,
    this.showAppBar = true,
    this.prescriptionsOverride,
  });

  static Future<void> showAddMedicineDialog(
    BuildContext context, {
    void Function(Map<String, dynamic> newMedicine)? onAdded,
  }) async {
    final formKey = GlobalKey<FormState>();
    final brandController = TextEditingController();
    final genericController = TextEditingController();
    final stockController = TextEditingController(text: '20');
    final thresholdController = TextEditingController(text: '10');
    final rackController = TextEditingController(text: 'Rack A-3 (Dispensary)');
    final unitController = TextEditingController(text: 'Tablets');

    String selectedDosageForm = 'TABLET';
    final dosageOptions = [
      'TABLET',
      'CAPSULE',
      'SYRUP',
      'SACHET',
      'SOLUTION',
      'INJECTION',
      'OINTMENT',
      'EYE/EAR DROP',
      'INHALER',
    ];

    String getDefaultUnitForForm(String form) {
      switch (form) {
        case 'TABLET':
          return 'Tablets';
        case 'CAPSULE':
          return 'Capsules';
        case 'SYRUP':
          return 'Bottles';
        case 'SACHET':
          return 'Sachets';
        case 'SOLUTION':
          return 'Bottles / First Aid';
        case 'INJECTION':
          return 'Vials / Ampoules';
        case 'OINTMENT':
          return 'Tubes';
        case 'EYE/EAR DROP':
          return 'Dropper Bottles';
        case 'INHALER':
          return 'Inhaler Canisters';
        default:
          return 'Units';
      }
    }

    bool isSubmitting = false;
    final messenger = ScaffoldMessenger.of(context);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ModalControllerScope(
        controllers: [
          brandController,
          genericController,
          stockController,
          thresholdController,
          rackController,
          unitController,
        ],
        builder: (modalCtx) => StatefulBuilder(
          builder: (ctx, setModalState) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Container(
                  padding: EdgeInsets.only(
                    top: 20,
                    left: 24,
                    right: 24,
                    bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: SingleChildScrollView(
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: BaustColors.primaryArmyGreen.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.medication_liquid_outlined,
                                  color: BaustColors.primaryArmyGreen,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Add New Medicine',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: BaustColors.textDark,
                                      ),
                                    ),
                                    Text(
                                      'BAUST Medical Center Dispensary Inventory',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: BaustColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.pop(modalCtx),
                              ),
                            ],
                          ),

                          const Divider(height: 24),

                          // Brand Name
                          TextFormField(
                            controller: brandController,
                            decoration: const InputDecoration(
                              labelText: 'Medicine Brand Name & Strength *',
                              hintText: 'e.g. Ace Plus 500mg, Azithromycin 500mg',
                              prefixIcon: Icon(Icons.medication, size: 20),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Please enter brand name and strength.';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 14),

                          // Generic Name
                          TextFormField(
                            controller: genericController,
                            decoration: const InputDecoration(
                              labelText: 'Generic Name / Chemical Composition *',
                              hintText: 'e.g. Paracetamol + Caffeine, Azithromycin',
                              prefixIcon: Icon(Icons.science_outlined, size: 20),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Please enter generic name.';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 14),

                          // Dosage Form & Packaging Unit
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: DropdownButtonFormField<String>(
                                  initialValue: selectedDosageForm,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Dosage Form *',
                                    prefixIcon: Icon(Icons.medical_information_outlined, size: 20),
                                  ),
                                  items: dosageOptions.map((form) {
                                    return DropdownMenuItem(
                                      value: form,
                                      child: Text(form, style: const TextStyle(fontSize: 13)),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setModalState(() {
                                        selectedDosageForm = val;
                                        unitController.text = getDefaultUnitForForm(val);
                                      });
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: unitController,
                                  decoration: const InputDecoration(
                                    labelText: 'Packaging Unit *',
                                    hintText: 'Tablets, Capsules...',
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) {
                                      return 'Unit required';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // Initial Stock & Threshold
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: stockController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Initial Stock Units *',
                                    hintText: '20',
                                    prefixIcon: Icon(Icons.inventory, size: 20),
                                  ),
                                  validator: (val) {
                                    final parsed = val == null ? null : int.tryParse(val.trim());
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter 0 or more';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: thresholdController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Low Stock Alert Threshold *',
                                    hintText: '10',
                                    prefixIcon: Icon(Icons.warning_amber_outlined, size: 20),
                                  ),
                                  validator: (val) {
                                    final parsed = val == null ? null : int.tryParse(val.trim());
                                    if (parsed == null || parsed <= 0) {
                                      return 'Enter > 0';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // Shelf Location / Rack
                          TextFormField(
                            controller: rackController,
                            decoration: const InputDecoration(
                              labelText: 'Dispensary Shelf / Rack Location',
                              hintText: 'e.g. Rack A-3 (Analgesics)',
                              prefixIcon: Icon(Icons.shelves, size: 20),
                            ),
                          ),

                          const SizedBox(height: 22),

                          // Save Button
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: BaustColors.primaryArmyGreen,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : const Icon(Icons.add_task),
                            label: Text(
                              isSubmitting ? 'SAVING MEDICINE...' : 'ADD TO DISPENSARY INVENTORY',
                              style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.8),
                            ),
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    if (formKey.currentState?.validate() ?? false) {
                                      setModalState(() => isSubmitting = true);
                                      final brand = brandController.text.trim();
                                      final generic = genericController.text.trim();
                                      final stock = int.tryParse(stockController.text.trim()) ?? 20;
                                      final threshold = int.tryParse(thresholdController.text.trim()) ?? 10;
                                      final rack = rackController.text.trim().isNotEmpty
                                          ? rackController.text.trim()
                                          : 'Dispensary Shelf';
                                      final unit = unitController.text.trim().isNotEmpty
                                          ? unitController.text.trim()
                                          : getDefaultUnitForForm(selectedDosageForm);

                                      final medId = 'med_${DateTime.now().millisecondsSinceEpoch}';
                                      final newMed = {
                                        'id': medId,
                                        'brandName': brand,
                                        'genericName': generic,
                                        'dosageForm': selectedDosageForm,
                                        'unit': unit,
                                        'stockUnits': stock,
                                        'threshold': threshold,
                                        'rack': rack,
                                        'createdAt': FieldValue.serverTimestamp(),
                                        'updatedAt': FieldValue.serverTimestamp(),
                                      };

                                      if (Firebase.apps.isNotEmpty) {
                                        try {
                                          await FirebaseFirestore.instance
                                              .collection(FirestoreCollections.inventory)
                                              .doc(medId)
                                              .set(newMed);
                                        } catch (e) {
                                          if (modalCtx.mounted) {
                                            setModalState(() => isSubmitting = false);
                                          }
                                          messenger.showSnackBar(
                                            SnackBar(
                                              backgroundColor: BaustColors.emergencyRed,
                                              content: Text('Failed to save medicine: $e'),
                                            ),
                                          );
                                          return;
                                        }
                                      }

                                      onAdded?.call(newMed);

                                      if (modalCtx.mounted) {
                                        Navigator.pop(modalCtx);
                                      }
                                      messenger.showSnackBar(
                                        SnackBar(
                                          backgroundColor: BaustColors.successGreen,
                                          content: Row(
                                            children: [
                                              const Icon(Icons.check_circle, color: Colors.white),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'Medicine "$brand" added to pharmacy inventory successfully!',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }
                                  },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  ConsumerState<PharmacistInventoryScreen> createState() => _PharmacistInventoryScreenState();
}

class _PharmacistInventoryScreenState extends ConsumerState<PharmacistInventoryScreen> {
  // Starter reference list used only in offline/widget-test mode or when explicitly seeded
  static final List<Map<String, dynamic>> _starterMedicines = [
    {
      'id': 'med_001',
      'brandName': 'Napa 500mg',
      'genericName': 'Paracetamol',
      'dosageForm': 'TABLET',
      'unit': 'Tablets',
      'stockUnits': 20,
      'threshold': 10,
      'rack': 'Rack A-1 (Analgesics)',
    },
    {
      'id': 'med_002',
      'brandName': 'Seclo 20mg',
      'genericName': 'Omeprazole',
      'dosageForm': 'CAPSULE',
      'unit': 'Capsules',
      'stockUnits': 20,
      'threshold': 10,
      'rack': 'Rack B-1 (Gastric / PPI)',
    },
    {
      'id': 'med_003',
      'brandName': 'Metronidazole 400mg',
      'genericName': 'Metronidazole',
      'dosageForm': 'TABLET',
      'unit': 'Tablets',
      'stockUnits': 20,
      'threshold': 10,
      'rack': 'Rack A-2 (Antimicrobial)',
    },
    {
      'id': 'med_004',
      'brandName': 'Orsaline-N / SMC ORS',
      'genericName': 'Oral Rehydration Salts',
      'dosageForm': 'SACHET',
      'unit': 'Sachets',
      'stockUnits': 20,
      'threshold': 10,
      'rack': 'Rack C-1 (Electrolytes)',
    },
    {
      'id': 'med_005',
      'brandName': 'Povidone Iodine 10%',
      'genericName': 'Povidone Iodine Antiseptic Solution',
      'dosageForm': 'SOLUTION',
      'unit': 'Bottles / First Aid',
      'stockUnits': 20,
      'threshold': 5,
      'rack': 'First-Aid Rack (Dressing)',
    },
  ];

  final List<Map<String, dynamic>> _inventory = [];
  final List<PrescriptionModel> _prescriptions = [];

  // Dynamic stock multiplier control (Default: 1x, Options: 1x, 2x, 5x, 10x, 20x)
  int _selectedMultiplier = 1;
  final List<int> _multiplierOptions = [1, 2, 5, 10, 20];

  int _activeSectionIndex = 0; // 0 = Dispensary Stock, 1 = Rx Dispense Queue
  String _rxStatusFilter = 'PENDING';
  int _dispensedTodayCount = 0;
  String _searchQuery = '';
  bool _filterLowStockOnly = false;
  bool _isLoading = false;
  bool _isLoadingRx = false;
  String? _streamError;
  String? _rxStreamError;
  StreamSubscription<QuerySnapshot>? _inventorySubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _rxSubscription;

  @override
  void initState() {
    super.initState();
    if (widget.prescriptionsOverride != null) {
      _prescriptions.addAll(widget.prescriptionsOverride!);
    }
    if (Firebase.apps.isEmpty) {
      // Offline / widget-test fallback keeps starter medicines available
      _inventory.addAll(_starterMedicines.map((m) => Map<String, dynamic>.from(m)));
    } else {
      _isLoading = true;
      _listenToInventory();
      if (widget.prescriptionsOverride == null) {
        _isLoadingRx = true;
        _listenToPrescriptions();
      }
    }
  }

  @override
  void dispose() {
    _inventorySubscription?.cancel();
    _rxSubscription?.cancel();
    super.dispose();
  }

  void _listenToPrescriptions() {
    try {
      _rxSubscription = FirebaseFirestore.instance
          .collection('prescriptions')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots()
          .listen(
        (snapshot) {
          if (!mounted) return;
          final synced = snapshot.docs
              .map((doc) => PrescriptionModel.fromSnapshot(doc))
              .toList();
          setState(() {
            _isLoadingRx = false;
            _rxStreamError = null;
            _prescriptions
              ..clear()
              ..addAll(synced);
          });
        },
        onError: (e) {
          if (!mounted) return;
          setState(() {
            _isLoadingRx = false;
            _rxStreamError = 'Unable to sync prescription dispense queue: $e';
          });
        },
      );
    } catch (e) {
      _isLoadingRx = false;
      _rxStreamError = 'Unable to initialize prescription stream: $e';
    }
  }

  static String _normalizeDrugToken(String raw) {
    var clean = raw.toLowerCase().trim();
    clean = clean.replaceFirst(
      RegExp(r'^(tab\.?|cap\.?|syp\.?|inj\.?|drop\.?|oint\.?|inhaler)\s+'),
      '',
    );
    clean = clean.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    return clean.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  Map<String, dynamic>? _findMatchingInventoryItem(String prescribedName) {
    final normRx = _normalizeDrugToken(prescribedName);
    if (normRx.isEmpty) return null;
    final firstWord = normRx.split(' ').first;
    for (final item in _inventory) {
      final brand = _normalizeDrugToken((item['brandName'] ?? '').toString());
      final generic = _normalizeDrugToken((item['genericName'] ?? '').toString());
      if (brand.isNotEmpty &&
          (brand.contains(normRx) ||
              normRx.contains(brand) ||
              (firstWord.length >= 3 && brand.startsWith(firstWord)))) {
        return item;
      }
      if (generic.isNotEmpty &&
          (generic.contains(normRx) ||
              normRx.contains(generic) ||
              (firstWord.length >= 3 && generic.contains(firstWord)))) {
        return item;
      }
    }
    return null;
  }

  Future<void> _openDispensePrescriptionSheet(PrescriptionModel rx) async {
    final currentUser = ref.read(authControllerProvider).userProfile;
    final messenger = ScaffoldMessenger.of(context);

    // Prepare mutable per-item allocation list
    final allocations = rx.items.map((item) {
      final matched = _findMatchingInventoryItem(item.name);
      return <String, dynamic>{
        'rxName': item.name,
        'dose': item.dose,
        'frequency': item.frequency,
        'duration': item.duration,
        'inventoryId': matched?['id']?.toString(),
        'inventoryBrand': matched?['brandName']?.toString(),
        'availableStock': matched?['stockUnits'] as int? ?? 0,
        'deduct': matched != null && (matched['stockUnits'] as int? ?? 0) > 0,
        'qty': 1,
      };
    }).toList();

    bool isDispensing = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Container(
                padding: EdgeInsets.only(
                  top: 20,
                  left: 20,
                  right: 20,
                  bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 24,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: BaustColors.primaryArmyGreen.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.assignment_turned_in_outlined,
                              color: BaustColors.primaryArmyGreen,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Dispense Rx — ${rx.studentName}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: BaustColors.textDark,
                                  ),
                                ),
                                Text(
                                  'ID: ${rx.studentId} • ${rx.diagnosis}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: BaustColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(modalCtx),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      const Text(
                        'MATCHED DISPENSARY ITEMS TO DEDUCT',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: BaustColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final alloc in allocations)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: alloc['inventoryId'] != null
                                  ? BaustColors.primaryArmyGreen.withValues(alpha: 0.35)
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${alloc['rxName']} (${alloc['dose']} • ${alloc['frequency']} • ${alloc['duration']})',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if (alloc['inventoryId'] == null)
                                const Text(
                                  'No matching SKU in campus dispensary inventory (Patient external purchase)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: BaustColors.textMuted,
                                    fontStyle: FontStyle.italic,
                                  ),
                                )
                              else
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  alignment: WrapAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Checkbox(
                                          value: alloc['deduct'] == true,
                                          activeColor: BaustColors.primaryArmyGreen,
                                          onChanged: (alloc['availableStock'] as int) > 0
                                              ? (v) => setModalState(() => alloc['deduct'] = v ?? false)
                                              : null,
                                        ),
                                        Text(
                                          '${alloc['inventoryBrand']} (${alloc['availableStock']} avail.)',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: (alloc['availableStock'] as int) > 0
                                                ? BaustColors.primaryNavy
                                                : BaustColors.emergencyRed,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (alloc['deduct'] == true)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            icon: const Icon(Icons.remove_circle_outline, size: 20),
                                            onPressed: (alloc['qty'] as int) > 1
                                                ? () => setModalState(() => alloc['qty'] = (alloc['qty'] as int) - 1)
                                                : null,
                                          ),
                                          Text(
                                            '${alloc['qty']} units',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            icon: const Icon(Icons.add_circle_outline, size: 20),
                                            onPressed: (alloc['qty'] as int) < (alloc['availableStock'] as int)
                                                ? () => setModalState(() => alloc['qty'] = (alloc['qty'] as int) + 1)
                                                : null,
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: BaustColors.primaryArmyGreen,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: isDispensing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Icon(Icons.check_circle_outline),
                        label: Text(
                          isDispensing ? 'DISPENSING...' : 'CONFIRM DISPENSE & UPDATE STOCK',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: isDispensing
                            ? null
                            : () async {
                                setModalState(() => isDispensing = true);
                                final pharmacistUid = (Firebase.apps.isNotEmpty
                                        ? FirebaseAuth.instance.currentUser?.uid
                                        : null) ??
                                    currentUser?.uid ??
                                    'pharmacist_uid';
                                final pharmacistName = currentUser?.displayName ?? 'Dispensary Pharmacist';

                                final selectedDeductions = allocations
                                    .where((a) => a['deduct'] == true && a['inventoryId'] != null)
                                    .toList();
                                final int totalUnits = selectedDeductions.fold<int>(
                                  0,
                                  (acc, a) => acc + (a['qty'] as int),
                                );
                                final dispensedSummary = selectedDeductions
                                    .map((a) => <String, dynamic>{
                                          'inventoryId': a['inventoryId'],
                                          'brandName': a['inventoryBrand'],
                                          'quantity': a['qty'],
                                        })
                                    .toList();

                                try {
                                  if (Firebase.apps.isNotEmpty && widget.prescriptionsOverride == null) {
                                    final db = FirebaseFirestore.instance;
                                    await db.runTransaction((txn) async {
                                      // Perform all transaction reads before any writes
                                      final rxRef = db.collection('prescriptions').doc(rx.id);
                                      final rxSnap = await txn.get(rxRef);
                                      if (!rxSnap.exists || rxSnap.data() == null) {
                                        throw StateError('Prescription record not found.');
                                      }
                                      final status = (rxSnap.data()!['dispenseStatus'] ?? 'PENDING').toString();
                                      if (status.toUpperCase() == 'DISPENSED') {
                                        throw StateError('This prescription has already been dispensed.');
                                      }

                                      final invSnaps = <Map<String, dynamic>>[];
                                      for (final d in selectedDeductions) {
                                        final invRef = db
                                            .collection(FirestoreCollections.inventory)
                                            .doc(d['inventoryId'] as String);
                                        final snap = await txn.get(invRef);
                                        if (!snap.exists || snap.data() == null) {
                                          throw StateError('${d['inventoryBrand']} no longer exists in inventory.');
                                        }
                                        final current = (snap.data()!['stockUnits'] as num?)?.toInt() ?? 0;
                                        final qty = d['qty'] as int;
                                        if (qty > current) {
                                          throw StateError(
                                            'Insufficient stock for ${d['inventoryBrand']}: $current available, $qty requested.',
                                          );
                                        }
                                        invSnaps.add({'ref': invRef, 'next': current - qty});
                                      }

                                      // Now apply all writes atomically
                                      for (final inv in invSnaps) {
                                        txn.update(inv['ref'] as DocumentReference<Map<String, dynamic>>, {
                                          'stockUnits': inv['next'],
                                          'updatedAt': FieldValue.serverTimestamp(),
                                        });
                                      }
                                      txn.update(rxRef, {
                                        'dispenseStatus': 'DISPENSED',
                                        'dispensedAt': FieldValue.serverTimestamp(),
                                        'dispensedByUid': pharmacistUid,
                                        'dispensedByName': pharmacistName,
                                        'dispensedItems': dispensedSummary,
                                      });
                                    });
                                  } else {
                                    // Offline / unit test update
                                    if (mounted) {
                                      setState(() {
                                        for (final d in selectedDeductions) {
                                          final idx = _inventory.indexWhere((i) => i['id'] == d['inventoryId']);
                                          if (idx != -1) {
                                            final cur = _inventory[idx]['stockUnits'] as int;
                                            _inventory[idx]['stockUnits'] = (cur - (d['qty'] as int)).clamp(0, 1000000);
                                          }
                                        }
                                        final rxIdx = _prescriptions.indexWhere((p) => p.id == rx.id);
                                        if (rxIdx != -1) {
                                          _prescriptions[rxIdx] = PrescriptionModel(
                                            id: rx.id,
                                            studentUid: rx.studentUid,
                                            studentId: rx.studentId,
                                            studentName: rx.studentName,
                                            doctorUid: rx.doctorUid,
                                            doctorName: rx.doctorName,
                                            doctorDesignation: rx.doctorDesignation,
                                            diagnosis: rx.diagnosis,
                                            items: rx.items,
                                            advice: rx.advice,
                                            followUpDate: rx.followUpDate,
                                            source: rx.source,
                                            dispenseStatus: 'DISPENSED',
                                            dispensedAt: DateTime.now(),
                                            dispensedByUid: pharmacistUid,
                                            dispensedByName: pharmacistName,
                                            createdAt: rx.createdAt,
                                          );
                                        }
                                      });
                                    }
                                  }

                                  if (mounted) {
                                    setState(() => _dispensedTodayCount += totalUnits);
                                  }
                                  if (modalCtx.mounted) Navigator.pop(modalCtx);

                                  messenger.showSnackBar(
                                    SnackBar(
                                      backgroundColor: BaustColors.successGreen,
                                      content: Text(
                                        totalUnits > 0
                                            ? 'Dispensed $totalUnits unit(s) for ${rx.studentName} & marked Rx DISPENSED.'
                                            : 'Prescription marked DISPENSED for ${rx.studentName}.',
                                      ),
                                    ),
                                  );
                                } catch (e) {
                                  if (modalCtx.mounted) setModalState(() => isDispensing = false);
                                  messenger.showSnackBar(
                                    SnackBar(
                                      backgroundColor: BaustColors.emergencyRed,
                                      content: Text('Dispense failed: $e'),
                                    ),
                                  );
                                }
                              },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _listenToInventory() {
    try {
      _inventorySubscription = FirebaseFirestore.instance
          .collection(FirestoreCollections.inventory)
          .limit(100)
          .snapshots()
          .listen(
        (snapshot) {
          if (!mounted) return;
          final synced = snapshot.docs.map((doc) {
            final data = doc.data();
            return <String, dynamic>{
              'id': doc.id,
              'brandName': data['brandName'] ?? 'Custom Medicine',
              'genericName': data['genericName'] ?? 'General Compound',
              'dosageForm': data['dosageForm'] ?? 'TABLET',
              'unit': data['unit'] ?? 'Units',
              'stockUnits': (data['stockUnits'] is num)
                  ? (data['stockUnits'] as num).toInt()
                  : 0,
              'threshold': (data['threshold'] is num)
                  ? (data['threshold'] as num).toInt()
                  : 10,
              'rack': data['rack'] ?? 'Dispensary Shelf',
            };
          }).toList();
          setState(() {
            _isLoading = false;
            _streamError = null;
            _inventory
              ..clear()
              ..addAll(synced);
          });
        },
        onError: (e) {
          if (!mounted) return;
          setState(() {
            _isLoading = false;
            _streamError = 'Unable to sync pharmacy inventory: $e';
          });
        },
      );
    } catch (e) {
      _isLoading = false;
      _streamError = 'Unable to initialize inventory stream: $e';
    }
  }

  void _showAddMedicineDialog() {
    PharmacistInventoryScreen.showAddMedicineDialog(
      context,
      onAdded: (newMed) {
        if (!mounted) return;
        setState(() {
          final idx = _inventory.indexWhere((m) => m['id'] == newMed['id']);
          if (idx == -1) {
            _inventory.insert(0, newMed);
          }
        });
      },
    );
  }

  Future<void> _dispenseMedicine(int index) async {
    if (index < 0 || index >= _inventory.length) return;
    final item = _inventory[index];
    final currentStock = item['stockUnits'] as int;
    final messenger = ScaffoldMessenger.of(context);

    if (currentStock <= 0) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: BaustColors.emergencyRed,
          content: Text('${item['brandName']} is out of stock! Cannot dispense.'),
        ),
      );
      return;
    }

    final decrement = _selectedMultiplier;
    final actualDeduction = currentStock >= decrement ? decrement : currentStock;
    final newStock = currentStock - actualDeduction;

    setState(() {
      item['stockUnits'] = newStock;
      _dispensedTodayCount += actualDeduction;
    });

    if (Firebase.apps.isNotEmpty) {
      try {
        final finalStock = await _adjustStockTransaction(
          item['id'] as String,
          delta: -decrement,
        );
        if (mounted) {
          setState(() => item['stockUnits'] = finalStock);
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            item['stockUnits'] = currentStock;
            _dispensedTodayCount =
                (_dispensedTodayCount - actualDeduction).clamp(0, 1000000);
          });
        }
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: BaustColors.emergencyRed,
            content: Text('Failed to update stock: $e'),
          ),
        );
        return;
      }
    }

    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: BaustColors.navyDark,
        content: Text(
          'Dispensed $actualDeduction unit(s) of ${item['brandName']} (${_selectedMultiplier}x). Remaining: ${item['stockUnits']}',
        ),
      ),
    );
  }

  Future<void> _restockMedicine(int index) async {
    if (index < 0 || index >= _inventory.length) return;
    final item = _inventory[index];
    final currentStock = item['stockUnits'] as int;
    final increment = _selectedMultiplier;
    final newStock = currentStock + increment;
    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      item['stockUnits'] = newStock;
    });

    if (Firebase.apps.isNotEmpty) {
      try {
        final finalStock = await _adjustStockTransaction(
          item['id'] as String,
          delta: increment,
        );
        if (mounted) {
          setState(() => item['stockUnits'] = finalStock);
        }
      } catch (e) {
        if (mounted) {
          setState(() => item['stockUnits'] = currentStock);
        }
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: BaustColors.emergencyRed,
            content: Text('Failed to restock medicine: $e'),
          ),
        );
        return;
      }
    }

    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: BaustColors.successGreen,
        content: Text(
          'Restocked +$increment unit(s) of ${item['brandName']} (${_selectedMultiplier}x). Total: ${item['stockUnits']}',
        ),
      ),
    );
  }

  Future<int> _adjustStockTransaction(String itemId, {required int delta}) async {
    final docRef = FirebaseFirestore.instance
        .collection(FirestoreCollections.inventory)
        .doc(itemId);
    return FirebaseFirestore.instance.runTransaction<int>((txn) async {
      final snap = await txn.get(docRef);
      if (!snap.exists || snap.data() == null) {
        throw StateError('Medicine record no longer exists in inventory.');
      }
      final current = (snap.data()!['stockUnits'] as num?)?.toInt() ?? 0;
      if (delta < 0 && current <= 0) {
        throw StateError('Medicine is out of stock.');
      }
      final next = (current + delta).clamp(0, 1000000);
      txn.update(docRef, {
        'stockUnits': next,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _inventory.where((item) {
      final matchesSearch = _searchQuery.isEmpty ||
          (item['brandName'] as String).toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (item['genericName'] as String).toLowerCase().contains(_searchQuery.toLowerCase());

      final isLow = item['stockUnits'] < item['threshold'];
      final matchesLowFilter = !_filterLowStockOnly || isLow;

      return matchesSearch && matchesLowFilter;
    }).toList();

    final totalLowStock =
        _inventory.where((item) => item['stockUnits'] < item['threshold']).length;

    final pendingRxCount = _prescriptions.where((rx) => !rx.isDispensed).length;

    final Widget bodyContent = SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Switcher: Dispensary Stock vs Rx Dispense Queue
            Container(
              padding: const EdgeInsets.all(4),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeSectionIndex = 0),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                        decoration: BoxDecoration(
                          color: _activeSectionIndex == 0
                              ? BaustColors.primaryArmyGreen
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 16,
                              color: _activeSectionIndex == 0 ? Colors.white : BaustColors.textDark,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Dispensary Stock',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _activeSectionIndex == 0 ? Colors.white : BaustColors.textDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeSectionIndex = 1),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                        decoration: BoxDecoration(
                          color: _activeSectionIndex == 1
                              ? BaustColors.primaryNavy
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              size: 16,
                              color: _activeSectionIndex == 1 ? Colors.white : BaustColors.primaryNavy,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Rx Queue ($pendingRxCount)',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _activeSectionIndex == 1 ? Colors.white : BaustColors.primaryNavy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Top Summary Metrics
            Row(
              children: [
                _buildSummaryCard(
                  'Essential SKUs',
                  '${_inventory.length}',
                  BaustColors.primaryNavy,
                  Icons.medication,
                ),
                const SizedBox(width: 10),
                _buildSummaryCard(
                  'Low Stock',
                  '$totalLowStock Items',
                  totalLowStock > 0 ? BaustColors.emergencyRed : Colors.grey,
                  Icons.warning_amber_rounded,
                ),
                const SizedBox(width: 10),
                _buildSummaryCard(
                  'Dispensed Today',
                  '$_dispensedTodayCount Units',
                  BaustColors.successGreen,
                  Icons.outbox,
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Patient Check-in Tracker Banner for Staff
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PatientCheckInLogScreen()),
                );
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BaustColors.primaryArmyGreen.withValues(alpha: 0.3)),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 1)),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: BaustColors.primaryArmyGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.assignment_ind, color: BaustColors.primaryArmyGreen, size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Patient Check-In & Visit Log Tracker',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: BaustColors.textDark),
                          ),
                          Text(
                            'Record and review student visits, arrivals & medicine dispensing logs.',
                            style: TextStyle(fontSize: 11, color: BaustColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 14, color: BaustColors.primaryArmyGreen),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            if (_activeSectionIndex == 1) ...[
              _buildRxQueueSection(),
              const SizedBox(height: 36),
            ] else ...[
              // Multiplier Selector Card (Requirement 1: 1x, 2x, 5x, 10x, 20x)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 2, offset: Offset(0, 1)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: const [
                            Icon(Icons.tune, color: BaustColors.primaryNavy, size: 18),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'STOCK ACTION MULTIPLIER',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                  color: BaustColors.primaryNavy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: BaustColors.primaryNavy.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Step: ±$_selectedMultiplier unit${_selectedMultiplier > 1 ? "s" : ""}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: BaustColors.primaryNavy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: _multiplierOptions.map((mult) {
                      final isSelected = _selectedMultiplier == mult;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            onTap: () => setState(() => _selectedMultiplier = mult),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? BaustColors.primaryNavy
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? BaustColors.primaryNavy
                                      : Colors.grey.shade300,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '${mult}x',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: isSelected ? Colors.white : BaustColors.textDark,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Search & Filter Bar
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Search medicines by brand or generic name...',
                      prefixIcon: const Icon(Icons.search, color: BaustColors.primaryNavy),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Show Low Stock Warnings Only',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Switch(
                        value: _filterLowStockOnly,
                        activeThumbColor: BaustColors.emergencyRed,
                        onChanged: (val) => setState(() => _filterLowStockOnly = val),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Section Header & Add Medicine Action
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DISPENSARY INVENTORY (${filteredList.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: BaustColors.textMuted,
                        ),
                      ),
                      Text(
                        'Multiplier: ${_selectedMultiplier}x active',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: BaustColors.primaryNavy),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BaustColors.primaryArmyGreen,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    'Add Medicine',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  onPressed: _showAddMedicineDialog,
                ),
              ],
            ),

            const SizedBox(height: 10),

            if (_streamError != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: BaustColors.emergencyRed),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _streamError!,
                        style: const TextStyle(fontSize: 12, color: BaustColors.emergencyRed),
                      ),
                    ),
                  ],
                ),
              ),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filteredList.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.inventory_2_outlined, size: 36, color: BaustColors.textMuted),
                    const SizedBox(height: 8),
                    Text(
                      _inventory.isEmpty
                          ? 'No medicines in dispensary inventory yet.'
                          : 'No medicines match your current search or filter.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: BaustColors.textMuted),
                    ),
                  ],
                ),
              )
            else
            // Inventory List
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredList.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = filteredList[index];
                final originalIndex = _inventory.indexOf(item);
                final stock = item['stockUnits'] as int;
                final threshold = item['threshold'] as int;
                final isLow = stock < threshold;

                return Card(
                  elevation: isLow ? 2 : 1,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: isLow ? BaustColors.emergencyRed : Colors.grey.shade200,
                      width: isLow ? 1.5 : 1.0,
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
                            CircleAvatar(
                              backgroundColor: isLow
                                  ? Colors.red.shade50
                                  : BaustColors.primaryNavy.withValues(alpha: 0.1),
                              child: Icon(
                                isLow ? Icons.error_outline : Icons.healing,
                                color: isLow ? BaustColors.emergencyRed : BaustColors.primaryNavy,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['brandName'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    'Generic: ${item['genericName']} • ${item['rack']}',
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isLow ? Colors.red.shade100 : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$stock Units',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: isLow ? BaustColors.emergencyRed : BaustColors.navyDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (isLow) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.warning, size: 14, color: BaustColors.emergencyRed),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'LOW STOCK WARNING (Below threshold of $threshold units)',
                                  style: const TextStyle(
                                    color: BaustColors.emergencyRed,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const Divider(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Form: ${item['dosageForm']} (${item['unit']})',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: BaustColors.textMuted),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Action: Dispense (-) with Multiplier
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: BaustColors.primaryNavy,
                                foregroundColor: Colors.white,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              icon: const Icon(Icons.remove, size: 14),
                              label: Text('-$_selectedMultiplier', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              onPressed: stock > 0 ? () => _dispenseMedicine(originalIndex) : null,
                            ),
                            const SizedBox(width: 8),
                            // Action: Restock (+) with Multiplier
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: BaustColors.successGreen,
                                side: const BorderSide(color: BaustColors.successGreen),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              icon: const Icon(Icons.add, size: 14),
                              label: Text('+$_selectedMultiplier', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              onPressed: () => _restockMedicine(originalIndex),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 36),
            ],
          ],
        ),
      );

    if (!widget.showAppBar) {
      return Container(
        color: BaustColors.surfaceBg,
        child: bodyContent,
      );
    }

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
                'Pharmacist Portal — Medicine Inventory',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Add New Medicine',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: _showAddMedicineDialog,
          ),
          IconButton(
            tooltip: 'Patient Check-in Log',
            icon: const Icon(Icons.assignment_ind_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PatientCheckInLogScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Doctor Portal / Emergency Queue',
            icon: const Icon(Icons.medical_services_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DoctorDashboardScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: bodyContent,
    );
  }

  Widget _buildRxQueueSection() {
    final visiblePrescriptions = _prescriptions.where((rx) {
      if (_rxStatusFilter == 'PENDING') return !rx.isDispensed;
      if (_rxStatusFilter == 'DISPENSED') return rx.isDispensed;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final filter in ['PENDING', 'DISPENSED', 'ALL'])
              ChoiceChip(
                selected: _rxStatusFilter == filter,
                label: Text(
                  filter == 'PENDING'
                      ? 'Pending'
                      : (filter == 'DISPENSED' ? 'Dispensed' : 'All Rx'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _rxStatusFilter == filter ? Colors.white : BaustColors.textDark,
                  ),
                ),
                selectedColor: BaustColors.primaryNavy,
                backgroundColor: Colors.white,
                onSelected: (_) => setState(() => _rxStatusFilter = filter),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_rxStreamError != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Text(_rxStreamError!, style: const TextStyle(fontSize: 12, color: BaustColors.emergencyRed)),
          ),
        if (_isLoadingRx)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (visiblePrescriptions.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 36, color: BaustColors.textMuted),
                SizedBox(height: 8),
                Text(
                  'No prescriptions in this queue.',
                  style: TextStyle(fontSize: 13, color: BaustColors.textMuted),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: visiblePrescriptions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final rx = visiblePrescriptions[idx];
              return Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: rx.isDispensed ? Colors.green.shade200 : Colors.amber.shade300,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${rx.studentName} (${rx.studentId})',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                Text(
                                  'Dx: ${rx.diagnosis} • ${DateFormatUtils.formatDate(rx.createdAt, fallback: "Recent")}',
                                  style: const TextStyle(fontSize: 11, color: BaustColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: rx.isDispensed ? Colors.green.shade50 : Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: rx.isDispensed ? Colors.green.shade300 : Colors.amber.shade400,
                              ),
                            ),
                            child: Text(
                              rx.isDispensed ? 'DISPENSED' : 'PENDING',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: rx.isDispensed ? BaustColors.successGreen : Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      for (final med in rx.items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            children: [
                              const Icon(Icons.medication_liquid, size: 13, color: BaustColors.primaryArmyGreen),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${med.name} — ${med.dose}, ${med.frequency}, ${med.duration}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              rx.isDispensed
                                  ? 'Dispensed by ${rx.dispensedByName ?? "Pharmacist"}'
                                  : 'Issued by ${rx.doctorName}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: BaustColors.textMuted),
                            ),
                          ),
                          if (!rx.isDispensed)
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: BaustColors.primaryArmyGreen,
                                foregroundColor: Colors.white,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.outbox_outlined, size: 14),
                              label: const Text('Dispense & Deduct', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              onPressed: () => _openDispensePrescriptionSheet(rx),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildSummaryCard(String title, String count, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              count,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
            ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: BaustColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
