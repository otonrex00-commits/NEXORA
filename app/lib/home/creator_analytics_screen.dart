import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CreatorAnalyticsScreen extends StatefulWidget {
  const CreatorAnalyticsScreen({super.key});
  @override
  State<CreatorAnalyticsScreen> createState() => _CreatorAnalyticsScreenState();
}

class _CreatorAnalyticsScreenState extends State<CreatorAnalyticsScreen> {
  final db = Supabase.instance.client;
  bool loading = true;
  String? error;
  int postCount = 0, followers = 0, following = 0, reactions = 0, comments = 0, videoCount = 0, videoViews = 0;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final uid = db.auth.currentUser!.id;
      final result = await Future.wait([
        db.from('posts').select('id').eq('author_user_id', uid),
        db.from('follows').select('follower_user_id').eq('followed_user_id', uid),
        db.from('follows').select('followed_user_id').eq('follower_user_id', uid),
        db.from('video_library_items').select('id').eq('owner_user_id', uid),
      ]);
      final ownPosts = List<Map<String, dynamic>>.from(result[0]);
      final postIds = ownPosts.map((row) => row['id'].toString()).toList();
      final ownVideos = List<Map<String, dynamic>>.from(result[3]);
      final videoIds = ownVideos.map((row) => row['id'].toString()).toList();
      postCount = ownPosts.length;
      followers = List<Map<String, dynamic>>.from(result[1]).length;
      following = List<Map<String, dynamic>>.from(result[2]).length;
      videoCount = ownVideos.length;
      if (postIds.isNotEmpty) {
        final stats = await Future.wait([
          db.from('post_reactions').select('post_id').inFilter('post_id', postIds),
          db.from('post_comments').select('id').inFilter('post_id', postIds),
        ]);
        reactions = List<Map<String, dynamic>>.from(stats[0]).length;
        comments = List<Map<String, dynamic>>.from(stats[1]).length;
      } else { reactions = 0; comments = 0; }
      if (videoIds.isNotEmpty) {
        final views = await db.from('video_views').select('video_id').inFilter('video_id', videoIds);
        videoViews = List<Map<String, dynamic>>.from(views).length;
      } else { videoViews = 0; }
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Creator Analytics')),
    body: loading ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(error!)))
      : RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Your performance', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Live totals from your NEXORA account data.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 20),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.45,
            children: [
              _metric('Followers', followers, Icons.people_outline),
              _metric('Following', following, Icons.person_add_alt_outlined),
              _metric('Posts', postCount, Icons.article_outlined),
              _metric('Reactions', reactions, Icons.favorite_border),
              _metric('Comments', comments, Icons.mode_comment_outlined),
              _metric('Videos', videoCount, Icons.video_library_outlined),
              _metric('Video views', videoViews, Icons.visibility_outlined),
            ],
          ),
          const SizedBox(height: 16),
          Text('Counts reflect records currently available to your account. Reach, impressions, audience demographics and earnings are not yet tracked.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ])),
  );

  Widget _metric(String label, int value, IconData icon) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        Text(value.toString(), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    )),
  );
}
