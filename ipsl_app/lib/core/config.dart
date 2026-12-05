/// Public client configuration. The publishable key is safe in client code:
/// all data access is enforced by Postgres Row-Level Security.
class AppConfig {
  static const supabaseUrl = 'https://jaymcipmgphonvbazufb.supabase.co';
  static const supabaseKey = 'sb_publishable_X8ezTQWFswOqQUjM4VLnrQ_PHPCHFym';
  static const appName = 'SLIPR';
  static const appFullName = 'SLIPR — Sierra Leone Intellectual Property Registry';
  static const docBucket = 'documents';
  static const maxUploadBytes = 10 * 1024 * 1024;

  /// Public web address used in certificate QR codes (update after deploying).
  static const publicWebUrl = 'https://ipsl-oarg.vercel.app';
  static String verifyUrl(String id) => '$publicWebUrl/verify/$id';
}
