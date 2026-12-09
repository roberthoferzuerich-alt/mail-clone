const List<String> _germanMonths = [
  'Jan.',
  'Feb.',
  'Mär.',
  'Apr.',
  'Mai',
  'Juni',
  'Juli',
  'Aug.',
  'Sept.',
  'Okt.',
  'Nov.',
  'Dez.',
];

String formatEmailListDate(String? isoString, {DateTime? now}) {
  if (isoString == null || isoString.isEmpty) return '';
  final date = DateTime.tryParse(isoString);
  if (date == null) return '';

  final reference = now ?? DateTime.now();
  final localDate = date.toLocal();

  if (localDate.year == reference.year &&
      localDate.month == reference.month &&
      localDate.day == reference.day) {
    final hour = localDate.hour.toString().padLeft(2, '0');
    final minute = localDate.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  if (localDate.year == reference.year) {
    return '${localDate.day}. ${_germanMonths[localDate.month - 1]}';
  }

  final day = localDate.day.toString().padLeft(2, '0');
  final month = localDate.month.toString().padLeft(2, '0');
  return '$day.$month.${localDate.year}';
}

String formatEmailDateTime(String? isoString) {
  if (isoString == null || isoString.isEmpty) return '';
  final date = DateTime.tryParse(isoString);
  if (date == null) return '';
  final localDate = date.toLocal();
  final hour = localDate.hour.toString().padLeft(2, '0');
  final minute = localDate.minute.toString().padLeft(2, '0');
  return '${localDate.day}.${localDate.month}.${localDate.year} $hour:$minute';
}

String dateGroupLabel(DateTime? date, {DateTime? now}) {
  if (date == null) return 'Nachrichten';
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final local = date.toLocal();
  final target = DateTime(local.year, local.month, local.day);
  final diffDays = today.difference(target).inDays;

  if (diffDays <= 0) return 'Heute';
  if (diffDays == 1) return 'Gestern';
  if (diffDays < 7) return 'Diese Woche';
  if (diffDays < 14) return 'Letzte Woche';
  return 'Älter';
}
