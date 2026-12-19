import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../../core/utils/date_format_utils.dart';
import 'prescription_pdf_service.dart';

/// Structured representation of a BAUST Medical Center digital sick leave certificate.
class SickLeaveRecord {
  final String leaveId;
  final String studentId;
  final String studentRoll;
  final String studentName;
  final String department;
  final int days;
  final String startDate;
  final String endDate;
  final String diagnosis;
  final String doctorNote;
  final String doctorName;
  final String doctorDesignation;
  final String status;
  final DateTime? createdAt;

  const SickLeaveRecord({
    required this.leaveId,
    required this.studentId,
    required this.studentRoll,
    required this.studentName,
    required this.department,
    required this.days,
    required this.startDate,
    required this.endDate,
    required this.diagnosis,
    this.doctorNote = '',
    this.doctorName = 'Medical Officer',
    this.doctorDesignation = 'Medical Officer, BAUST Medical Center',
    this.status = 'APPROVED & DISPATCHED',
    this.createdAt,
  });

  factory SickLeaveRecord.fromMap(String docId, Map<String, dynamic> data) {
    final rawDays = data['days'] ?? data['daysRecommended'];
    final daysInt = rawDays is num ? rawDays.toInt().clamp(1, 365) : (int.tryParse(rawDays?.toString() ?? '') ?? 1);
    return SickLeaveRecord(
      leaveId: (data['leaveId']?.toString().trim().isNotEmpty ?? false)
          ? data['leaveId'].toString().trim()
          : docId,
      studentId: data['studentId']?.toString() ?? '',
      studentRoll: (data['studentRoll']?.toString().trim().isNotEmpty ?? false)
          ? data['studentRoll'].toString().trim()
          : (data['studentId']?.toString() ?? 'N/A'),
      studentName: (data['studentName']?.toString().trim().isNotEmpty ?? false)
          ? data['studentName'].toString().trim()
          : 'BAUST Student',
      department: data['department']?.toString() ?? 'Computer Science & Engineering (CSE)',
      days: daysInt,
      startDate: data['startDate']?.toString() ?? '',
      endDate: data['endDate']?.toString() ?? '',
      diagnosis: (data['diagnosis'] ?? data['reason'] ?? 'Medical Evaluation').toString(),
      doctorNote: data['doctorNote']?.toString() ?? '',
      doctorName: (data['doctorName']?.toString().trim().isNotEmpty ?? false)
          ? data['doctorName'].toString().trim()
          : 'Medical Officer',
      doctorDesignation: (data['doctorDesignation']?.toString().trim().isNotEmpty ?? false)
          ? data['doctorDesignation'].toString().trim()
          : 'BAUST Medical Center',
      status: data['status']?.toString() ?? 'APPROVED & DISPATCHED',
      createdAt: DateFormatUtils.parseTimestamp(data['createdAt'] ?? data['issuedAt']),
    );
  }
}

/// Generates official BAUST Medical Center A4 Medical Sick Leave Certificate PDFs.
class SickLeavePdfService {
  static Future<Uint8List> generatePdf(SickLeaveRecord leave) async {
    final pdf = pw.Document();

    pw.Font? bengaliFont;
    try {
      final fontData = await rootBundle.load('assets/fonts/NotoSansBengali.ttf');
      bengaliFont = pw.Font.ttf(fontData);
    } catch (e) {
      debugPrint('NotoSansBengali font could not be loaded for sick leave PDF: $e');
    }

    final baseTheme = bengaliFont != null
        ? pw.ThemeData.withFont(
            base: bengaliFont,
            bold: bengaliFont,
            italic: bengaliFont,
            boldItalic: bengaliFont,
          )
        : pw.ThemeData.base();

    final issueDateStr = DateFormatUtils.formatDate(
      leave.createdAt,
      fallback: leave.startDate.isNotEmpty ? leave.startDate : DateFormatUtils.formatDate(DateTime.now()),
    );
    final doctorFormatted = formatPrescriptionDoctorName(leave.doctorName);
    final durationLabel = '${leave.days} ${leave.days == 1 ? "Day" : "Days"}';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        theme: baseTheme,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Institutional Header
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'BAUST Medical Center',
                          style: pw.TextStyle(
                            fontSize: 22,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.green900,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Bangladesh Army University of Science and Technology (BAUST), Saidpur',
                          style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'OFFICIAL DIGITAL MEDICAL LEAVE CERTIFICATE',
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.teal800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.green50,
                          border: pw.Border.all(color: PdfColors.green700),
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                        ),
                        child: pw.Text(
                          leave.status,
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.green900,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'Ref ID: ${leave.leaveId}',
                        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(
                        'Issued: $issueDateStr',
                        style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
                      ),
                    ],
                  ),
                ],
              ),

              pw.SizedBox(height: 12),
              pw.Divider(thickness: 1.5, color: PdfColors.green800),
              pw.SizedBox(height: 16),

              // Certification Heading
              pw.Center(
                child: pw.Text(
                  'TO WHOM IT MAY CONCERN',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 1.2,
                    decoration: pw.TextDecoration.underline,
                    color: PdfColors.blueGrey900,
                  ),
                ),
              ),
              pw.SizedBox(height: 18),

              // Formal Narrative
              pw.Text(
                'This is to certify that ${leave.studentName} (Student ID / Roll: ${leave.studentRoll}), '
                'Department of ${leave.department}, was clinically examined at BAUST Medical Center.',
                style: const pw.TextStyle(fontSize: 11.5, lineSpacing: 4),
              ),
              pw.SizedBox(height: 12),
              pw.Text(
                'Based on medical evaluation, the student is advised medical rest and academic leave of absence '
                'for $durationLabel (${leave.startDate} to ${leave.endDate}).',
                style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold, lineSpacing: 4),
              ),

              pw.SizedBox(height: 18),

              // Structured Summary Box
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _kvRow('Student Name', leave.studentName),
                    _kvRow('Student ID / Roll', leave.studentRoll),
                    _kvRow('Academic Department', leave.department),
                    _kvRow('Approved Duration', '$durationLabel (${leave.startDate} to ${leave.endDate})'),
                    _kvRow('Clinical Basis', leave.diagnosis.isNotEmpty ? leave.diagnosis : 'Medical Evaluation'),
                    if (leave.doctorNote.trim().isNotEmpty)
                      _kvRow('Doctor Recommendation', leave.doctorNote.trim()),
                  ],
                ),
              ),

              pw.SizedBox(height: 18),

              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.blue50,
                  border: pw.Border.all(color: PdfColors.blue200),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Text(
                  'Academic Office & Head of Department Copy: This certificate has been digitally dispatched to the '
                  'Department Portal (${leave.department}) for attendance & examination leave consideration.',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.blue900),
                ),
              ),

              pw.Spacer(),

              // Signature Footer
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Smart Medi — BAUST Medical Center Portal',
                        style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Certificate ID: ${leave.leaveId}',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(
                        width: 170,
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey500, width: 1)),
                        ),
                        padding: const pw.EdgeInsets.only(top: 4),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text(
                              doctorFormatted,
                              style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
                            ),
                            pw.Text(
                              leave.doctorDesignation,
                              style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
                            ),
                            pw.Text(
                              'BAUST Medical Center, Saidpur',
                              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _kvRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 145,
            child: pw.Text(
              '$label:',
              style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.black),
            ),
          ),
        ],
      ),
    );
  }

  static Future<bool> printOrShare(SickLeaveRecord leave) async {
    try {
      return await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => generatePdf(leave),
        name: 'BAUST_SickLeave_${leave.studentRoll}_${leave.leaveId}.pdf',
      );
    } on MissingPluginException {
      return false;
    }
  }
}
