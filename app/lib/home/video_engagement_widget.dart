import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class VideoEngagementWidget extends StatefulWidget {
  const VideoEngagementWidget({super.key, required this.videoId});
  final String videoId;
  @override
  State<VideoEngagementWidget> createState() => _VideoEngagementWidgetState();
}

class _VideoEngagementWidgetState extends State<VideoEngagementWidget> {
  final db = Supabase.instance.client;
  bool loading = true, liked = false, busy = false;
  int likes = 0, comments = 0;
  String? loadError;

  @override
  void initState() { super.initState(); load(); }

  @override
  void didUpdateWidget(covariant VideoEngagementWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      loading = true;
      liked = false;
      likes = 0;
      comments = 0;
      load();
    }
  }

  Future<void> load() async {
    try {
      final uid = db.auth.currentUser!.id;
      final reactionRows = await db.from('video_reactions').select('user_id')
        .eq('video_id', widget.videoId).eq('reaction', 'like');
      final commentRows = await db.from('video_comments').select('id')
        .eq('video_id', widget.videoId);
      final ownReaction = await db.from('video_reactions').select('reaction')
        .eq('video_id', widget.videoId).eq('user_id', uid).maybeSingle();
      if (!mounted) return;
      setState(() {
        likes = List<Map<String, dynamic>>.from(reactionRows).length;
        comments = List<Map<String, dynamic>>.from(commentRows).length;
        liked = ownReaction?['reaction'] == 'like';
        loading = false;
        loadError = null;
      });
    } catch (e) {
      if (mounted) setState(() { loading = false; loadError = e.toString(); });
    }
  }

  Future<void> toggleLike() async {
    if (busy || loading) return;
    final uid = db.auth.currentUser?.id;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to like this video.')),
      );
      return;
    }

    final previousLiked = liked;
    final previousLikes = likes;
    final nextLiked = !previousLiked;

    // Optimistic, local-only update: the video list is not reloaded or rebuilt.
    setState(() {
      liked = nextLiked;
      likes = nextLiked ? likes + 1 : (likes > 0 ? likes - 1 : 0);
      busy = true;
      loadError = null;
    });

    try {
      if (nextLiked) {
        await db.from('video_reactions').upsert({
          'video_id': widget.videoId,
          'user_id': uid,
          'reaction': 'like',
        }, onConflict: 'video_id,user_id');
      } else {
        await db.from('video_reactions').delete()
          .eq('video_id', widget.videoId)
          .eq('user_id', uid)
          .eq('reaction', 'like');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          liked = previousLiked;
          likes = previousLikes;
          loadError = 'Could not update your like. Please try again.';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Like was not saved: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openComments() async {
    final composer = TextEditingController();
    List<Map<String, dynamic>> items = [];
    bool loadingComments = true;
    try {
      final rows = await db.from('video_comments').select('id,author_user_id,body,created_at')
        .eq('video_id', widget.videoId).order('created_at', ascending: true).limit(100);
      items = List<Map<String, dynamic>>.from(rows);
      loadingComments = false;
    } catch (_) { loadingComments = false; }
    if (!mounted) { composer.dispose(); return; }
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 8, bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: SizedBox(height: MediaQuery.of(ctx).size.height * 0.65,
          child: Column(children: [
            const Align(alignment: Alignment.centerLeft, child: Text('Comments', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            const SizedBox(height: 10),
            Expanded(child: loadingComments
              ? const Center(child: CircularProgressIndicator())
              : items.isEmpty ? const Center(child: Text('Be the first to comment.'))
              : ListView(children: items.map((item) => ListTile(
                  dense: true, leading: const CircleAvatar(radius: 16, child: Icon(Icons.person_outline, size: 16)),
                  title: Text('NEXORA member', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  subtitle: Text(item['body'].toString()),
                )).toList())),
            Row(children: [
              Expanded(child: TextField(controller: composer, minLines: 1, maxLines: 3,
                decoration: const InputDecoration(hintText: 'Write a comment...', border: OutlineInputBorder()))),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: () async {
                final body = composer.text.trim();
                if (body.isEmpty) return;
                try {
                  await db.from('video_comments').insert({
                    'video_id': widget.videoId, 'author_user_id': db.auth.currentUser!.id, 'body': body,
                  });
                  composer.clear();
                  final rows = await db.from('video_comments').select('id,author_user_id,body,created_at')
                    .eq('video_id', widget.videoId).order('created_at', ascending: true).limit(100);
                  refresh(() => items = List<Map<String, dynamic>>.from(rows));
                  if (mounted) setState(() => comments = items.length);
                } catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Comment failed: $e')));
                }
              }, icon: const Icon(Icons.send)),
            ]),
          ]),
        ),
      )),
    );
    composer.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Row(children: [
      TextButton.icon(onPressed: busy || loading ? null : toggleLike,
        style: TextButton.styleFrom(foregroundColor: liked ? const Color(0xFFE56C88) : null),
        icon: busy
          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(liked ? Icons.favorite : Icons.favorite_border,
              color: liked ? const Color(0xFFE56C88) : null),
        label: Text('Like ${loading ? '—' : likes}')),
      TextButton.icon(onPressed: openComments,
        icon: const Icon(Icons.mode_comment_outlined), label: Text('Comment $comments')),
    ]),
  );
}
