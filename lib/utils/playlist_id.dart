/// Parses a playlist id or music.youtube.com / youtube.com playlist URL.
String? parsePlaylistId(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  final uri = Uri.tryParse(trimmed);
  if (uri != null && uri.hasScheme) {
    final list = uri.queryParameters['list'];
    if (list != null && list.isNotEmpty) return list;
  }

  var id = trimmed;
  if (id.startsWith('VL')) {
    id = id.substring(2);
  }
  if (RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
    return id;
  }
  return null;
}
