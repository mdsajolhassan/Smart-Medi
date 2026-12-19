import 'package:cloud_firestore/cloud_firestore.dart';

/// Shared Asia/Dhaka-friendly date and timestamp formatting helpers.
class DateFormatUtils {
  /// Ensures UTC instants are converted to Bangladesh Standard Time (UTC+6).
  static DateTime toDhakaTime(DateTime dt) {
    if (dt.isUtc) {
      return dt.add(const Duration(hours: 6));
    }
    return dt;
  }

  /// Formats a [DateTime] as `dd/MM/yyyy`.
  static String formatDate(DateTime? dt, {String fallback = 'Not available'}) {
    if (dt == null) return fallback;
    final d = toDhakaTime(dt);
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day/$month/${d.year}';
  }

  /// Formats a [DateTime] as `dd/MM/yyyy • hh:mm AM/PM`.
  static String formatDateTime(DateTime? dt, {String fallback = 'Not available'}) {
    if (dt == null) return fallback;
    final d = toDhakaTime(dt);
    final datePart = formatDate(d);
    final rawHour = d.hour;
    final period = rawHour >= 12 ? 'PM' : 'AM';
    final hour12 = rawHour % 12 == 0 ? 12 : rawHour % 12;
    final min = d.minute.toString().padLeft(2, '0');
    return '$datePart • ${hour12.toString().padLeft(2, '0')}:$min $period';
  }

  /// Parses Firestore [Timestamp], [DateTime], or ISO string safely into a Dhaka-adjusted [DateTime].
  static DateTime? parseTimestamp(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) {
      return raw.toDate();
    }
    if (raw is DateTime) {
      return raw;
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim());
    }
    return null;
  }

  /// Formats a Firestore timestamp or date string consistently.
  static String formatFirestoreTimestamp(
    dynamic raw, {
    bool includeTime = true,
    String fallback = 'Not available',
  }) {
    final dt = parseTimestamp(raw);
    if (dt == null) {
      if (raw is String && raw.trim().isNotEmpty) {
        return raw.trim();
      }
      return fallback;
    }
    return includeTime
        ? formatDateTime(dt, fallback: fallback)
        : formatDate(dt, fallback: fallback);
  }
}
