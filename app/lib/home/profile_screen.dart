import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'public_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final username = TextEditingController();
  final displayName = TextEditingController();
  final bio = TextEditingController();
  final website = TextEditingController();
  bool loading = true;
  bool saving = false;
  bool uploadingAvatar = false;
  bool uploadingCover = false;
  String? avatarUrl;
  String? avatarPath;
  String? coverUrl;
  String? coverPath;
  String? error;

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { username.dispose(); displayName.dispose(); bio.dispose(); website.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final id = Supabase.instance.client.auth.currentUser!.id;
      final data = await Supabase.instance.client.from('profiles')
        .select('username,display_name,bio,website_url,avatar_path,cover_path').eq('id', id).single();
      username.text = (data['username'] ?? '').toString();
      displayName.text = (data['display_name'] ?? '').toString();
      bio.text = (data['bio'] ?? '').toString();
      website.text = (data['website_url'] ?? '').toString();
      avatarPath = data['avatar_path']?.toString();
      coverPath = data['cover_path']?.toString();
      if (coverPath != null && coverPath!.isNotEmpty) {
        coverUrl = await Supabase.instance.client.storage.from('nexora-media').createSignedUrl(coverPath!, 3600);
      }
      if (avatarPath != null && avatarPath!.isNotEmpty) {
        avatarUrl = await Supabase.instance.client.storage
            .from('nexora-media').createSignedUrl(avatarPath!, 3600);
      }
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> chooseProfileImage() async {
    if (uploadingAvatar) return;
    setState(() { uploadingAvatar = true; error = null; });
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200, imageQuality: 86,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
        throw Exception('Choose an image smaller than 8 MB.');
      }
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final extension = picked.name.contains('.') ? picked.name.split('.').last.toLowerCase() : 'jpg';
      final safeExtension = ['jpg', 'jpeg', 'png', 'webp'].contains(extension) ? extension : 'jpg';
      final contentType = safeExtension == 'png' ? 'image/png' : safeExtension == 'webp' ? 'image/webp' : 'image/jpeg';
      final newPath = '$userId/profile/avatar-${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
      await Supabase.instance.client.storage.from('nexora-media').uploadBinary(
        newPath, bytes,
        fileOptions: FileOptions(contentType: contentType, upsert: false),
      );
      await Supabase.instance.client.from('profiles').update({
        'avatar_path': newPath,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', userId);
      final signed = await Supabase.instance.client.storage
          .from('nexora-media').createSignedUrl(newPath, 3600);
      final previous = avatarPath;
      if (mounted) setState(() { avatarPath = newPath; avatarUrl = signed; });
      if (previous != null && previous.isNotEmpty && previous != newPath) {
        try { await Supabase.instance.client.storage.from('nexora-media').remove([previous]); } catch (_) {}
      }
    } catch (e) {
      if (mounted) setState(() => error = 'Could not update profile photo: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => uploadingAvatar = false);
    }
  }


  Future<void> chooseCoverImage() async {
    if (uploadingCover) return;
    setState(() { uploadingCover = true; error = null; });
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 2200, maxHeight: 1200, imageQuality: 88,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
        throw Exception('Choose a cover image smaller than 10 MB.');
      }
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final extension = picked.name.contains('.') ? picked.name.split('.').last.toLowerCase() : 'jpg';
      final safeExtension = ['jpg', 'jpeg', 'png', 'webp'].contains(extension) ? extension : 'jpg';
      final contentType = safeExtension == 'png' ? 'image/png' : safeExtension == 'webp' ? 'image/webp' : 'image/jpeg';
      final newPath = '$userId/profile/cover-${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
      await Supabase.instance.client.storage.from('nexora-media').uploadBinary(
        newPath, bytes,
        fileOptions: FileOptions(contentType: contentType, upsert: false),
      );
      await Supabase.instance.client.from('profiles').update({
        'cover_path': newPath,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', userId);
      final signed = await Supabase.instance.client.storage.from('nexora-media').createSignedUrl(newPath, 3600);
      final previous = coverPath;
      if (mounted) setState(() { coverPath = newPath; coverUrl = signed; });
      if (previous != null && previous.isNotEmpty && previous != newPath) {
        try { await Supabase.instance.client.storage.from('nexora-media').remove([previous]); } catch (_) {}
      }
    } catch (e) {
      if (mounted) setState(() => error = 'Could not update cover photo: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => uploadingCover = false);
    }
  }

  Future<void> save() async {
    final handle = username.text.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    final name = displayName.text.trim();
    if (!RegExp(r'^[a-z0-9_.]{3,30}$').hasMatch(handle)) {
      setState(() => error = 'Username must be 3–30 letters, numbers, dots or underscores.');
      return;
    }
    final websiteValue = website.text.trim();
    final normalizedWebsite = websiteValue.isEmpty ? null : (websiteValue.startsWith('https://') || websiteValue.startsWith('http://') ? websiteValue : 'https://$websiteValue');
    final websiteUri = normalizedWebsite == null ? null : Uri.tryParse(normalizedWebsite);
    if (name.length < 2 || name.length > 60 || bio.text.length > 160 ||
        (normalizedWebsite != null && (websiteUri == null || !websiteUri.hasAuthority || websiteUri.host.isEmpty || normalizedWebsite.length > 2048))) {
      setState(() => error = 'Check your display name, bio length and website link.');
      return;
    }
    setState(() { saving = true; error = null; });
    try {
      await Supabase.instance.client.from('profiles').update({
        'username': handle, 'display_name': name, 'bio': bio.text.trim(), 'website_url': normalizedWebsite,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', Supabase.instance.client.auth.currentUser!.id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated.')));
    } on PostgrestException catch (e) {
      if (mounted) setState(() => error = e.code == '23505' ? 'That username is already in use.' : e.message);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Profile'), actions: [
      IconButton(
        tooltip: 'View public profile',
        onPressed: () {
          final id = Supabase.instance.client.auth.currentUser?.id;
          if (id != null) {
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => PublicProfileScreen(userId: id),
            ));
          }
        },
        icon: const Icon(Icons.open_in_new),
      ),
    ]),
    body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(20), children: [
      Stack(alignment: Alignment.bottomRight, children: [
        Container(height: 172, width: double.infinity, decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
          image: coverUrl == null ? null : DecorationImage(image: NetworkImage(coverUrl!), fit: BoxFit.cover),
        ), child: coverUrl == null ? Center(child: Icon(Icons.panorama_outlined, size: 44, color: Theme.of(context).colorScheme.onSurfaceVariant)) : null),
        Padding(padding: const EdgeInsets.all(10), child: FilledButton.tonalIcon(
          onPressed: uploadingCover ? null : chooseCoverImage,
          icon: uploadingCover ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo_camera_outlined),
          label: Text(uploadingCover ? 'Uploading...' : 'Change cover'),
        )),
      ]),
      const SizedBox(height: 18),
      Center(child: Column(children: [
        Container(width: 96, height: 96, decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant, width: 2),
        ), child: ClipOval(child: avatarUrl == null
          ? ColoredBox(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: Center(child: Icon(Icons.person_outline, size: 42, color: Theme.of(context).colorScheme.onSurfaceVariant)))
          : Image.network(avatarUrl!, width: 96, height: 96, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => ColoredBox(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: Center(child: Icon(Icons.person_outline, size: 42, color: Theme.of(context).colorScheme.onSurfaceVariant)))),
        )),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: uploadingAvatar ? null : chooseProfileImage,
          icon: uploadingAvatar ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.photo_camera_outlined),
          label: Text(uploadingAvatar ? 'Uploading photo...' : 'Change profile photo'),
        ),
      ])),
      const SizedBox(height: 20),
      NexoraInputField(controller: displayName, decoration: const InputDecoration(labelText: 'Display name', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      NexoraInputField(controller: username, decoration: const InputDecoration(labelText: 'Username', prefixText: '@', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      NexoraInputField(controller: bio, minLines: 3, maxLines: 4, maxLength: 160,
        decoration: const InputDecoration(labelText: 'About you / Bio', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      NexoraInputField(controller: website, keyboardType: TextInputType.url,
        decoration: const InputDecoration(labelText: 'Website or external link', hintText: 'yourwebsite.com', prefixIcon: Icon(Icons.link), border: OutlineInputBorder())),
      const SizedBox(height: 14),
      FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving...' : 'Save profile')),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
    ]),
  );
}
