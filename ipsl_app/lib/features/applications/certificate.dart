import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/config.dart';
import '../../core/domain.dart';
import '../../core/repo.dart';

/// Builds an official-looking, QR-verifiable registration certificate.
Future<Uint8List> buildCertificate(Map<String, dynamic> a) async {
  final ip = ipInfo(a['ip_type']);
  final detail = Repo.detailOf(a) ?? {};
  final owner = a['applicant'] ?? {};
  final parties = (a['application_parties'] as List? ?? []).map((p) => p['full_name']).join(', ');
  final serif = await PdfGoogleFonts.playfairDisplayBold();
  final sans = await PdfGoogleFonts.plusJakartaSansRegular();
  final sansBold = await PdfGoogleFonts.plusJakartaSansBold();
  const green = PdfColor.fromInt(0xFF0E7A4F);
  const navy = PdfColor.fromInt(0xFF0B1E3A);
  const gold = PdfColor.fromInt(0xFFC9962B);

  final law = switch (a['ip_type']) {
    'copyright' => 'Copyright Act, 2011',
    'trademark' => 'Trade Marks Act, 2014',
    'patent' => 'Patents and Industrial Designs Act, 2012',
    'industrial_design' => 'Patents and Industrial Designs Act, 2012',
    'software' => 'Copyright Act, 2011 (computer programs)',
    _ => 'Registration of Business Act, 2007',
  };

  final extra = <(String, String)>[
    if (detail['mark_text'] != null) ('Mark', detail['mark_text']),
    if (detail['nice_classes'] != null) ('Nice classes', (detail['nice_classes'] as List).join(', ')),
    if (detail['work_type'] != null) ('Category of work', detail['work_type']),
    if (detail['license_spdx'] != null) ('Licence', detail['license_spdx']),
    if (detail['product'] != null) ('Product', detail['product']),
    if (detail['technical_field'] != null) ('Technical field', detail['technical_field']),
    if (detail['nature_of_business'] != null) ('Nature of business', detail['nature_of_business']),
  ];

  final doc = pw.Document(title: 'Certificate ${a['registration_no']}', author: 'OARG Sierra Leone');
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.all(22),
    build: (_) => pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(color: green, width: 6)),
      padding: const pw.EdgeInsets.all(6),
      child: pw.Container(
        decoration: pw.BoxDecoration(border: pw.Border.all(color: gold, width: 1.5)),
        padding: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 26),
        child: pw.Column(children: [
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('REPUBLIC OF SIERRA LEONE', style: pw.TextStyle(font: sansBold, fontSize: 11, color: navy, letterSpacing: 2)),
              pw.Text('Office of the Administrator and Registrar General', style: pw.TextStyle(font: sans, fontSize: 10, color: PdfColors.grey700)),
            ]),
            pw.Row(children: [
              pw.Container(width: 18, height: 12, color: const PdfColor.fromInt(0xFF1EB53A)),
              pw.Container(width: 18, height: 12, color: PdfColors.white, decoration: const pw.BoxDecoration()),
              pw.Container(width: 18, height: 12, color: const PdfColor.fromInt(0xFF0072C6)),
            ]),
          ]),
          pw.SizedBox(height: 18),
          pw.Text('Certificate of Registration', style: pw.TextStyle(font: serif, fontSize: 38, color: navy)),
          pw.SizedBox(height: 4),
          pw.Text(ip.label.toUpperCase(), style: pw.TextStyle(font: sansBold, fontSize: 14, color: green, letterSpacing: 4)),
          pw.SizedBox(height: 18),
          pw.Text('This is to certify that the following has been duly registered in accordance with the $law',
              style: pw.TextStyle(font: sans, fontSize: 11), textAlign: pw.TextAlign.center),
          pw.SizedBox(height: 12),
          pw.Text('${a['title']}', style: pw.TextStyle(font: serif, fontSize: 26, color: green), textAlign: pw.TextAlign.center),
          pw.SizedBox(height: 16),
          pw.Expanded(
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  for (final r in [
                    ('Registration No.', '${a['registration_no']}'),
                    ('Application Ref.', '${a['reference_no']}'),
                    ('Registered owner', '${owner['full_name'] ?? ''}${(owner['organization'] ?? '').toString().isNotEmpty ? ' (${owner['organization']})' : ''}'),
                    if (parties.isNotEmpty) ('Author(s)/Inventor(s)', parties),
                    ...extra,
                    ('Date of filing', fmtDate(a['submitted_at'])),
                    ('Date of registration', fmtDate(a['decided_at'])),
                    ('Valid until', fmtDate(a['expires_at'])),
                  ])
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3),
                      child: pw.Row(children: [
                        pw.SizedBox(width: 150, child: pw.Text(r.$1, style: pw.TextStyle(font: sans, fontSize: 10, color: PdfColors.grey700))),
                        pw.Expanded(child: pw.Text(r.$2, style: pw.TextStyle(font: sansBold, fontSize: 10.5))),
                      ]),
                    ),
                ]),
              ),
              pw.SizedBox(width: 20),
              pw.Column(children: [
                pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: AppConfig.verifyUrl(a['id']), width: 96, height: 96, color: navy),
                pw.SizedBox(height: 4),
                pw.Text('Scan to verify', style: pw.TextStyle(font: sans, fontSize: 8, color: PdfColors.grey700)),
              ]),
            ]),
          ),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Column(children: [
              pw.Container(width: 180, height: 1, color: navy),
              pw.SizedBox(height: 4),
              pw.Text('Examiner', style: pw.TextStyle(font: sans, fontSize: 9)),
              pw.Text('${a['examiner']?['full_name'] ?? ''}', style: pw.TextStyle(font: sansBold, fontSize: 9)),
            ]),
            pw.Container(
              width: 70, height: 70,
              decoration: pw.BoxDecoration(shape: pw.BoxShape.circle, border: pw.Border.all(color: gold, width: 2)),
              alignment: pw.Alignment.center,
              child: pw.Text('OARG\nSEAL', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: sansBold, fontSize: 9, color: gold)),
            ),
            pw.Column(children: [
              pw.Container(width: 180, height: 1, color: navy),
              pw.SizedBox(height: 4),
              pw.Text('Administrator & Registrar General', style: pw.TextStyle(font: sans, fontSize: 9)),
              pw.Text('Digitally issued', style: pw.TextStyle(font: sansBold, fontSize: 9)),
            ]),
          ]),
        ]),
      ),
    ),
  ));
  return doc.save();
}

Future<void> downloadCertificate(Map<String, dynamic> a) async {
  final bytes = await buildCertificate(a);
  await Printing.sharePdf(bytes: bytes, filename: 'Certificate_${(a['registration_no'] ?? 'IP').toString().replaceAll('/', '-')}.pdf');
}

Future<void> previewCertificate(Map<String, dynamic> a) async {
  await Printing.layoutPdf(onLayout: (_) => buildCertificate(a), name: 'Certificate ${a['registration_no']}');
}

/// Official payment receipt (A5) for a verified payment.
Future<Uint8List> buildReceipt(Map<String, dynamic> pay, Map<String, dynamic> a) async {
  final sans = await PdfGoogleFonts.plusJakartaSansRegular();
  final bold = await PdfGoogleFonts.plusJakartaSansBold();
  const green = PdfColor.fromInt(0xFF0E7A4F);
  final owner = a['applicant'] ?? {};
  final rows = <(String, String)>[
    ('Receipt No.', 'RCT-${pay['transaction_ref']}'),
    ('Date', fmtDateTime(pay['completed_at'] ?? pay['paid_at'])),
    ('Received from', '${owner['full_name'] ?? ''}'),
    ('Purpose', '${pay['purpose'] == 'renewal' ? 'Renewal' : 'Filing'} fee – ${ipInfo(a['ip_type']).label}'),
    ('Application', '${a['title']}'),
    ('Reference', '${a['reference_no'] ?? '—'}'),
    ('Payment channel', 'Monime (mobile money / card)'),
    ('Gateway session', '${pay['provider_session_id'] ?? '—'}'),
  ];
  final doc = pw.Document(title: 'Receipt ${pay['transaction_ref']}');
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    margin: const pw.EdgeInsets.all(28),
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('OFFICIAL RECEIPT', style: pw.TextStyle(font: bold, fontSize: 18, color: green)),
          pw.Text('Office of the Administrator & Registrar General', style: pw.TextStyle(font: sans, fontSize: 8)),
          pw.Text('Republic of Sierra Leone', style: pw.TextStyle(font: sans, fontSize: 8)),
        ]),
        pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: AppConfig.verifyUrl(a['id']), width: 56, height: 56),
      ]),
      pw.SizedBox(height: 18),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(14),
        color: const PdfColor.fromInt(0xFFEAF5EF),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('Amount paid', style: pw.TextStyle(font: sans, fontSize: 9)),
          pw.Text(money(pay['amount_sle']), style: pw.TextStyle(font: bold, fontSize: 24, color: green)),
          pw.Text('Status: PAID', style: pw.TextStyle(font: bold, fontSize: 9)),
        ]),
      ),
      pw.SizedBox(height: 14),
      for (final r in rows)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.SizedBox(width: 110, child: pw.Text(r.$1, style: pw.TextStyle(font: sans, fontSize: 9, color: PdfColors.grey700))),
            pw.Expanded(child: pw.Text(r.$2, style: pw.TextStyle(font: bold, fontSize: 9))),
          ]),
        ),
      pw.Spacer(),
      pw.Divider(color: PdfColors.grey400),
      pw.Text('This receipt is system-generated and valid without signature. Verify at ${AppConfig.publicWebUrl}',
          style: pw.TextStyle(font: sans, fontSize: 7, color: PdfColors.grey700)),
    ]),
  ));
  return doc.save();
}

Future<void> downloadReceipt(Map<String, dynamic> pay, Map<String, dynamic> a) async =>
    Printing.sharePdf(bytes: await buildReceipt(pay, a), filename: 'Receipt_${pay['transaction_ref']}.pdf');
