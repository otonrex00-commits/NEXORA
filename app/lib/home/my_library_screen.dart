import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MyLibraryScreen extends StatefulWidget {
  const MyLibraryScreen({super.key});
  @override
  State<MyLibraryScreen> createState() => _MyLibraryScreenState();
}

class _MyLibraryScreenState extends State<MyLibraryScreen> {
  final db = Supabase.instance.client;
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> posts = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final saved = await db.from('saved_posts').select('post_id,created_at')
        .eq('user_id', db.auth.currentUser!.id).order('created_at', ascending: false).limit(100);
      final ids = List<Map<String, dynamic>>.from(saved).map((row) => row['post_id'].toString()).toList();
      if (ids.isEmpty) { posts = []; }
      else {
        final data = await db.from('posts')
          .select('id,author_user_id,body,media_paths,created_at,profiles!posts_author_profile_fkey(username,display_name)')
          .inFilter('id', ids);
        final rows = List<Map<String, dynamic>>.from(data);
        final order = {for (var i = 0; i < ids.length; i++) ids[i]: i};
        rows.sort((a, b) => (order[a['id'].toString()] ?? 999).compareTo(order[b['id'].toString()] ?? 999));
        posts = rows;
      }
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> removeSaved(String id) async {
    try {
      await db.from('saved_posts').delete().eq('user_id', db.auth.currentUser!.id).eq('post_id', id);
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Library')),
    body: RefreshIndicator(onRefresh: load, child: loading
      ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(error!)))
      : posts.isEmpty ? ListView(children: const [
          SizedBox(height: 100),
          Icon(Icons.bookmark_border, size: 44),
          Center(child: Text('Saved posts will appear here')),
        ])
      : ListView.builder(padding: const EdgeInsets.all(16), itemCount: posts.length,
          itemBuilder: (context, index) {
            final post = posts[index];
            final author = post['profiles'] as Map<String, dynamic>? ?? {};
            return Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(
              padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text((author['display_name'] ?? author['username'] ?? 'NEXORA member').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                  IconButton(tooltip: 'Remove from library', onPressed: () => removeSaved(post['id'].toString()),
                    icon: const Icon(Icons.bookmark_remove_outlined)),
                ]),
                if ((post['body'] ?? '').toString().isNotEmpty) Text(post['body'].toString()),
              ]),
            ));
          })),
  );
}
