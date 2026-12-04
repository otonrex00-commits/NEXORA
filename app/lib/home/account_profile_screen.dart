import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'profile_screen.dart';
import 'public_profile_screen.dart';
import 'identity_screen.dart';
import 'pages_screen.dart';
import 'events_screen.dart';
import 'security_center_screen.dart';
import 'my_library_screen.dart';
import 'creator_analytics_screen.dart';
import 'profile_privacy_screen.dart';
import 'story_highlights_screen.dart';
import 'support_screen.dart';
import 'stream_screen.dart';
import '../../theme/theme_settings_screen.dart';

class AccountProfileScreen extends StatefulWidget {
  const AccountProfileScreen({super.key});
  @override
  State<AccountProfileScreen> createState() => _AccountProfileScreenState();
}

class _AccountProfileScreenState extends State<AccountProfileScreen> {
  final db = Supabase.instance.client;
  Map<String, dynamic>? profile;
  List<Map<String, dynamic>> posts = [];
  String? avatarUrl;
  int followers = 0, following = 0, likes = 0;
  bool loading = true;
  String? error;
  int tab = 0;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final uid = db.auth.currentUser!.id;
      profile = Map<String, dynamic>.from(await db.from('profiles')
        .select('id,username,display_name,bio,avatar_path')
        .eq('id', uid).single());
      final results = await Future.wait([
        db.from('follows').select('follower_user_id').eq('followed_user_id', uid),
        db.from('follows').select('followed_user_id').eq('follower_user_id', uid),
        db.from('posts').select('id,body,media_paths,created_at')
          .eq('author_user_id', uid).order('created_at', ascending: false).limit(60),
      ]);
      followers = (results[0] as List).length;
      following = (results[1] as List).length;
      posts = List<Map<String, dynamic>>.from(results[2] as List);
      final ids = posts.map((p) => p['id'].toString()).toList();
      if (ids.isNotEmpty) {
        final reactions = await db.from('post_reactions').select('post_id').inFilter('post_id', ids);
        likes = (reactions as List).length;
      } else { likes = 0; }
      final path = profile?['avatar_path']?.toString();
      avatarUrl = path == null || path.isEmpty ? null
        : await db.storage.from('nexora-media').createSignedUrl(path, 3600);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() => loading = false); }
  }

  void openMenu(String value) {
    Widget? page;
    switch (value) {
      case 'edit': page = const ProfileScreen(); break;
      case 'public':
        final uid = db.auth.currentUser?.id;
        if (uid != null) page = PublicProfileScreen(userId: uid);
        break;
      case 'identity': page = const IdentityScreen(); break;
      case 'pages': page = const PagesScreen(); break;
      case 'events': page = const EventsScreen(); break;
      case 'security': page = const SecurityCenterScreen(); break;
      case 'library': page = const MyLibraryScreen(); break;
      case 'analytics': page = const CreatorAnalyticsScreen(); break;
      case 'privacy': page = const ProfilePrivacyScreen(); break;
      case 'highlights': page = const StoryHighlightsScreen(); break;
      case 'themes': page = const ThemeSettingsScreen(); break;
      case 'support': page = const SupportScreen(); break;
      case 'stream': page = const StreamScreen(); break;
      case 'signout':
        db.auth.signOut();
        return;
    }
    if (page != null) Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page!)).then((_) {
      if (mounted) load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = (profile?['display_name'] ?? 'NEXORA member').toString();
    final handle = (profile?['username'] ?? '').toString();
    return Scaffold(
      appBar: AppBar(
        title: Text(handle.isEmpty ? 'Profile' : '@$handle'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Account menu',
            icon: const Icon(Icons.menu_rounded),
            onSelected: openMenu,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: ListTile(dense: true, leading: Icon(Icons.edit_outlined), title: Text('Edit profile'))),
              PopupMenuItem(value: 'public', child: ListTile(dense: true, leading: Icon(Icons.open_in_new), title: Text('View public profile'))),
              PopupMenuDivider(),
              PopupMenuItem(value: 'identity', child: ListTile(dense: true, leading: Icon(Icons.badge_outlined), title: Text('Identity switcher'))),
              PopupMenuItem(value: 'pages', child: ListTile(dense: true, leading: Icon(Icons.flag_outlined), title: Text('Pages'))),
              PopupMenuItem(value: 'events', child: ListTile(dense: true, leading: Icon(Icons.event_outlined), title: Text('Events'))),
              PopupMenuItem(value: 'security', child: ListTile(dense: true, leading: Icon(Icons.shield_outlined), title: Text('Security center'))),
              PopupMenuItem(value: 'library', child: ListTile(dense: true, leading: Icon(Icons.bookmarks_outlined), title: Text('My library'))),
              PopupMenuItem(value: 'analytics', child: ListTile(dense: true, leading: Icon(Icons.insights_outlined), title: Text('Creator analytics'))),
              PopupMenuItem(value: 'stream', child: ListTile(dense: true, leading: Icon(Icons.play_circle_outline), title: Text('Videos & Stream'))),
              PopupMenuItem(value: 'privacy', child: ListTile(dense: true, leading: Icon(Icons.lock_outline), title: Text('Profile & privacy'))),
              PopupMenuItem(value: 'highlights', child: ListTile(dense: true, leading: Icon(Icons.auto_awesome_outlined), title: Text('Story highlights'))),
              PopupMenuItem(value: 'themes', child: ListTile(dense: true, leading: Icon(Icons.palette_outlined), title: Text('Themes'))),
              PopupMenuItem(value: 'support', child: ListTile(dense: true, leading: Icon(Icons.help_outline), title: Text('Help & support'))),
              PopupMenuDivider(),
              PopupMenuItem(value: 'signout', child: ListTile(dense: true, leading: Icon(Icons.logout), title: Text('Sign out'))),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: loading ? const Center(child: CircularProgressIndicator())
        : error != null && profile == null ? Center(child: Padding(
            padding: const EdgeInsets.all(24), child: Text(error!)))
        : RefreshIndicator(onRefresh: load, child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  CircleAvatar(radius: 48, backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
                    child: avatarUrl == null ? const Icon(Icons.person_outline, size: 42) : null),
                  const SizedBox(width: 22),
                  Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    _stat('Posts', posts.length),
                    _stat('Followers', followers),
                    _stat('Following', following),
                  ])),
                ]),
                const SizedBox(height: 14),
                Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                if (handle.isNotEmpty) Text('@$handle', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                if ((profile?['bio'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 8), Text(profile!['bio'].toString()),
                ],
                const SizedBox(height: 8),
                Text('$likes likes across your posts', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: () => openMenu('edit'),
                    icon: const Icon(Icons.edit_outlined), label: const Text('Edit profile'))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(
                    onPressed: () => openMenu('public'),
                    icon: const Icon(Icons.visibility_outlined), label: const Text('View profile'))),
                ]),
              ]),
            ),
            const Divider(height: 1),
            Row(children: [
              _tabButton(Icons.grid_on_outlined, 0),
              _tabButton(Icons.lock_outline, 1),
              _tabButton(Icons.bookmark_border, 2),
            ]),
            const Divider(height: 1),
            if (tab == 0) _postGrid(),
            if (tab == 1) const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: Text('Your private posts will appear here.')),
            ),
            if (tab == 2) const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: Text('Your saved posts are in My Library.')),
            ),
          ],
        )),
    );
  }

  Widget _stat(String label, int value) => Column(children: [
    Text(value.toString(), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
    const SizedBox(height: 3),
    Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
  ]);

  Widget _tabButton(IconData icon, int value) => Expanded(child: InkWell(
    onTap: () => setState(() => tab = value),
    child: Container(height: 48, decoration: BoxDecoration(
      border: Border(bottom: BorderSide(
        color: tab == value ? Theme.of(context).colorScheme.primary : Colors.transparent,
        width: 2))),
      child: Icon(icon, color: tab == value ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant)),
  ));

  Widget _postGrid() {
    if (posts.isEmpty) return const Padding(
      padding: EdgeInsets.all(36), child: Center(child: Text('You have not posted anything yet.')));
    return GridView.builder(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(2),
      itemCount: posts.length, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3, crossAxisSpacing: 2, mainAxisSpacing: 2, childAspectRatio: 0.82),
      itemBuilder: (context, index) {
        final post = posts[index];
        final media = List<dynamic>.from(post['media_paths'] ?? const []);
        if (media.isEmpty) return Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.all(8),
          child: Center(child: Text((post['body'] ?? 'Text post').toString(),
            maxLines: 5, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11))),
        );
        return FutureBuilder<String>(
          future: db.storage.from('nexora-media').createSignedUrl(media.first.toString(), 900),
          builder: (_, snap) => snap.hasData
            ? Image.network(snap.data!, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black12, child: Icon(Icons.image_not_supported_outlined)))
            : const ColoredBox(color: Colors.black12, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
        );
      },
    );
  }
}
