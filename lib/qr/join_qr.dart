/// Extrae el código de sala (p. ej. TURN-POET) del texto de un QR.
///
/// El QR del "TV Display" suele ser una URL; como no conocemos su formato exacto,
/// se prueban varias formas, de más a menos fiable:
///   1) parámetros de la URL (?code=, ?room=, ?join=...)
///   2) el último segmento de la ruta (/join/TURN-POET)
///   3) cualquier trozo con forma XXXX-XXXX (se toma el último)
///   4) 8 letras seguidas (TURNPOET) → TURN-POET
String? extractRoomCode(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final full = RegExp(r'^[A-Za-z0-9]{4}-[A-Za-z0-9]{4}$');
  final inText = RegExp(r'[A-Za-z0-9]{4}-[A-Za-z0-9]{4}');

  final uri = Uri.tryParse(text);
  if (uri != null && uri.hasScheme) {
    for (final key in const ['code', 'room', 'join', 'game', 'c', 'r']) {
      final v = uri.queryParameters[key]?.trim();
      if (v != null && full.hasMatch(v)) return v.toUpperCase();
    }
    final segments = uri.pathSegments.where((e) => e.isNotEmpty).toList();
    if (segments.isNotEmpty && full.hasMatch(segments.last)) {
      return segments.last.toUpperCase();
    }
    if (uri.fragment.isNotEmpty) {
      final f = inText.allMatches(uri.fragment).toList();
      if (f.isNotEmpty) return f.last.group(0)!.toUpperCase();
    }
  }

  if (full.hasMatch(text)) return text.toUpperCase();
  final matches = inText.allMatches(text).toList();
  if (matches.isNotEmpty) return matches.last.group(0)!.toUpperCase();

  if (RegExp(r'^[A-Za-z]{8}$').hasMatch(text)) {
    return '${text.substring(0, 4)}-${text.substring(4)}'.toUpperCase();
  }
  return null;
}
