import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'providers.dart';

/// Detail table for each IP type.
const detailTable = {
  'copyright': 'copyrights',
  'trademark': 'trademarks',
  'patent': 'patents',
  'industrial_design': 'industrial_designs',
  'software': 'software_registrations',
  'business_name': 'business_names',
};

const appDetailSelect = '*, copyrights(*), trademarks(*), patents(*), industrial_designs(*), '
    'software_registrations(*), business_names(*), application_parties(*), documents(*), payments(*), '
    'status_history(*), examiner_notes(*), oppositions(*, opponent:profiles!oppositions_opponent_id_fkey(full_name, organization)), '
    'applicant:profiles!applications_applicant_id_fkey(id, full_name, email, phone, organization, national_id, address), '
    'examiner:profiles!applications_examiner_id_fkey(id, full_name)';

class Repo {
  static String get uid => sb.auth.currentUser!.id;

  static Future<List<Map<String, dynamic>>> myApplications() async =>
      await sb.from('applications').select('*, payments(status, amount_sle)').eq('applicant_id', uid).order('updated_at', ascending: false);

  static Future<Map<String, dynamic>> application(String id) async =>
      await sb.from('applications').select(appDetailSelect).eq('id', id).single();

  /// Detail row is returned as an object (1:1) or list depending on PostgREST inference.
  static Map<String, dynamic>? detailOf(Map<String, dynamic> app) {
    final d = app[detailTable[app['ip_type']]];
    if (d is List) return d.isEmpty ? null : Map<String, dynamic>.from(d.first);
    if (d is Map) return Map<String, dynamic>.from(d);
    return null;
  }

  static Future<List<Map<String, dynamic>>> fees() async => await sb.from('fee_schedule').select().order('id');

  static const renewalItems = ['Renewal', 'Annual maintenance'];

  static Future<double> feeFor(String type, {int classes = 1, bool renewal = false}) async {
    final rows = await sb.from('fee_schedule').select().eq('ip_type', type);
    var total = 0.0;
    for (final r in rows.where((r) => renewalItems.contains(r['item']) == renewal)) {
      final amt = (r['amount_sle'] as num).toDouble();
      total += (r['item'] as String).contains('per class') ? amt * classes : amt;
    }
    return total;
  }

  /// Creates or updates an application + its detail row + parties.
  static Future<String> saveApplication({
    String? id,
    required String type,
    required String title,
    String? description,
    required Map<String, dynamic> detail,
    required List<Map<String, dynamic>> parties,
    required String status,
  }) async {
    final header = {'ip_type': type, 'title': title, 'description': description, 'applicant_id': uid};
    String appId;
    if (id == null) {
      final row = await sb.from('applications').insert({...header, 'status': 'draft'}).select('id').single();
      appId = row['id'];
    } else {
      appId = id;
      await sb.from('applications').update(header).eq('id', appId);
    }
    await sb.from(detailTable[type]!).upsert({...detail, 'application_id': appId});
    await sb.from('application_parties').delete().eq('application_id', appId);
    if (parties.isNotEmpty) {
      await sb.from('application_parties').insert(parties.map((p) => {...p, 'application_id': appId}).toList());
    }
    if (status != 'draft') await sb.from('applications').update({'status': status}).eq('id', appId);
    return appId;
  }

  static Future<void> uploadDocument({required String appId, required String docType, required String fileName, required Uint8List bytes}) async {
    if (bytes.length > AppConfig.maxUploadBytes) throw Exception('File exceeds the 10 MB limit');
    final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    const allowed = {'pdf': 'application/pdf', 'png': 'image/png', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'zip': 'application/zip',
      'txt': 'text/plain', 'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'};
    final mime = allowed[ext];
    if (mime == null) throw Exception('File type .$ext is not allowed. Use PDF, PNG, JPG, ZIP, TXT or DOCX.');
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$uid/$appId/${DateTime.now().millisecondsSinceEpoch}_$safe';
    await sb.storage.from(AppConfig.docBucket).uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime));
    await sb.from('documents').insert({
      'application_id': appId, 'uploaded_by': uid, 'doc_type': docType, 'file_name': fileName,
      'storage_path': path, 'mime_type': mime, 'size_bytes': bytes.length,
    });
  }

  static Future<String> signedUrl(String path) async => await sb.storage.from(AppConfig.docBucket).createSignedUrl(path, 300);

  static Future<void> deleteDocument(Map<String, dynamic> doc) async {
    await sb.storage.from(AppConfig.docBucket).remove([doc['storage_path']]);
    await sb.from('documents').delete().eq('id', doc['id']);
  }

  static Future<List<Map<String, dynamic>>> similarMarks(String q) async {
    if (q.trim().length < 2) return [];
    final r = await sb.rpc('similar_marks', params: {'q': q.trim(), 'min_sim': 0.3});
    return List<Map<String, dynamic>>.from(r as List);
  }

  static Future<void> setStatus(String appId, String status, {String? note, bool internal = false}) async {
    final patch = <String, dynamic>{'status': status};
    if (status == 'under_examination') patch['examiner_id'] = uid;
    await sb.from('applications').update(patch).eq('id', appId);
    if (note != null && note.trim().isNotEmpty) {
      await sb.from('examiner_notes').insert({'application_id': appId, 'author_id': uid, 'note': note.trim(), 'is_internal': internal});
    }
  }
}
