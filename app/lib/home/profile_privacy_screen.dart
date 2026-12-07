import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/online_presence_service.dart';

class ProfilePrivacyScreen extends StatefulWidget {
  const ProfilePrivacyScreen({super.key});
  @override
  State<ProfilePrivacyScreen> createState() => _ProfilePrivacyScreenState();
}

class _ProfilePrivacyScreenState extends State<ProfilePrivacyScreen> {
  final db = Supabase.instance.client;
  final picker = ImagePicker();
  bool loading = true, saving = false, uploading = false;
  bool privateAccount = false, messageRequests = true, onlineStatus = true, readReceipts = true;
  String feed = 'for_you', theme = 'classic';
  String? coverPath, coverUrl, error, oldCoverPath;
  List<Map<String, dynamic>> blocked = [], ownPosts = [], incomingRequests = [];
  final Set<String> pinned = {};

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final uid = db.auth.currentUser!.id;
      final row = await db.from('user_preferences').select().eq('user_id', uid).maybeSingle();
      if (row != null) {
        privateAccount = row['account_private'] == true;
        messageRequests = row['allow_message_requests'] != false;
        onlineStatus = row['show_online_status'] != false;
        readReceipts = row['read_receipts_enabled'] != false;
        feed = (row['feed_preference'] ?? 'for_you').toString();
        theme = (row['profile_theme'] ?? 'classic').toString();
        coverPath = row['profile_cover_path']?.toString();
      }
      if (coverPath != null && coverPath!.isNotEmpty) {
        coverUrl = await db.storage.from('nexora-media').createSignedUrl(coverPath!, 1800);
      }
      final postRows = await db.from('posts').select('id,body,created_at')
        .eq('author_user_id', uid).order('created_at', ascending: false).limit(30);
      ownPosts = List<Map<String, dynamic>>.from(postRows);
      if (row != null) pinned.addAll(List<dynamic>.from(row['pinned_post_ids'] ?? []).map((v) => v.toString()));
      final rows = await db.from('blocked_users').select('blocked_user_id')
        .eq('blocker_user_id', uid).order('created_at', ascending: false);
      blocked = List<Map<String, dynamic>>.from(rows);
      final requests = await db.from('follow_requests').select('id,requester_user_id,created_at')
        .eq('target_user_id', uid).eq('status', 'pending').order('created_at', ascending: false);
      incomingRequests = List<Map<String, dynamic>>.from(requests);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> save() async {
    setState(() { saving = true; error = null; });
    try {
      final uid = db.auth.currentUser!.id;
      await db.from('user_preferences').upsert({
        'user_id': uid, 'account_private': privateAccount,
        'allow_message_requests': messageRequests, 'show_online_status': onlineStatus,
        'read_receipts_enabled': readReceipts, 'feed_preference': feed,
        'profile_theme': theme, 'profile_cover_path': coverPath,
        'pinned_post_ids': pinned.toList(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id');
      await OnlinePresenceService.instance.refresh();
      await db.from('profiles').update({
        'cover_path': coverPath, 'profile_theme': theme, 'account_private': privateAccount,
        'pinned_post_ids': pinned.toList(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', uid);
      if (oldCoverPath != null && oldCoverPath != coverPath) {
        try { await db.storage.from('nexora-media').remove([oldCoverPath!]); } catch (_) {}
        oldCoverPath = null;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Privacy and profile preferences saved.')),
        );
      }
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => saving = false); }
  }

  Future<void> chooseCover() async {
    setState(() { uploading = true; error = null; });
    try {
      final file = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1800, maxHeight: 1000, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) throw Exception('Choose an image under 10 MB.');
      final uid = db.auth.currentUser!.id;
      final path = '$uid/profile/cover-${DateTime.now().microsecondsSinceEpoch}.jpg';
      await db.storage.from('nexora-media').uploadBinary(path, bytes,
        fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false));
      final previous = coverPath;
      final signed = await db.storage.from('nexora-media').createSignedUrl(path, 1800);
      if (mounted) {
        setState(() {
          oldCoverPath ??= previous;
          coverPath = path;
          coverUrl = signed;
        });
      }
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => uploading = false); }
  }

  Future<void> handleRequest(Map<String, dynamic> request, bool accept) async {
    try {
      final id = request['id'].toString();
      final requester = request['requester_user_id'].toString();
      await db.from('follow_requests').update({
        'status': accept ? 'accepted' : 'declined',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id).eq('target_user_id', db.auth.currentUser!.id);
      if (accept) {
        await db.from('follows').upsert({
          'follower_user_id': db.auth.currentUser!.id,
          'followed_user_id': requester,
        }, onConflict: 'follower_user_id,followed_user_id');
      }
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> unblock(String id) async {
    try {
      await db.from('blocked_users').delete()
        .eq('blocker_user_id', db.auth.currentUser!.id).eq('blocked_user_id', id);
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile & Privacy')),
    body: loading ? const Center(child: CircularProgressIndicator()) : ListView(
      padding: const EdgeInsets.all(20), children: [
        const Text('Profile appearance', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(height: 140,
          child: coverUrl == null ? const ColoredBox(color: Color(0xFF17191F), child: Center(child: Text('Profile cover image')))
            : Image.network(coverUrl!, fit: BoxFit.cover, width: double.infinity))),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: uploading ? null : chooseCover,
          icon: const Icon(Icons.wallpaper_outlined), label: Text(uploading ? 'Uploading...' : 'Change cover image')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: theme, decoration: const InputDecoration(labelText: 'Profile theme', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'classic', child: Text('Classic black')),
            DropdownMenuItem(value: 'silver', child: Text('Silver')),
            DropdownMenuItem(value: 'midnight', child: Text('Midnight')),
            DropdownMenuItem(value: 'violet', child: Text('Violet')),
          ], onChanged: (v) { if (v != null) setState(() => theme = v); }),
        const SizedBox(height: 24),
        const Text('Feed preference', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'for_you', label: Text('For You')),
            ButtonSegment(value: 'following', label: Text('Following')),
            ButtonSegment(value: 'latest', label: Text('Latest')),
          ], selected: {feed}, onSelectionChanged: (v) => setState(() => feed = v.first),
        ),
        const SizedBox(height: 6),
        Text('For You ranks recent posts using engagement and recency, with a boost for accounts you follow. Latest stays chronological.',
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 24),
        const Text('Pinned posts', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Choose up to three posts to feature near the top of your profile.',
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        if (ownPosts.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('Your posts will appear here.')),
        ...ownPosts.map((post) => CheckboxListTile(
          contentPadding: EdgeInsets.zero, value: pinned.contains(post['id'].toString()),
          title: Text((post['body'] ?? 'Media post').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
          onChanged: (value) => setState(() {
            final id = post['id'].toString();
            if (value == true) {
              if (pinned.length < 3) {
                pinned.add(id);
              } else {
                error = 'You can pin up to three posts.';
              }
            } else {
              pinned.remove(id);
            }
          }),
        )),
        const SizedBox(height: 24),
        const Text('Privacy controls', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Private account'),
          subtitle: const Text('Private posts, stories and videos require an approved follow request.'),
          value: privateAccount, onChanged: (v) => setState(() => privateAccount = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Allow new direct messages'),
          subtitle: const Text('If disabled, only people you follow can start a direct conversation.'),
          value: messageRequests, onChanged: (v) => setState(() => messageRequests = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show online status'),
          subtitle: const Text('Control whether your online presence is shared with people you connect with.'),
          value: onlineStatus, onChanged: (v) => setState(() => onlineStatus = v)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Read receipts'),
          value: readReceipts, onChanged: (v) => setState(() => readReceipts = v)),
        const SizedBox(height: 12),
        FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving...' : 'Save preferences')),
        const SizedBox(height: 28),
        const Text('Follow requests', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        if (incomingRequests.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('No pending requests.')),
        ...incomingRequests.map((request) => Card(child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: const CircleAvatar(child: Icon(Icons.person_outline)),
          title: Text(request['requester_user_id'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: const Text('Wants to follow your private account'),
          trailing: Wrap(spacing: 2, children: [
            IconButton(tooltip: 'Accept', onPressed: () => handleRequest(request, true), icon: const Icon(Icons.check_circle_outline)),
            IconButton(tooltip: 'Decline', onPressed: () => handleRequest(request, false), icon: const Icon(Icons.close)),
          ]),
        ))),
        const SizedBox(height: 28),
        const Text('Blocked accounts', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        if (blocked.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('You have not blocked anyone.')),
        ...blocked.map((row) => ListTile(
          contentPadding: EdgeInsets.zero, leading: const Icon(Icons.person_off_outlined),
          title: Text(row['blocked_user_id'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: TextButton(onPressed: () => unblock(row['blocked_user_id'].toString()), child: const Text('Unblock')),
        )),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ],
    ),
  );
}
