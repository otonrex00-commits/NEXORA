import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final db = Supabase.instance.client;

class DestinationScreen extends StatefulWidget {
  const DestinationScreen({super.key, required this.index});
  final int index;
  @override
  State<DestinationScreen> createState() => _DestinationScreenState();
}

class _DestinationScreenState extends State<DestinationScreen> {
  bool loading = false;
  String? error;
  List<Map<String, dynamic>> rows = [];
  final composer = TextEditingController();

  static const titles = ['PULSE', 'STREAM', 'CONNECT', 'LENS', 'ARCADE', 'DISCOVER'];
  static const descriptions = [
    'A thoughtful space for updates, people and communities.',
    'A home for short-form and long-form video creators.',
    'Private conversations, groups, channels and calls.',
    'Capture, edit and share moments with your community.',
    'Games, challenges and friendly competition.',
    'Find communities, creators, services and new interests.',
  ];

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    composer.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (!mounted) return;
    setState(() { loading = true; error = null; });
    try {
      switch (widget.index) {
        case 0:
          final data = await db.from('posts').select('id,author_user_id,body,media_paths,created_at,profiles!posts_author_user_id_fkey(username,display_name,avatar_path)').eq('visibility', 'public').order('created_at', ascending: false).limit(40);
          rows = List<Map<String, dynamic>>.from(data);
          break;
        case 2:
          final memberships = await db.from('conversation_members').select('conversation_id,member_role,conversations(id,conversation_type,title,created_at)').eq('user_id', db.auth.currentUser!.id).order('joined_at', ascending: false).limit(50);
          rows = List<Map<String, dynamic>>.from(memberships);
          break;
        case 5:
          final data = await db.from('circles').select('id,name,description,visibility,created_at').eq('visibility', 'public').order('created_at', ascending: false).limit(50);
          rows = List<Map<String, dynamic>>.from(data);
          break;
        default:
          rows = [];
      }
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  Future<void> publishPost() async {
    final body = composer.text.trim();
    if (body.isEmpty) return;
    setState(() { loading = true; error = null; });
    try {
      await db.from('posts').insert({
        'author_user_id': db.auth.currentUser!.id,
        'body': body,
        'visibility': 'public',
      });
      composer.clear();
      await load();
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> createCircle() async {
    final name = composer.text.trim();
    if (name.length < 3) return;
    setState(() { loading = true; error = null; });
    try {
      final result = await db.from('circles').insert({
        'owner_user_id': db.auth.currentUser!.id,
        'name': name,
        'visibility': 'public',
      }).select('id').single();
      await db.from('circle_members').insert({
        'circle_id': result['id'],
        'user_id': db.auth.currentUser!.id,
        'member_role': 'owner',
      });
      composer.clear();
      await load();
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(titles[index], style: const TextStyle(color: Color(0xFF9CA8C7), letterSpacing: 2, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(descriptions[index], style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white70)),
          const SizedBox(height: 22),
          if (index == 0) _composer('Share an update with your audience', publishPost, 'Post'),
          if (index == 5) _composer('Create a public Circle', createCircle, 'Create Circle'),
          if (loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (error != null) _errorCard(error!),
          if (!loading && error == null && rows.isEmpty) _emptyState(index),
          ...rows.map((row) => _rowCard(index, row)),
          if (index == 1) ..._featureCards([
            ('Short videos', 'Vertical discovery feed with creator profiles and engagement'),
            ('Long-form video', 'Landscape and portrait playback, including extended uploads'),
            ('Creator studio', 'Channels, playlists, analytics and monetisation tools'),
            ('My Library', 'Saved videos, watch history and app-private offline downloads'),
            ('Live', 'Live broadcasts with audience interaction'),
          ]),
          if (index == 2) ..._featureCards([
            ('Private and group chats', 'Text, media, voice notes, files, reactions and replies'),
            ('Voice and video calls', 'Individual and group calling with call history'),
            ('Channels and meetings', 'Announcements, invites, participant controls and screen sharing'),
            ('Chat games', 'Invite contacts to supported multiplayer games'),
          ]),
          if (index == 3) ..._featureCards([
            ('Camera', 'Photo and video capture with permission-aware controls'),
            ('Creative tools', 'Filters, effects, editing and enhancement'),
            ('Stories', 'Share moments with a 24-hour expiry'),
            ('Private media', 'Save drafts and media to your NEXORA library'),
          ]),
          if (index == 4) ..._featureCards([
            ('Game library', 'Puzzle, word, arcade and two-player experiences'),
            ('Challenges', 'Daily challenges, streaks and friend leaderboards'),
            ('Achievements', 'Progress, rewards and unlockable themes'),
          ]),
          if (index == 5) ..._featureCards([
            ('AI HUB', 'In-app assistant for permitted tasks; no access to Wallet'),
            ('MARKET', 'Discover digital goods, creators and services'),
            ('STUDIO', 'Creator and business publishing tools'),
            ('EVENTS', 'Find and manage community events'),
            ('PAGES', 'Business, creator, community and public-figure Pages'),
            ('CIRCLES', 'Public and private interest communities'),
          ]),
        ],
      ),
    );
  }

  Widget _composer(String hint, VoidCallback action, String button) => Card(
    color: const Color(0xFF191F2D),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        TextField(controller: composer, minLines: 1, maxLines: 4,
          decoration: InputDecoration(hintText: hint, border: InputBorder.none)),
        const Divider(height: 18),
        Align(alignment: Alignment.centerRight, child: FilledButton(
          onPressed: loading ? null : action, child: Text(button))),
      ]),
    ),
  );

  Widget _rowCard(int index, Map<String, dynamic> row) {
    if (index == 0) {
      final profile = row['profiles'] as Map<String, dynamic>? ?? {};
      final name = (profile['display_name'] ?? profile['username'] ?? 'NEXORA member').toString();
      return Card(color: const Color(0xFF191F2D), margin: const EdgeInsets.only(bottom: 12),
        child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text((row['body'] ?? '').toString()),
            const SizedBox(height: 12),
            Text(_date(row['created_at']), style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ])));
    }
    if (index == 2) {
      final c = row['conversations'] as Map<String, dynamic>? ?? {};
      return Card(color: const Color(0xFF191F2D), child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.forum_outlined)),
        title: Text((c['title'] ?? 'Conversation').toString()),
        subtitle: Text((c['conversation_type'] ?? 'direct').toString()),
      ));
    }
    return Card(color: const Color(0xFF191F2D), child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.groups_2_outlined)),
      title: Text((row['name'] ?? 'Circle').toString()),
      subtitle: Text((row['description'] ?? 'Public community').toString()),
      trailing: const Icon(Icons.chevron_right),
    ));
  }

  Widget _emptyState(int index) => Padding(padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(children: [
      Icon(index == 0 ? Icons.dynamic_feed_outlined : index == 2 ? Icons.forum_outlined : Icons.explore_outlined, size: 34, color: Colors.white38),
      const SizedBox(height: 10),
      Text(index == 0 ? 'No public posts yet' : index == 2 ? 'Your conversations will appear here' : 'No public Circles yet',
        style: const TextStyle(color: Colors.white70)),
      const SizedBox(height: 4),
      const Text('Pull down to refresh', style: TextStyle(color: Colors.white38, fontSize: 12)),
    ]));

  Widget _errorCard(String value) => Card(color: const Color(0xFF38242A),
    child: Padding(padding: const EdgeInsets.all(14), child: Text(value, style: const TextStyle(color: Colors.white70))));

  List<Widget> _featureCards(List<(String, String)> items) => items.map((item) => Card(
    color: const Color(0xFF191F2D), margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(title: Text(item.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(item.$2, style: const TextStyle(color: Colors.white60)),
      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white38)),
  )).toList();

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year} · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
