import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../../core/utils/date_format_utils.dart';
import '../../../medical_operations/data/models/prescription_model.dart';
import '../../../medical_operations/data/services/prescription_pdf_service.dart';

/// Generates an official A4 Clinical Health Dossier PDF for hospital/doctor handoff.
class MedicalDossierPdfService {
  static Future<Uint8List> generatePdf({
    required String patientName,
    required String studentRoll,
    required String department,
    required String locationSummary,
    required String bloodGroup,
    required bool isBloodGroupVerified,
    required String provenanceLabel,
    required List<String> knownAllergies,
    required List<String> chronicConditions,
    required List<String> activeMedications,
    required List<Map<String, String>> surgeries,
    required List<PrescriptionModel> prescriptions,
    String? clinicalSummary,
  }) async {
    final pdf = pw.Document();

    pw.Font? bengaliFont;
    try {
      final fontData = await rootBundle.load('assets/fonts/NotoSansBengali.ttf');
      bengaliFont = pw.Font.ttf(fontData);
    } catch (e) {
      debugPrint('NotoSansBengali font could not be loaded for dossier PDF: $e');
    }

    final baseTheme = bengaliFont != null
        ? pw.ThemeData.withFont(
            base: bengaliFont,
            bold: bengaliFont,
            italic: bengaliFont,
            boldItalic: bengaliFont,
          )
        : pw.ThemeData.base();

    final generatedStr = DateFormatUtils.formatDateTime(DateTime.now());
    final bloodStatusText = bloodGroup.trim().isNotEmpty && bloodGroup != 'Not found - confirm with patient'
        ? '$bloodGroup (${isBloodGroupVerified ? "Verified by Medical Officer" : "Unverified - confirm with patient"})'
        : 'Not on file - confirm with patient';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        theme: baseTheme,
        build: (pw.Context context) => [
          // Header
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'BAUST Medical Center — Patient Dossier',
                    style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Bangladesh Army University of Science and Technology, Saidpur',
                    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Generated: $generatedStr',
                    style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
                  ),
                  pw.Text(
                    'Source: $provenanceLabel',
                    style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Divider(thickness: 1.4, color: PdfColors.green800),
          pw.SizedBox(height: 10),

          // Demographics Card
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Patient: $patientName (ID: $studentRoll)',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 3),
                pw.Text('Department: $department', style: const pw.TextStyle(fontSize: 9.5)),
                pw.Text('Campus / Location: $locationSummary', style: const pw.TextStyle(fontSize: 9.5)),
                pw.Text('Blood Group: $bloodStatusText',
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                      color: isBloodGroupVerified ? PdfColors.green900 : PdfColors.red900,
                    )),
              ],
            ),
          ),

          pw.SizedBox(height: 12),

          // Critical Allergy Alert Box
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.red50,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
              border: pw.Border.all(color: PdfColors.red400),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'KNOWN ALLERGIES & CONTRAINDICATIONS',
                  style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.red900),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  knownAllergies.isEmpty
                      ? 'No allergy information on file — confirm with patient before prescribing.'
                      : knownAllergies.join(', '),
                  style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.red900),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 12),

          if (clinicalSummary != null && clinicalSummary.trim().isNotEmpty) ...[
            _sectionHeader('CLINICAL SUMMARY'),
            pw.Text(clinicalSummary.trim(), style: const pw.TextStyle(fontSize: 9.5)),
            pw.SizedBox(height: 10),
          ],

          _sectionHeader('CHRONIC CONDITIONS & DIAGNOSES (${chronicConditions.length})'),
          if (chronicConditions.isEmpty)
            pw.Text('None recorded on file.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))
          else
            for (final c in chronicConditions) pw.Bullet(text: c, style: const pw.TextStyle(fontSize: 9.5)),
          pw.SizedBox(height: 10),

          _sectionHeader('ACTIVE MEDICATIONS (${activeMedications.length})'),
          if (activeMedications.isEmpty)
            pw.Text('No ongoing medications documented.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))
          else
            for (final m in activeMedications) pw.Bullet(text: m, style: const pw.TextStyle(fontSize: 9.5)),
          pw.SizedBox(height: 10),

          if (surgeries.isNotEmpty) ...[
            _sectionHeader('SURGERIES & PROCEDURES (${surgeries.length})'),
            for (final s in surgeries)
              pw.Bullet(
                text: '${s['name'] ?? ''} ${s['date'] != null ? "(${s['date']})" : ""}',
                style: const pw.TextStyle(fontSize: 9.5),
              ),
            pw.SizedBox(height: 10),
          ],

          _sectionHeader('BAUST MEDICAL CENTER PRESCRIPTIONS (${prescriptions.length})'),
          if (prescriptions.isEmpty)
            pw.Text('No digital prescriptions issued.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))
          else
            for (final rx in prescriptions.take(15))
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 6),
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      '${rx.diagnosis} — ${DateFormatUtils.formatDate(rx.createdAt)} (${formatPrescriptionDoctorName(rx.doctorName)})',
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      rx.items.map((i) => '${i.name} [${i.dose}, ${i.frequency}, ${i.duration}]').join('; '),
                      style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _sectionHeader(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Text(
        title,
        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900),
      ),
    );
  }

  static Future<bool> printOrShare({
    required String patientName,
    required String studentRoll,
    required String department,
    required String locationSummary,
    required String bloodGroup,
    required bool isBloodGroupVerified,
    required String provenanceLabel,
    required List<String> knownAllergies,
    required List<String> chronicConditions,
    required List<String> activeMedications,
    required List<Map<String, String>> surgeries,
    required List<PrescriptionModel> prescriptions,
    String? clinicalSummary,
  }) async {
    try {
      return await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => generatePdf(
          patientName: patientName,
          studentRoll: studentRoll,
          department: department,
          locationSummary: locationSummary,
          bloodGroup: bloodGroup,
          isBloodGroupVerified: isBloodGroupVerified,
          provenanceLabel: provenanceLabel,
          knownAllergies: knownAllergies,
          chronicConditions: chronicConditions,
          activeMedications: activeMedications,
          surgeries: surgeries,
          prescriptions: prescriptions,
          clinicalSummary: clinicalSummary,
        ),
        name: 'BAUST_Medical_Dossier_$studentRoll.pdf',
      );
    } on MissingPluginException {
      return false;
    }
  }
}
