import 'package:intl/intl.dart';

extension DateTimeExtensions on DateTime {
  String toSmartFormat() {
    final now = DateTime.now();
    final difference = now.difference(this);

    if (difference.inSeconds < 60) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h';
    } else if (difference.inDays == 1 || (now.day - day == 1 && now.month == month && now.year == year)) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return DateFormat('EEEE').format(this);
    } else {
      return DateFormat('dd/MM/yy').format(this);
    }
  }

  String toTimeOnly() {
    return DateFormat('HH:mm').format(this);
  }
  
  String toRelativeTime() {
    final now = DateTime.now();
    final difference = now.difference(this);
    if (difference.inSeconds < 60) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'yesterday';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}
