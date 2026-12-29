import 'dart:typed_data';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/document.dart';
import 'activity_service.dart';

class DocumentService {
  final SupabaseClient _client = Supabase.instance.client;
  final ActivityService _activityService = ActivityService();

  static const bucket = 'documents';
  final Uuid _uuid = Uuid();

  Future<List<AppDocument>> fetchForProject(String projectId) async {
    final rows = await _client
        .from('documents')
        .select()
        .eq('project_id', projectId)
        .order('uploaded_at', ascending: false);
    return (rows as List).map((r) => AppDocument.fromMap(r)).toList();
  }

  /// Uploads real file bytes to the org-scoped Storage path
  /// `{organization_id}/{project_id}/{fileName}`, then records the row
  /// in `documents` and writes an Activity Log entry — matching the
  /// spec's "every file has an uploader, date, project" requirement.
  Future<AppDocument> upload({
    required String organizationId,
    required String projectId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('You must be signed in to upload documents.');
    if (bytes.isEmpty) throw ArgumentError('The selected file is empty.');

    final cleanName = _safeFileName(fileName);
    final storagePath = '$organizationId/$projectId/${_uuid.v4()}_$cleanName';
    var uploaded = false;

    try {
      await _client.storage.from(bucket).uploadBinary(storagePath, bytes);
      uploaded = true;

      final row = await _client
          .from('documents')
          .insert({
            'organization_id': organizationId,
            'project_id': projectId,
            'file_name': cleanName,
            'storage_path': storagePath,
            'uploaded_by': user.id,
          })
          .select()
          .single();

      // Activity logging is best-effort: it must not turn a successful
      // upload into a reported failure or cause the user to retry it.
      try {
        await _activityService.log(
          organizationId: organizationId,
          action: 'uploaded_document',
          targetType: 'document',
          targetId: row['id'] as String,
          metadata: {'file_name': cleanName},
        );
      } catch (_) {}

      return AppDocument.fromMap(row);
    } catch (_) {
      if (uploaded) {
        try {
          await _client.storage.from(bucket).remove([storagePath]);
        } catch (_) {
          // Preserve the original database/upload error.
        }
      }
      rethrow;
    }
  }

  String _safeFileName(String input) {
    final leaf = input.replaceAll('\\', '/').split('/').last.trim();
    final safe = leaf.replaceAll(RegExp(r'[\x00-\x1F]'), '');
    if (safe.isEmpty || safe == '.' || safe == '..') {
      throw ArgumentError('Invalid file name.');
    }
    return safe.length > 180 ? safe.substring(safe.length - 180) : safe;
  }

  /// Signed URL so the file can actually be opened/downloaded — the
  /// bucket is private, so a raw public URL won't work.
  Future<String> getDownloadUrl(String storagePath) async {
    return _client.storage.from(bucket).createSignedUrl(storagePath, 60 * 10);
  }

  Future<void> delete(AppDocument doc) async {
    // Supabase Storage and Postgres are separate services, so this is not a
    // cross-service transaction. Keep the DB row until Storage confirms removal.
    await _client.storage.from(bucket).remove([doc.storagePath]);
    final deleted = await _client.from('documents').delete().eq('id', doc.id).select('id');
    if ((deleted as List).isEmpty) {
      throw StateError('The file object was removed, but its database record was not deleted. Refresh and contact an administrator if it remains listed.');
    }
    try {
      await _activityService.log(
        organizationId: (await _client.from('profiles').select('organization_id').eq('id', _client.auth.currentUser!.id).single())['organization_id'] as String,
        action: 'deleted_document',
        targetType: 'document',
        targetId: doc.id,
        metadata: {'file_name': doc.fileName},
      );
    } catch (_) {}
  }
}
