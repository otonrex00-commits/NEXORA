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
  Map<String, dynamic> metrics = {};

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final result = await db.rpc('get_creator_analytics');
      metrics = Map<String, dynamic>.from(result as Map);
    } catch (e) {
      error = 'Creator analytics could not be loaded. Pull down to retry.';
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  int _value(String key) => (metrics[key] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Creator Analytics')),
    body: loading ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: const Text('Retry')),
          ]),
        ))
      : RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Your performance', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Account totals for posts, videos and audience activity.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 20),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.45,
            children: [
              _metric('Followers', _value('follower_count'), Icons.people_outline),
              _metric('Following', _value('following_count'), Icons.person_add_alt_outlined),
              _metric('Posts', _value('post_count'), Icons.article_outlined),
              _metric('Post reactions', _value('reaction_count'), Icons.favorite_border),
              _metric('Comments', _value('comment_count'), Icons.mode_comment_outlined),
              _metric('Full videos', _value('video_count'), Icons.video_library_outlined),
              _metric('Short videos', _value('short_video_count'), Icons.smart_display_outlined),
              _metric('Video reactions', _value('video_reaction_count'), Icons.thumb_up_alt_outlined),
              _metric('Video views', _value('video_view_count'), Icons.visibility_outlined),
            ],
          ),
          const SizedBox(height: 14),
          Text('Views count unique viewer records for full videos and Shorts. Earnings and payout reporting remain part of the inactive wallet system.',
            style: Theme.of(context).textTheme.bodySmall),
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
