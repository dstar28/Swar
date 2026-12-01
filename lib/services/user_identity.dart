import 'package:supabase_flutter/supabase_flutter.dart';

String currentUserDisplayName() {
  final user = Supabase.instance.client.auth.currentUser;
  final metadataName = user?.userMetadata?['full_name'];
  if (metadataName is String && metadataName.trim().isNotEmpty) {
    return metadataName.trim();
  }

  final email = user?.email;
  if (email != null && email.contains('@')) {
    final emailName = email.split('@').first.trim();
    if (emailName.isNotEmpty) return emailName;
  }

  return 'साधक';
}

String userAvatarInitial(String name) {
  final trimmedName = name.trim();
  if (trimmedName.isEmpty) return 'स्व';
  return String.fromCharCode(trimmedName.runes.first).toUpperCase();
}
