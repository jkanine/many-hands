import 'package:intl/intl.dart';

/// Up to 10 digits. Drops a leading 1 (country code), like the website.
String phoneDigits(String value) {
  var d = value.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('1')) d = d.substring(1);
  return d.length > 10 ? d.substring(0, 10) : d;
}

/// Formats as (555) 123-4567, the only shape the database rules accept.
String formatPhone(String value) {
  final d = phoneDigits(value);
  if (d.isEmpty) return '';
  if (d.length <= 3) return '($d';
  if (d.length <= 6) return '(${d.substring(0, 3)}) ${d.substring(3)}';
  return '(${d.substring(0, 3)}) ${d.substring(3, 6)}-${d.substring(6)}';
}

String isoOf(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String todayIso() => isoOf(DateTime.now());

/// "Due today" or "Overdue by 3 days" for a YYYY-MM-DD string.
String dueLabel(String? iso) {
  if (iso == null) return '';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final now = DateTime.now();
  final diff = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (diff == 0) return 'Due today';
  if (diff == 1) return 'Due tomorrow';
  if (diff == -1) return 'Overdue by 1 day';
  if (diff < 0) return 'Overdue by ${-diff} days';
  return 'Due ${DateFormat.MMMd().format(d)}';
}

bool isOverdue(String? iso, bool finished) => iso != null && !finished && iso.compareTo(todayIso()) < 0;

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}
