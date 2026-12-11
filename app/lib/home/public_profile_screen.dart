import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'shorts_screen.dart';
import 'video_watch_screen.dart';
import 'destination_screen.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({super.key, required this.userId});
  final String userId;
  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  final db = Supabase.instance.client;
  Map<String, dynamic>? profile;
  List<Map<String, dynamic>> posts = [], highlights = [], shorts = [], videos = [];
  Set<String> pinnedIds = {};
  String? coverUrl;
  String? avatarUrl;
  bool loading = true;
  bool following = false;
  bool privateAccount = false;
  bool requestSent = false;
  bool isOnline = false;
  bool updatingFollow = false;
  final Set<String> verifiedScopes = {};
  int followers = 0;
  int followingCount = 0;
  int videoSubscribers = 0;
  int likes = 0;
  String? error;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; isOnline = false; });
    try {
      final data = await db.from('profiles')
        .select('id,username,display_name,bio,website_url,avatar_path,cover_path,profile_theme,pinned_post_ids,pinned_content_ids,account_private')
        .eq('id', widget.userId).single();
      profile = Map<String, dynamic>.from(data);
      final channelRows = await db.from('video_channels').select('id')
        .eq('owner_user_id', widget.userId).eq('visibility', 'public');
      final channelIds = List<Map<String, dynamic>>.from(channelRows)
        .map((row) => row['id'].toString()).toList();
      if (channelIds.isNotEmpty) {
        final countRows = await db.from('video_channel_subscriber_counts')
          .select('subscriber_count').inFilter('channel_id', channelIds);
        videoSubscribers = List<Map<String, dynamic>>.from(countRows)
          .fold<int>(0, (sum, row) => sum + ((row['subscriber_count'] as num?)?.toInt() ?? 0));
      }
      final badgeRows = await db.from('creator_verification_badges')
        .select('scope').eq('user_id', widget.userId);
      verifiedScopes
        ..clear()
        ..addAll(List<Map<String, dynamic>>.from(badgeRows).map((row) => row['scope'].toString()));
      final followerRows = await db.from('follows').select('follower_user_id')
        .eq('followed_user_id', widget.userId);
      final followingRows = await db.from('follows').select('followed_user_id')
        .eq('follower_user_id', widget.userId);
      final postRows = await db.from('posts').select('id,body,media_paths,created_at')
        .eq('author_user_id', widget.userId)
        .order('created_at', ascending: false).limit(30);
      final highlightRows = await db.from('story_highlights').select('id,title,cover_path')
        .eq('owner_user_id', widget.userId).order('created_at', ascending: false);
      final shortRows = await db.from('short_video_items')
        .select('id,caption,thumbnail_path,created_at')
        .eq('owner_user_id', widget.userId).eq('status', 'ready').eq('visibility', 'public')
        .order('created_at', ascending: false).limit(60);
      final videoRows = await db.from('video_library_items')
        .select('id,title,created_at,mux_playback_id,thumbnail_url')
        .eq('owner_user_id', widget.userId).eq('status', 'ready').eq('visibility', 'public')
        .order('created_at', ascending: false).limit(60);
      followers = List<Map<String, dynamic>>.from(followerRows).length;
      followingCount = List<Map<String, dynamic>>.from(followingRows).length;
      posts = List<Map<String, dynamic>>.from(postRows);
      highlights = List<Map<String, dynamic>>.from(highlightRows);
      shorts = List<Map<String, dynamic>>.from(shortRows);
      videos = List<Map<String, dynamic>>.from(videoRows);
      final postIds = posts.map((row) => row['id'].toString()).toList();
      final shortIds = shorts.map((row) => row['id'].toString()).toList();
      final videoIds = videos.map((row) => row['id'].toString()).toList();
      final likeCounts = await Future.wait([
        postIds.isEmpty ? Future.value(<dynamic>[]) : db.from('post_reactions')
          .select('post_id').eq('reaction', 'like').inFilter('post_id', postIds),
        shortIds.isEmpty ? Future.value(<dynamic>[]) : db.from('video_engagement')
          .select('video_id').eq('video_kind', 'short').eq('reaction', 'like').inFilter('video_id', shortIds),
        videoIds.isEmpty ? Future.value(<dynamic>[]) : db.from('video_engagement')
          .select('video_id').eq('video_kind', 'full').eq('reaction', 'like').inFilter('video_id', videoIds),
      ]);
      likes = likeCounts.fold<int>(0, (sum, rows) => sum + (rows as List).length);
      pinnedIds = <String>{
        ...List<dynamic>.from(profile?['pinned_post_ids'] ?? []).map((v) => v.toString()),
        ...List<dynamic>.from(profile?['pinned_content_ids'] ?? []).map((v) => v.toString()),
      };
      int pinnedFirst(Map<String, dynamic> a, Map<String, dynamic> b) {
        final ap = pinnedIds.contains(a['id'].toString()) ? 0 : 1;
        final bp = pinnedIds.contains(b['id'].toString()) ? 0 : 1;
        if (ap != bp) return ap.compareTo(bp);
        return DateTime.parse(b['created_at'].toString()).compareTo(DateTime.parse(a['created_at'].toString()));
      }
      posts.sort(pinnedFirst);
      shorts.sort(pinnedFirst);
      videos.sort(pinnedFirst);
      final cover = profile?['cover_path']?.toString();
      if (cover != null && cover.isNotEmpty) {
        coverUrl = await db.storage.from('nexora-media').createSignedUrl(cover, 1800);
      }
      privateAccount = profile?['account_private'] == true;
      final me = db.auth.currentUser?.id;
      if (me != null && me != widget.userId) {
        final relation = await db.from('follows').select('follower_user_id')
          .eq('follower_user_id', me).eq('followed_user_id', widget.userId).maybeSingle();
        following = relation != null;
        final presence = await db.from('user_presence').select('last_seen_at')
          .eq('user_id', widget.userId).maybeSingle();
        final lastSeen = DateTime.tryParse(presence?['last_seen_at']?.toString() ?? '');
        final presenceAge = lastSeen == null
            ? null
            : DateTime.now().toUtc().difference(lastSeen).inSeconds;
        isOnline = presenceAge != null && presenceAge >= 0 && presenceAge <= 120;
        if (privateAccount && !following) {
          final request = await db.from('follow_requests').select('status')
            .eq('requester_user_id', me).eq('target_user_id', widget.userId).maybeSingle();
          requestSent = request?['status'] == 'pending';
        }
      }
      if (privateAccount && !following && db.auth.currentUser?.id != widget.userId) {
        posts = [];
        shorts = [];
        videos = [];
        highlights = [];
      }
      final path = profile?['avatar_path']?.toString();
      if (path != null && path.isNotEmpty) {
        avatarUrl = await db.storage.from('nexora-media').createSignedUrl(path, 3600);
      }
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> blockUser() async {
    try {
      await db.from('blocked_users').upsert({
        'blocker_user_id': db.auth.currentUser!.id,
        'blocked_user_id': widget.userId,
      }, onConflict: 'blocker_user_id,blocked_user_id');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Account blocked. Messaging and interactions are restricted.')));
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not block account: $e')));
    }
  }

  Future<void> viewHighlight(Map<String, dynamic> highlight) async {
    try {
      final items = await db.from('story_highlight_items')
        .select('media_path,caption,sort_order')
        .eq('highlight_id', highlight['id'])
        .order('sort_order', ascending: true);
      final rows = List<Map<String, dynamic>>.from(items);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context, isScrollControlled: true, showDragHandle: true,
        builder: (ctx) => SafeArea(child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text(highlight['title'].toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            if (rows.isEmpty) const Text('This highlight has no stories yet.'),
            ...rows.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FutureBuilder<String>(
                  future: db.storage.from('nexora-media').createSignedUrl(item['media_path'].toString(), 1800),
                  builder: (_, snap) => snap.hasData
                    ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(
                        snap.data!, width: double.infinity, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox(height: 120, child: Center(child: Text('Media unavailable')))))
                    : const SizedBox(height: 140, child: Center(child: CircularProgressIndicator())),
                ),
                if ((item['caption'] ?? '').toString().isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text(item['caption'].toString())),
              ]),
            )),
          ]),
        )),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to open highlight: $e')));
    }
  }

  Future<void> toggleFollow() async {
    final me = db.auth.currentUser?.id;
    if (me == null || me == widget.userId || updatingFollow) return;
    setState(() => updatingFollow = true);
    try {
      if (privateAccount && !following) {
        if (!requestSent) {
          await db.from('follow_requests').insert({
            'requester_user_id': me, 'target_user_id': widget.userId,
          });
          requestSent = true;
        }
      } else if (following) {
        await db.from('follows').delete()
          .eq('follower_user_id', me).eq('followed_user_id', widget.userId);
        following = false;
        if (followers > 0) followers -= 1;
      } else {
        await db.from('follows').insert({
          'follower_user_id': me, 'followed_user_id': widget.userId,
        });
        following = true;
        followers += 1;
      }
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() => updatingFollow = false); }
  }

  @override
  Widget build(BuildContext context) {
    final isMe = db.auth.currentUser?.id == widget.userId;
    final name = (profile?['display_name'] ?? 'NEXORA member').toString();
    final handle = (profile?['username'] ?? '').toString();
    final profileTheme = (profile?['profile_theme'] ?? 'classic').toString();
    final Color themeSurface = switch (profileTheme) {
      'silver' => const Color(0xFF252A32),
      'midnight' => const Color(0xFF111827),
      'violet' => const Color(0xFF241B35),
      _ => const Color(0xFF17191F),
    };
    final Color themeAccent = switch (profileTheme) {
      'silver' => const Color(0xFFD5D9E0),
      'midnight' => const Color(0xFF8EA2FF),
      'violet' => const Color(0xFFC3A4FF),
      _ => const Color(0xFF9CA8C7),
    };
    final contentItems = <Map<String, dynamic>>[
      ...shorts.map((item) => {...item, '_kind': 'short'}),
      ...videos.map((item) => {...item, '_kind': 'video'}),
      ...posts.map((item) => {...item, '_kind': 'post'}),
    ]..sort((a, b) {
      final ap = pinnedIds.contains(a['id'].toString()) ? 0 : 1;
      final bp = pinnedIds.contains(b['id'].toString()) ? 0 : 1;
      if (ap != bp) return ap.compareTo(bp);
      return DateTime.tryParse(b['created_at']?.toString() ?? '')?.compareTo(
        DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      ) ?? 0;
    });
    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), actions: [
        if (!isMe) PopupMenuButton<String>(
          onSelected: (value) { if (value == 'block') blockUser(); },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'block', child: Text('Block account')),
          ],
        ),
      ]),
      body: loading ? const Center(child: CircularProgressIndicator())
        : error != null && profile == null ? Center(child: Padding(
            padding: const EdgeInsets.all(24), child: Text(error!)))
        : RefreshIndicator(onRefresh: load, child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            children: [
              SizedBox(
                height: 176,
                width: double.infinity,
                child: Stack(fit: StackFit.expand, children: [
                  if (coverUrl != null)
                    Image.network(coverUrl!, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF202631)))
                  else
                    const ColoredBox(color: Color(0xFF202631)),
                  const DecoratedBox(decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Color(0x10000000), Color(0x99000000)],
                    ),
                  )),
                  Positioned(left: 18, bottom: 12, child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12)],
                    ),
                    child: CircleAvatar(radius: 42,
                      backgroundColor: const Color(0xFF242A33),
                      backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
                      child: avatarUrl == null ? const Icon(Icons.person_outline, size: 38, color: Colors.white) : null,
                    ),
                  )),
                ]),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: themeSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: themeAccent.withValues(alpha: 0.28)),
                ),
                child: Center(child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text(name, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: themeAccent))),
                  if (verifiedScopes.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    if (verifiedScopes.contains('shorts'))
                      const Tooltip(message: 'NEXORA Shorts verified', child: Icon(Icons.verified, size: 18, color: Color(0xFF4DA3FF))),
                    if (verifiedScopes.contains('videos'))
                      const Tooltip(message: 'NEXORA Videos verified', child: Icon(Icons.verified, size: 18, color: Color(0xFFC9A96E))),
                  ],
                ]),
                if (handle.isNotEmpty) Text('@$handle', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                if (isOnline && !isMe)
                  const Padding(
                    padding: EdgeInsets.only(top: 5),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      DecoratedBox(
                        decoration: BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle),
                        child: SizedBox(width: 7, height: 7),
                      ),
                      SizedBox(width: 6),
                      Text('Online', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                if ((profile?['bio'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(profile!['bio'].toString(), textAlign: TextAlign.center),
                ],
                if ((profile?['website_url'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () async {
                      final raw = profile!['website_url'].toString().trim();
                      final uri = Uri.tryParse(raw);
                      if (uri == null || !uri.hasAuthority) return;
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    },
                    icon: const Icon(Icons.link, size: 17),
                    label: Text(profile!['website_url'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _stat('Followers', followers),
                  const SizedBox(width: 28),
                  _stat('Following', followingCount),
                  const SizedBox(width: 28),
                  _stat('Likes', likes),
                  const SizedBox(width: 28),
                  _stat('Subscribers', videoSubscribers),
                ]),
                if (!isMe) ...[
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(child: FilledButton(
                      onPressed: updatingFollow ? null : toggleFollow,
                      child: Text(updatingFollow ? 'Please wait...' : following ? 'Following' : requestSent ? 'Requested' : privateAccount ? 'Request to follow' : 'Follow'),
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const DestinationScreen(index: 2),
                      )),
                      icon: const Icon(Icons.message_outlined, size: 18),
                      label: const Text('Message'),
                    )),
                  ]),
                ],
              ])),
              ),
              if (highlights.isNotEmpty) ...[
                const SizedBox(height: 24),
                const Text('Story Highlights', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                SizedBox(height: 90, child: ListView(scrollDirection: Axis.horizontal,
                  children: highlights.map((item) => Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(40),
                      onTap: () => viewHighlight(item),
                      child: Column(children: [
                        CircleAvatar(radius: 28, child: const Icon(Icons.auto_awesome_outlined)),
                        const SizedBox(height: 6),
                        SizedBox(width: 76, child: Text(item['title'].toString(), textAlign: TextAlign.center,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11))),
                      ]),
                    ),
                  )).toList(),
                )),
              ],
              const SizedBox(height: 24),
              const Text('Videos & posts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (privateAccount && !isMe && !following)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: Text('This account is private. Request to follow to see posts and videos.')),
                )
              else if (posts.isEmpty && shorts.isEmpty && videos.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: Text('No public posts or videos yet')),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: contentItems.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, crossAxisSpacing: 2, mainAxisSpacing: 2, childAspectRatio: 0.68,
                  ),
                  itemBuilder: (context, index) {
                    final item = contentItems[index];
                    final kind = item['_kind'].toString();
                    String? imagePath;
                    if (kind == 'short') imagePath = item['thumbnail_path']?.toString();
                    if (kind == 'post') {
                      final paths = List<dynamic>.from(item['media_paths'] ?? const []);
                      if (paths.isNotEmpty) imagePath = paths.first.toString();
                    }
                    return InkWell(
                      onTap: () {
                        if (kind == 'short') {
                          Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => ShortsScreen(initialShortId: item['id'].toString()),
                          ));
                        } else if (kind == 'video') {
                          Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => VideoWatchScreen(videoId: item['id'].toString()),
                          ));
                        } else {
                          final body = (item['body'] ?? '').toString();
                          showDialog<void>(context: context, builder: (ctx) => AlertDialog(
                            content: SingleChildScrollView(child: Text(body.isEmpty ? 'Post' : body)),
                            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
                          ));
                        }
                      },
                      child: Stack(fit: StackFit.expand, children: [
                        if (kind == 'video' && (item['thumbnail_url'] ?? '').toString().isNotEmpty)
                          Image.network(item['thumbnail_url'].toString(), fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF20242B)))
                        else if (imagePath != null && imagePath.isNotEmpty)
                          FutureBuilder<String>(
                            future: db.storage.from('nexora-media').createSignedUrl(imagePath, 900),
                            builder: (_, snap) => snap.hasData
                              ? Image.network(snap.data!, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF20242B)))
                              : const ColoredBox(color: Color(0xFF20242B)),
                          )
                        else
                          const ColoredBox(color: Color(0xFF20242B),
                            child: Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 34))),
                        if (pinnedIds.contains(item['id'].toString()))
                          const Positioned(left: 5, top: 5, child: DecoratedBox(
                            decoration: BoxDecoration(color: Color(0xFFE52D55), borderRadius: BorderRadius.all(Radius.circular(4))),
                            child: Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              child: Text('Pinned', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
                          )),
                        if (kind != 'post') const Positioned(left: 5, bottom: 5,
                          child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22)),
                      ]),
                    );
                  },
                ),
            ],
          )),
    );
  }

  Widget _stat(String label, int value) => Column(children: [
    Text(value.toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
    Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
  ]);
}
