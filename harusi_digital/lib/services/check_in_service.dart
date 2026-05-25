import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/guest_check_in_parser.dart';

enum CheckInStatus { success, alreadyCheckedIn, notFound, error }

class CheckInResult {
  final CheckInStatus status;
  final Map<String, dynamic>? guest;
  final String message;

  const CheckInResult({
    required this.status,
    this.guest,
    required this.message,
  });
}

class CheckInStats {
  final int total;
  final int checkedIn;

  const CheckInStats({required this.total, required this.checkedIn});

  int get pending => total - checkedIn;
}

class CheckInService {
  final SupabaseClient _client;

  CheckInService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  Future<CheckInStats> loadStats(String eventId) async {
    final rows = await _client
        .from('harusi_guests')
        .select('checked_in')
        .eq('event_id', eventId);

    final list = List<Map<String, dynamic>>.from(rows as List);
    var checked = 0;
    for (final row in list) {
      if (guestIsCheckedIn(row)) checked++;
    }
    return CheckInStats(total: list.length, checkedIn: checked);
  }

  Future<Map<String, dynamic>?> findGuest({
    required String eventId,
    required String input,
  }) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final token = parseGuestTokenFromInput(trimmed);

    if (token != null) {
      final byToken = await _client
          .from('harusi_guests')
          .select()
          .eq('event_id', eventId)
          .eq('guest_token', token)
          .maybeSingle();
      if (byToken != null) return Map<String, dynamic>.from(byToken);
    }

    final byQr = await _client
        .from('harusi_guests')
        .select()
        .eq('event_id', eventId)
        .eq('qr_code', trimmed)
        .maybeSingle();
    if (byQr != null) return Map<String, dynamic>.from(byQr);

    if (token != null) return null;

    final upper = trimmed.toUpperCase();
    final byTokenUpper = await _client
        .from('harusi_guests')
        .select()
        .eq('event_id', eventId)
        .eq('guest_token', upper)
        .maybeSingle();
    if (byTokenUpper != null) return Map<String, dynamic>.from(byTokenUpper);

    return null;
  }

  Future<CheckInResult> checkIn({
    required String eventId,
    required String input,
  }) async {
    try {
      final guest = await findGuest(eventId: eventId, input: input);
      if (guest == null) {
        return const CheckInResult(
          status: CheckInStatus.notFound,
          message: 'Kodi haipatikani kwa tukio hili.',
        );
      }

      final name = guest['name']?.toString() ?? 'Mgeni';
      if (guestIsCheckedIn(guest)) {
        return CheckInResult(
          status: CheckInStatus.alreadyCheckedIn,
          guest: guest,
          message: '$name tayari amecheck-in.',
        );
      }

      final now = DateTime.now().toUtc().toIso8601String();
      final updated = await _client
          .from('harusi_guests')
          .update({
            'checked_in': true,
            'checked_in_at': now,
          })
          .eq('id', guest['id'])
          .select()
          .single();

      return CheckInResult(
        status: CheckInStatus.success,
        guest: Map<String, dynamic>.from(updated),
        message: '$name amecheck-in kikamilifu!',
      );
    } catch (error) {
      return CheckInResult(
        status: CheckInStatus.error,
        message: error.toString(),
      );
    }
  }
}
