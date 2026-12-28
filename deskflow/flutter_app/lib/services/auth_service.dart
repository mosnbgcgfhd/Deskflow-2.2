import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/profile.dart';

/// Wraps Supabase Auth + the current user's profile (which carries
/// organization_id and role — the two things RLS keys off of).
class AuthService {
  final SupabaseClient _client = Supabase.instance.client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;

  Future<AuthResponse> signIn({required String email, required String password}) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }
  Future<void> setPresence(String status) async {
  final id = _client.auth.currentUser?.id;
  if (id == null) return;
  await _client.from('profiles').update({'presence': status}).eq('id', id);
}

  Future<void> signOut() => _client.auth.signOut();

  /// Creates a brand-new organization AND makes the calling user its Admin.
  /// This is the "Create Organization" first-run flow.
  Future<void> createOrganizationAndAdmin({
    required String orgName,
    required String fullName,
  }) async {
    if (currentUser == null) {
      throw StateError('You must be signed in to create an organization.');
    }
    final cleanOrgName = orgName.trim();
    final cleanFullName = fullName.trim();
    if (cleanOrgName.isEmpty || cleanFullName.isEmpty) {
      throw ArgumentError('Company name and full name are required.');
    }
    await _client.rpc('create_organization_with_admin', params: {
      'p_org_name': cleanOrgName,
      'p_full_name': cleanFullName,
    });
  }

  /// Accepts the invitation matching the authenticated user's verified email.
  /// Organization and role are selected exclusively by the database function.
  Future<String> acceptOrganizationInvite({required String fullName}) async {
    if (currentUser == null) {
      throw StateError('You must be signed in to accept an invitation.');
    }
    final cleanName = fullName.trim();
    if (cleanName.isEmpty) throw ArgumentError('Full name is required.');
    final result = await _client.rpc(
      'accept_organization_invite',
      params: {'p_full_name': cleanName},
    );
    if (result == null || result.toString().isEmpty) {
      throw StateError('The invitation was accepted but no organization was returned.');
    }
    return result.toString();
  }

  Future<Profile> fetchMyProfile() async {
    final userId = currentUser!.id;
    final row = await _client.from('profiles').select().eq('id', userId).single();
    return Profile.fromMap(row);
  }
}
