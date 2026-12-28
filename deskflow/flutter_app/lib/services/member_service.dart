import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/profile.dart';

class MemberService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<Profile>> fetchOrgMembers() async {
    final rows = await _client.from('profiles').select().order('full_name');
    return (rows as List).map((r) => Profile.fromMap(r)).toList();
  }

  Future<Map<String, String>> fetchNameMap() async {
    final members = await fetchOrgMembers();
    return {for (final m in members) m.id: m.fullName};
  }

  /// Creates a pending invitation and sends its email.
  /// If email delivery fails, the pending row is removed to avoid stale invites.
  Future<void> inviteEmployee({
    required String email,
    required String fullName,
    required String role,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('You must be signed in to invite employees.');

    final normalizedEmail = email.trim().toLowerCase();
    final normalizedName = fullName.trim();
    if (normalizedEmail.isEmpty || normalizedName.isEmpty) {
      throw ArgumentError('Name and email are required.');
    }
    if (role != 'manager' && role != 'employee') {
      throw ArgumentError.value(role, 'role', 'Only manager or employee can be invited.');
    }

    final response = await _client.functions.invoke(
      'invite-user',
      body: {
        'email': normalizedEmail,
        'full_name': normalizedName,
        'role': role,
      },
    );
    final responseData = response.data;
    if (response.status < 200 || response.status >= 300 || responseData is! Map) {
      throw StateError('The invitation service returned an invalid response.');
    }
    final inviteId = responseData['invite_id']?.toString();
    if (inviteId == null || inviteId.isEmpty || responseData['email_sent'] != true) {
      final message = responseData['error']?.toString();
      throw StateError(message?.isNotEmpty == true
          ? message!
          : 'The invitation email was not sent.');
    }
  }

}