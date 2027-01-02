String? getStringFromTafsirFromDb(
  Map? data, {
  bool returnAyahKeyIfLinked = true,
}) {
  if (data == null) return null;
  try {
    final String? text = data["text"] as String?;
    if (text == null) return null;

    final parts = text.split(":");
    final isLinkedAyahKey =
        parts.length == 2 &&
        int.tryParse(parts[0]) != null &&
        int.tryParse(parts[1]) != null;
    if (isLinkedAyahKey) {
      return returnAyahKeyIfLinked ? text : null;
    }
    return text;
  } catch (_) {
    return null;
  }
}
