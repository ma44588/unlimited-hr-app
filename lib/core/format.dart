/// Arabic date/time formatting with Latin digits, like the prototype.
const _days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

DateTime? parseDt(dynamic v) {
  if (v == null || v == false || v == '') return null;
  final s = v.toString();
  final d = DateTime.tryParse(s.endsWith('Z') || s.contains('+') ? s : '${s}Z');
  return d?.toLocal();
}

String dayName(DateTime d) => _days[d.weekday - 1];
String fullDate(DateTime d) => '${dayName(d)}، ${d.day} ${months[d.month - 1]} ${d.year}';
String shortDate(DateTime d) => '${d.day} ${months[d.month - 1]}';

String time12(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'ص' : 'م'}';
}

String clock(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';
}

String hm(Duration d) => '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')}';

String hoursStr(num h) => hm(Duration(minutes: (h * 60).round()));

String money(num v, {int digits = 0}) {
  final s = v.toStringAsFixed(digits);
  final parts = s.split('.');
  final buf = StringBuffer();
  final n = parts[0];
  for (var i = 0; i < n.length; i++) {
    if (i > 0 && (n.length - i) % 3 == 0) buf.write(',');
    buf.write(n[i]);
  }
  return parts.length > 1 ? '$buf.${parts[1]}' : buf.toString();
}

String greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'صباح الخير';
  if (h < 18) return 'مساء الخير';
  return 'مساء النور';
}

String initials(String name) {
  final p = name.trim().split(RegExp(r'\s+'));
  if (p.isEmpty || p.first.isEmpty) return '؟';
  return p.length == 1 ? p.first.substring(0, 1) : '${p.first.substring(0, 1)}${p.last.substring(0, 1)}';
}
