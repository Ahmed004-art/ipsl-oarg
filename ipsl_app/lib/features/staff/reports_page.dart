import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/domain.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late Future<Map<String, dynamic>> future = _load();
  Future<Map<String, dynamic>> _load() async => Map<String, dynamic>.from(await sb.rpc('admin_stats'));

  Future<List<Map<String, dynamic>>> _rows() async => List<Map<String, dynamic>>.from(await sb
      .from('applications')
      .select('reference_no, registration_no, ip_type, title, status, submitted_at, decided_at, applicant:profiles!applications_applicant_id_fkey(full_name)')
      .neq('status', 'draft')
      .order('submitted_at'));

  Future<void> _csv() async {
    final rows = await _rows();
    String esc(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
    final lines = ['Reference,Registration,Type,Title,Applicant,Status,Submitted,Decided',
      for (final r in rows)
        [r['reference_no'], r['registration_no'], ipInfo(r['ip_type']).label, r['title'], r['applicant']?['full_name'],
          statusInfo(r['status']).label, fmtDate(r['submitted_at']), fmtDate(r['decided_at'])].map(esc).join(',')];
    await FilePicker.saveFile(fileName: 'oarg_applications_${DateTime.now().toIso8601String().substring(0, 10)}.csv',
        bytes: utf8.encode(lines.join('\n')), mimeType: 'text/csv');
  }

  Future<void> _pdf(Map<String, dynamic> s) async {
    final rows = await _rows();
    final font = await PdfGoogleFonts.plusJakartaSansRegular();
    final bold = await PdfGoogleFonts.plusJakartaSansBold();
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: pw.ThemeData.withFont(base: font, bold: bold),
      header: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text('OARG Sierra Leone — IP Registration Report', style: pw.TextStyle(font: bold, fontSize: 18, color: const PdfColor.fromInt(0xFF0E7A4F))),
        pw.Text('Generated ${fmtDateTime(DateTime.now().toIso8601String())}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        pw.Divider(),
      ]),
      footer: (c) => pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Page ${c.pageNumber}/${c.pagesCount}', style: const pw.TextStyle(fontSize: 9))),
      build: (_) => [
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          for (final k in [('Applications', '${s['total_apps']}'), ('Pending', '${s['pending']}'), ('Registered', '${s['registered']}'),
            ('Rejected', '${s['rejected']}'), ('Revenue', money(s['revenue'] ?? 0))])
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey300), borderRadius: pw.BorderRadius.circular(6)),
              child: pw.Column(children: [pw.Text(k.$2, style: pw.TextStyle(font: bold, fontSize: 14)), pw.Text(k.$1, style: const pw.TextStyle(fontSize: 9))]),
            ),
        ]),
        pw.SizedBox(height: 16),
        pw.Text('Applications by type', style: pw.TextStyle(font: bold)),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(headers: ['IP type', 'Count'],
            data: (s['by_type'] as Map).entries.map((e) => [ipInfo(e.key).label, '${e.value}']).toList()),
        pw.SizedBox(height: 16),
        pw.Text('All applications', style: pw.TextStyle(font: bold)),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          cellStyle: const pw.TextStyle(fontSize: 8),
          headerStyle: pw.TextStyle(font: bold, fontSize: 8, color: PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0B1E3A)),
          headers: ['Reference', 'Type', 'Title', 'Applicant', 'Status', 'Filed'],
          data: [for (final r in rows) [r['reference_no'] ?? '', ipInfo(r['ip_type']).short, r['title'], r['applicant']?['full_name'] ?? '', statusInfo(r['status']).label, fmtDate(r['submitted_at'])]],
        ),
      ],
    ));
    await Printing.sharePdf(bytes: await doc.save(), filename: 'oarg_report.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return FutureBuilder(
      future: future,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(snap.error!, onRetry: () => setState(() => future = _load()));
        if (!snap.hasData) return const LoadingView();
        final s = snap.data!;
        final byType = Map<String, dynamic>.from(s['by_type'] ?? {});
        final byStatus = Map<String, dynamic>.from(s['by_status'] ?? {});
        final monthly = List<Map<String, dynamic>>.from(s['monthly'] ?? []);
        final cards = [
          StatCard(label: 'Applications', value: '${s['total_apps']}', icon: Icons.folder_outlined, color: Brand.blue),
          StatCard(label: 'Pending', value: '${s['pending']}', icon: Icons.hourglass_top_outlined, color: Colors.orange),
          StatCard(label: 'Registered', value: '${s['registered']}', icon: Icons.workspace_premium_outlined, color: Brand.green),
          StatCard(label: 'Revenue (verified)', value: money(s['revenue'] ?? 0), icon: Icons.payments_outlined, color: Colors.purple),
          StatCard(label: 'Registered users', value: '${s['users']}', icon: Icons.people_alt_outlined, color: Colors.teal),
          StatCard(label: 'Rejected', value: '${s['rejected']}', icon: Icons.block_outlined, color: Brand.danger),
        ];
        final total = byType.values.fold<num>(0, (a, b) => a + (b as num));
        return ListView(padding: EdgeInsets.all(wide ? 32 : 16), children: [
          Constrained(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PageHeader('Reports & Analytics', subtitle: 'Live statistics from the IP register.', actions: [
                OutlinedButton.icon(onPressed: _csv, icon: const Icon(Icons.table_view_outlined), label: const Text('Export CSV')),
                FilledButton.icon(onPressed: () => _pdf(s), icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('PDF report')),
              ]),
              GridView.count(
                crossAxisCount: wide ? 3 : 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: wide ? 2.6 : 1.35, children: cards),
              const SizedBox(height: 20),
              Flex(direction: wide ? Axis.horizontal : Axis.vertical, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Flexible(
                  flex: wide ? 1 : 0,
                  child: SectionCard(
                    title: 'Applications by IP type',
                    child: SizedBox(
                      height: 260,
                      child: total == 0
                          ? const Center(child: Text('No data yet'))
                          : Row(children: [
                              Expanded(
                                child: PieChart(PieChartData(
                                  sectionsSpace: 3, centerSpaceRadius: 50,
                                  sections: [
                                    for (final e in byType.entries)
                                      PieChartSectionData(value: (e.value as num).toDouble(), color: ipInfo(e.key).color, radius: 46,
                                          title: '${((e.value as num) / total * 100).round()}%',
                                          titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                                  ],
                                )),
                              ),
                              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                for (final e in byType.entries)
                                  Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
                                    CircleAvatar(radius: 6, backgroundColor: ipInfo(e.key).color),
                                    const SizedBox(width: 8),
                                    Text('${ipInfo(e.key).label} (${e.value})', style: const TextStyle(fontSize: 13)),
                                  ])),
                              ]),
                            ]),
                    ),
                  ),
                ),
                SizedBox(width: wide ? 20 : 0, height: wide ? 0 : 20),
                Flexible(
                  flex: wide ? 1 : 0,
                  child: SectionCard(
                    title: 'Pipeline by status',
                    child: SizedBox(
                      height: 260,
                      child: BarChart(BarChartData(
                        gridData: const FlGridData(show: false),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(), rightTitles: const AxisTitles(),
                          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 44)),
                          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 30, getTitlesWidget: (v, _) {
                            final k = statusMap.keys.elementAt(v.toInt());
                            return Padding(padding: const EdgeInsets.only(top: 6), child: Icon(statusInfo(k).icon, size: 16, color: statusInfo(k).color));
                          })),
                        ),
                        barGroups: [
                          for (final (i, k) in statusMap.keys.indexed)
                            BarChartGroupData(x: i, barRods: [
                              BarChartRodData(toY: ((byStatus[k] ?? 0) as num).toDouble(), width: 22, color: statusInfo(k).color,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6))),
                            ]),
                        ],
                      )),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              SectionCard(
                title: 'Monthly filings (last 12 months)',
                child: SizedBox(
                  height: 240,
                  child: monthly.isEmpty
                      ? const Center(child: Text('No filings yet'))
                      : LineChart(LineChartData(
                          gridData: FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => FlLine(color: Colors.grey.withValues(alpha: .15))),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(), rightTitles: const AxisTitles(),
                            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 44)),
                            bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 1, getTitlesWidget: (v, _) =>
                                v.toInt() < monthly.length ? Text(monthly[v.toInt()]['month'].toString().substring(2), style: const TextStyle(fontSize: 11)) : const SizedBox())),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              isCurved: true, barWidth: 4, color: Brand.green,
                              belowBarData: BarAreaData(show: true, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                                  colors: [Brand.green.withValues(alpha: .3), Brand.green.withValues(alpha: 0)])),
                              spots: [for (final (i, m) in monthly.indexed) FlSpot(i.toDouble(), (m['count'] as num).toDouble())],
                            ),
                          ],
                        )),
                ),
              ),
            ]),
          ),
        ]);
      },
    );
  }
}
