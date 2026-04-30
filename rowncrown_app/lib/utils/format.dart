String formatDuration(int totalSeconds) {
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;
  if (h > 0) {
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatPace(double secondsPerKm) {
  final min = secondsPerKm ~/ 60;
  final sec = (secondsPerKm % 60).round();
  return "$min:${sec.toString().padLeft(2, '0')}/km";
}

String formatKm(double meters) {
  final km = meters / 1000;
  if (km >= 100) return '${km.toStringAsFixed(0)} km';
  if (km >= 10)  return '${km.toStringAsFixed(1)} km';
  return '${km.toStringAsFixed(2)} km';
}

/// Formats a DateTime as "Mon 31 Mar" style
String formatDate(DateTime dt) {
  const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  const days   = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
  final local  = dt.toLocal();
  final day    = days[local.weekday - 1];
  final month  = months[local.month - 1];
  return '$day ${local.day} $month';
}
