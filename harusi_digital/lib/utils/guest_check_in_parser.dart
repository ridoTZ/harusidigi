/// Parses scanned QR text or typed codes into a guest_token lookup value.
String? parseGuestTokenFromInput(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  final uri = Uri.tryParse(trimmed);
  if (uri != null) {
    final guest = uri.queryParameters['guest'];
    if (guest != null && guest.trim().isNotEmpty) {
      return guest.trim().toUpperCase();
    }
  }

  final guestMatch = RegExp(r'[?&]guest=([^&\s#]+)', caseSensitive: false).firstMatch(trimmed);
  if (guestMatch != null) {
    return guestMatch.group(1)!.trim().toUpperCase();
  }

  if (RegExp(r'^[A-Za-z0-9]{5,16}$').hasMatch(trimmed)) {
    return trimmed.toUpperCase();
  }

  return null;
}

bool guestIsCheckedIn(Map<String, dynamic> guest) {
  final value = guest['checked_in'];
  if (value is bool) return value;
  if (value is String) return value.toLowerCase() == 'true';
  return false;
}
