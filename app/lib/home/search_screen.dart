import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'public_profile_screen.dart';

class NexoraSearchScreen extends StatefulWidget {
  const NexoraSearchScreen({super.key});
  @override
  State<NexoraSearchScreen> createState() => _NexoraSearchScreenState();
}

class _NexoraSearchScreenState extends State<NexoraSearchScreen> {
  final db = Supabase.instance.client;
  final controller = TextEditingController();
  bool loading = false;
  String? error;
  List<Map<String, dynamic>> people = [];
  List<Map<String, dynamic>> posts = [];
  List<Map<String, dynamic>> circles = [];
  List<Map<String, dynamic>> videos = [];
  List<Map<String, dynamic>> pages = [];
  List<Map<String, dynamic>> events = [];

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  Future<void> search(String value) async {
    final term = value.trim();
    if (term.length < 2) {
      setState(() { people = []; posts = []; circles = []; videos = []; pages = []; events = []; error = null; });
      return;
    }
    setState(() { loading = true; error = null; });
    try {
      final pattern = '%$term%';
      final results = await Future.wait([
        db.from('profiles').select('id,username,display_name,bio,avatar_path')
          .or('username.ilike.$pattern,display_name.ilike.$pattern').limit(20),
        db.from('posts').select('id,author_user_id,body,created_at,profiles!posts_author_profile_fkey(username,display_name)')
          .eq('visibility', 'public').ilike('body', pattern).order('created_at', ascending: false).limit(20),
        db.from('circles').select('id,name,description,visibility')
          .eq('visibility', 'public').ilike('name', pattern).limit(20),
        db.from('video_library_items').select('id,title,description,created_at')
          .eq('status', 'ready').eq('visibility', 'public').ilike('title', pattern)
          .order('created_at', ascending: false).limit(20),
        db.from('pages').select('id,name,description,page_type,visibility')
          .eq('visibility', 'public').ilike('name', pattern).limit(20),
        db.from('events').select('id,title,description,starts_at,visibility')
          .eq('visibility', 'public').ilike('title', pattern)
          .order('starts_at', ascending: true).limit(20),
      ]);
      people = List<Map<String, dynamic>>.from(results[0]);
      posts = List<Map<String, dynamic>>.from(results[1]);
      circles = List<Map<String, dynamic>>.from(results[2]);
      videos = List<Map<String, dynamic>>.from(results[3]);
      pages = List<Map<String, dynamic>>.from(results[4]);
      events = List<Map<String, dynamic>>.from(results[5]);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Search NEXORA')),
    body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: NexoraInputField(
        controller: controller, autofocus: true, textInputAction: TextInputAction.search,
        onSubmitted: search, onChanged: (value) { if (value.length >= 2) search(value); },
        decoration: InputDecoration(
          hintText: 'People, posts, videos, Circles...',
          prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(
            tooltip: 'Clear search', onPressed: () { controller.clear(); search(''); },
            icon: const Icon(Icons.close)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
      )),
      if (loading) const LinearProgressIndicator(minHeight: 2),
      if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!)),
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        if (controller.text.trim().length < 2 && !loading)
          const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: Text('Search across NEXORA'))),
        if (people.isNotEmpty) ...[
          _heading('People'),
          ...people.map((item) => ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text((item['display_name'] ?? 'NEXORA member').toString()),
            subtitle: Text('@${item['username'] ?? ''}'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => PublicProfileScreen(userId: item['id'].toString()))),
          )),
        ],
        if (posts.isNotEmpty) ...[
          _heading('Posts'),
          ...posts.map((item) {
            final p = item['profiles'] as Map<String, dynamic>? ?? {};
            return ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text((item['body'] ?? 'Post').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text((p['display_name'] ?? p['username'] ?? 'NEXORA member').toString()),
            );
          }),
        ],
        if (videos.isNotEmpty) ...[
          _heading('Videos'),
          ...videos.map((item) => ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: Text((item['title'] ?? 'Video').toString()),
            subtitle: Text((item['description'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
          )),
        ],
        if (circles.isNotEmpty) ...[
          _heading('Circles'),
          ...circles.map((item) => ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: Text((item['name'] ?? 'Circle').toString()),
            subtitle: Text((item['description'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
          )),
        ],
        if (pages.isNotEmpty) ...[
          _heading('Pages'),
          ...pages.map((item) => ListTile(
            leading: const Icon(Icons.business_outlined),
            title: Text((item['name'] ?? 'Page').toString()),
            subtitle: Text((item['description'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
          )),
        ],
        if (events.isNotEmpty) ...[
          _heading('Events'),
          ...events.map((item) => ListTile(
            leading: const Icon(Icons.event_outlined),
            title: Text((item['title'] ?? 'Event').toString()),
            subtitle: Text((item['description'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
          )),
        ],
        if (controller.text.trim().length >= 2 && !loading && people.isEmpty && posts.isEmpty && videos.isEmpty && circles.isEmpty && pages.isEmpty && events.isEmpty)
          const Padding(padding: EdgeInsets.only(top: 32), child: Center(child: Text('No results found'))),
      ])),
    ]),
  );

  Widget _heading(String value) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 18, 0, 6),
    child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
  );
}
