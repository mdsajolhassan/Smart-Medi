import 'package:flutter/material.dart';
import '../../../../core/constants/baust_constants.dart';

/// Critical Medical Alert Banner for Doctor View (Patient Lookup & Detailed Medical History)
class DoctorAllergiesBanner extends StatelessWidget {
  final Map<String, dynamic>? data;
  final Map<String, dynamic>? patientProfile;

  const DoctorAllergiesBanner({
    super.key,
    this.data,
    this.patientProfile,
  });

  @override
  Widget build(BuildContext context) {
    final List<String> allergies = [];
    if (data != null && data!['knownAllergies'] is List) {
      allergies.addAll(
        (data!['knownAllergies'] as List)
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty),
      );
    }
    if (allergies.isEmpty && patientProfile != null && patientProfile!['criticalFlags'] is List) {
      allergies.addAll(
        (patientProfile!['criticalFlags'] as List)
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty),
      );
    }

    final rawSource = (data?['bloodGroupSource'] ?? patientProfile?['bloodGroupSource'] ?? '').toString().toLowerCase();
    final bool isSelfReported = data?['entrySource']?.toString() == 'self_reported' ||
        rawSource.contains('self-reported') ||
        (data?['clinicalSummary']?.toString().toLowerCase().contains('self-reported') ?? false);
    final String source = isSelfReported ? 'Self-reported, unverified' : 'AI-extracted, unverified';

    final bool hasAllergies = allergies.isNotEmpty;
    final String allergiesText = hasAllergies
        ? 'Known Allergies: ${allergies.join(', ')} ($source)'
        : 'No allergy information on file – confirm with patient';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BaustColors.emergencyRed,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: BaustColors.emergencyRed.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CRITICAL MEDICAL ALERT — KNOWN ALLERGIES',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  allergiesText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Cross-check contraindications and verify directly with patient prior to prescribing.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
