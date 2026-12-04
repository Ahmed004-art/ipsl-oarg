import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class IpTypeInfo {
  final String key, label, short, blurb, protection;
  final IconData icon;
  final Color color;
  final List<String> requiredDocs;
  const IpTypeInfo(this.key, this.label, this.short, this.icon, this.color, this.blurb, this.protection, this.requiredDocs);
}

const ipTypes = <IpTypeInfo>[
  IpTypeInfo('copyright', 'Copyright', 'CR', Icons.menu_book_rounded, Color(0xFF7C3AED),
      'Books, music, art, films, photographs and other original creative works.',
      'Life of author + 70 years', ['National ID / Passport', 'Copy or specimen of the work']),
  IpTypeInfo('trademark', 'Trademark', 'TM', Icons.verified_rounded, Color(0xFF1D6FD8),
      'Brand names, logos and slogans that distinguish your goods or services.',
      '10 years, renewable', ['National ID / Passport', 'Logo / mark specimen']),
  IpTypeInfo('patent', 'Patent', 'PT', Icons.lightbulb_rounded, Color(0xFFF59E0B),
      'New, inventive and industrially applicable technical inventions.',
      '20 years from filing', ['National ID / Passport', 'Technical drawings', 'Full specification']),
  IpTypeInfo('industrial_design', 'Industrial Design', 'ID', Icons.design_services_rounded, Color(0xFFEC4899),
      'The new ornamental appearance or shape of a product.',
      '5 years, renewable', ['National ID / Passport', 'Representations / photos of design']),
  IpTypeInfo('software', 'Software & DPG', 'SW', Icons.code_rounded, Color(0xFF0E7A4F),
      'Computer programs, apps and Digital Public Goods, with licence registration.',
      'Life of author + 70 years', ['National ID / Passport', 'Source code extract (ZIP/PDF)']),
  IpTypeInfo('business_name', 'Business Name', 'BN', Icons.storefront_rounded, Color(0xFF0891B2),
      'Register the name your sole proprietorship or partnership trades under.',
      '1 year, renewable', ['National ID / Passport']),
];

IpTypeInfo ipInfo(String key) => ipTypes.firstWhere((e) => e.key == key, orElse: () => ipTypes.first);

class StatusInfo {
  final String label;
  final Color color;
  final IconData icon;
  const StatusInfo(this.label, this.color, this.icon);
}

const statusMap = <String, StatusInfo>{
  'draft': StatusInfo('Draft', Color(0xFF64748B), Icons.edit_note_rounded),
  'submitted': StatusInfo('Submitted', Color(0xFF1D6FD8), Icons.send_rounded),
  'under_examination': StatusInfo('Under Examination', Color(0xFFF59E0B), Icons.manage_search_rounded),
  'info_requested': StatusInfo('Info Requested', Color(0xFFEA580C), Icons.help_rounded),
  'published': StatusInfo('Published', Color(0xFF7C3AED), Icons.campaign_rounded),
  'registered': StatusInfo('Registered', Color(0xFF0E7A4F), Icons.workspace_premium_rounded),
  'rejected': StatusInfo('Rejected', Color(0xFFDC3545), Icons.cancel_rounded),
  'withdrawn': StatusInfo('Withdrawn', Color(0xFF475569), Icons.undo_rounded),
};
StatusInfo statusInfo(String s) => statusMap[s] ?? statusMap['draft']!;

/// Lifecycle shown in the tracking timeline.
const statusFlow = ['submitted', 'under_examination', 'published', 'registered'];

final _money = NumberFormat.currency(locale: 'en', symbol: 'SLE ', decimalDigits: 2);
String money(num v) => _money.format(v);
String fmtDate(dynamic d) => d == null ? '—' : DateFormat('d MMM yyyy').format(DateTime.parse(d.toString()).toLocal());
String fmtDateTime(dynamic d) => d == null ? '—' : DateFormat('d MMM yyyy, HH:mm').format(DateTime.parse(d.toString()).toLocal());

/// WIPO Nice classification (headings abbreviated).
const niceClasses = <int, String>{
  1: 'Chemicals', 2: 'Paints', 3: 'Cosmetics & cleaning', 4: 'Lubricants & fuels', 5: 'Pharmaceuticals',
  6: 'Common metals', 7: 'Machines', 8: 'Hand tools', 9: 'Computers, software & electronics', 10: 'Medical apparatus',
  11: 'Lighting, heating', 12: 'Vehicles', 13: 'Firearms', 14: 'Jewellery', 15: 'Musical instruments',
  16: 'Paper & printed matter', 17: 'Rubber & plastics', 18: 'Leather goods', 19: 'Building materials', 20: 'Furniture',
  21: 'Household utensils', 22: 'Ropes & sacks', 23: 'Yarns', 24: 'Textiles', 25: 'Clothing & footwear',
  26: 'Lace & embroidery', 27: 'Carpets', 28: 'Games & toys', 29: 'Meat, fish, dairy', 30: 'Coffee, rice, flour',
  31: 'Agricultural produce', 32: 'Beers & soft drinks', 33: 'Alcoholic beverages', 34: 'Tobacco',
  35: 'Advertising & business', 36: 'Financial & insurance', 37: 'Construction & repair', 38: 'Telecommunications',
  39: 'Transport & travel', 40: 'Treatment of materials', 41: 'Education & entertainment', 42: 'IT & scientific services',
  43: 'Food & accommodation', 44: 'Medical & agricultural services', 45: 'Legal & security services',
};

const districts = [
  'Western Area Urban', 'Western Area Rural', 'Bo', 'Bombali', 'Bonthe', 'Falaba', 'Kailahun', 'Kambia',
  'Karene', 'Kenema', 'Koinadugu', 'Kono', 'Moyamba', 'Port Loko', 'Pujehun', 'Tonkolili',
];
