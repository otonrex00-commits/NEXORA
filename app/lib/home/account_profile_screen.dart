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
import 'shorts_screen.dart';
import 'video_watch_screen.dart';
import '../../theme/theme_settings_screen.dart';

class AccountProfileScreen extends StatefulWidget {
  const AccountProfileScreen({super.key});
  @override
  State<AccountProfileScreen> createState() => _AccountProfileScreenState();
}

class _AccountProfileScreenState extends State<AccountProfileScreen> {
  final db = Supabase.instance.client;
  final scaffoldKey = GlobalKey<ScaffoldState>();
  Map<String, dynamic>? profile;
  List<Map<String, dynamic>> posts = [];
  List<Map<String, dynamic>> privatePosts = [];
  List<Map<String, dynamic>> savedPosts = [];
  List<Map<String, dynamic>> profileShorts = [];
  List<Map<String, dynamic>> fullVideos = [];
  List<Map<String, dynamic>> highlights = [];
  List<Map<String, dynamic>> savedVideos = [];
  String? avatarUrl;
  String? coverUrl;
  final Set<String> verifiedScopes = {};
  int followers = 0, following = 0, likes = 0, postCount = 0, videoSubscribers = 0;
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
        .select('id,username,display_name,bio,website_url,avatar_path,cover_path,pinned_post_ids,pinned_content_ids')
        .eq('id', uid).single());
      final coverPath = profile?['cover_path']?.toString();
      coverUrl = coverPath == null || coverPath.isEmpty
        ? null
        : await db.storage.from('nexora-media').createSignedUrl(coverPath, 3600);
      final badgeRows = await db.from('creator_verification_badges')
        .select('scope').eq('user_id', uid);
      verifiedScopes
        ..clear()
        ..addAll(List<Map<String, dynamic>>.from(badgeRows).map((row) => row['scope'].toString()));
      final channelRows = await db.from('video_channels').select('id').eq('owner_user_id', uid);
      final channelIds = List<Map<String, dynamic>>.from(channelRows).map((row) => row['id'].toString()).toList();
      if (channelIds.isNotEmpty) {
        final countRows = await db.from('video_channel_subscriber_counts')
          .select('subscriber_count').inFilter('channel_id', channelIds);
        videoSubscribers = List<Map<String, dynamic>>.from(countRows)
          .fold<int>(0, (sum, row) => sum + ((row['subscriber_count'] as num?)?.toInt() ?? 0));
      }
      final results = await Future.wait([
        db.from('follows').select('follower_user_id').eq('followed_user_id', uid),
        db.from('follows').select('followed_user_id').eq('follower_user_id', uid),
        db.from('posts').select('id,body,media_paths,created_at')
          .eq('author_user_id', uid).order('created_at', ascending: false).limit(60),
        db.from('posts').select('id').eq('author_user_id', uid),
        db.from('posts').select('id,body,media_paths,created_at').eq('author_user_id', uid).eq('visibility', 'private').order('created_at', ascending: false).limit(60),
        db.from('saved_posts').select('post_id').eq('user_id', uid).order('created_at', ascending: false).limit(60),
      ]);
      followers = (results[0] as List).length;
      following = (results[1] as List).length;
      posts = List<Map<String, dynamic>>.from(results[2] as List);
      final allPostIds = (results[3] as List).map((p) => p['id'].toString()).toList();
      postCount = allPostIds.length;
      privatePosts = List<Map<String, dynamic>>.from(results[4] as List);
      profileShorts = List<Map<String, dynamic>>.from(await db.from('short_video_items')
        .select('id,caption,thumbnail_path,status,visibility,created_at')
        .eq('owner_user_id', uid).order('created_at', ascending: false).limit(60));
      fullVideos = List<Map<String, dynamic>>.from(await db.from('video_library_items')
        .select('id,title,status,visibility,created_at,mux_playback_id,thumbnail_url')
        .eq('owner_user_id', uid).order('created_at', ascending: false).limit(60));
      highlights = List<Map<String, dynamic>>.from(await db.from('story_highlights')
        .select('id,title,cover_path,created_at')
        .eq('owner_user_id', uid).order('created_at', ascending: false).limit(20));
      final savedVideoRows = List<Map<String, dynamic>>.from(await db.from('saved_video_items')
        .select('video_kind,video_id,created_at')
        .eq('user_id', uid).order('created_at', ascending: false).limit(100));
      final savedShortIds = savedVideoRows.where((row) => row['video_kind'] == 'short').map((row) => row['video_id'].toString()).toList();
      final savedFullIds = savedVideoRows.where((row) => row['video_kind'] == 'full').map((row) => row['video_id'].toString()).toList();
      savedVideos = [];
      if (savedShortIds.isNotEmpty) {
        final rows = await db.from('short_video_items')
          .select('id,caption,thumbnail_path,status,visibility,created_at')
          .inFilter('id', savedShortIds);
        savedVideos.addAll(List<Map<String, dynamic>>.from(rows).map((row) => {...row, '_kind': 'short'}));
      }
      if (savedFullIds.isNotEmpty) {
        final rows = await db.from('video_library_items')
          .select('id,title,status,visibility,created_at,mux_playback_id,thumbnail_url')
          .inFilter('id', savedFullIds);
        savedVideos.addAll(List<Map<String, dynamic>>.from(rows).map((row) => {...row, '_kind': 'video'}));
      }
      final savedIds = (results[5] as List).map((row) => row['post_id'].toString()).toList();
      if (savedIds.isNotEmpty) {
        final savedRows = await db.from('posts').select('id,body,media_paths,created_at').inFilter('id', savedIds);
        final byId = {for (final row in savedRows) row['id'].toString(): Map<String, dynamic>.from(row)};
        savedPosts = savedIds.map((id) => byId[id]).whereType<Map<String, dynamic>>().toList();
      } else { savedPosts = []; }
      final ids = allPostIds;
      likes = 0;
      if (ids.isNotEmpty) {
        final reactions = await db.from('post_reactions').select('post_id')
          .eq('reaction', 'like').inFilter('post_id', ids);
        likes += (reactions as List).length;
      }
      final shortIdsForLikes = profileShorts.map((item) => item['id'].toString()).toList();
      final videoIdsForLikes = fullVideos.map((item) => item['id'].toString()).toList();
      if (shortIdsForLikes.isNotEmpty) {
        final reactions = await db.from('video_engagement').select('video_id')
          .eq('video_kind', 'short').eq('reaction', 'like').inFilter('video_id', shortIdsForLikes);
        likes += (reactions as List).length;
      }
      if (videoIdsForLikes.isNotEmpty) {
        final reactions = await db.from('video_engagement').select('video_id')
          .eq('video_kind', 'full').eq('reaction', 'like').inFilter('video_id', videoIdsForLikes);
        likes += (reactions as List).length;
      }
      final path = profile?['avatar_path']?.toString();
      avatarUrl = path == null || path.isEmpty ? null
        : await db.storage.from('nexora-media').createSignedUrl(path, 3600);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> openMenu(String value) async {
    Widget? page;
    switch (value) {
      case 'edit': page = const ProfileScreen(); break;
      case 'public':
        final uid = db.auth.currentUser?.id;
        if (uid != null) {
          page = PublicProfileScreen(userId: uid);
        }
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
        final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
          title: const Text('Sign out?'),
          content: const Text('You will need to sign in again to access your account.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Sign out')),
          ],
        ));
        if (confirmed == true) await db.auth.signOut();
        return;
    }
    if (page != null) {
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page!));
      if (mounted) {
        await load();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = (profile?['display_name'] ?? 'NEXORA member').toString();
    final handle = (profile?['username'] ?? '').toString();
    return Scaffold(
      key: scaffoldKey,
      endDrawer: _accountDrawer(),
      appBar: AppBar(
        title: Text(handle.isEmpty ? 'Profile' : '@$handle'),
        actions: [
          IconButton(tooltip: 'Account menu', onPressed: () => scaffoldKey.currentState?.openEndDrawer(), icon: const Icon(Icons.menu_rounded)),
          const SizedBox(width: 8),
        ],
      ),
      body: loading ? const Center(child: CircularProgressIndicator())
        : error != null && profile == null ? Center(child: Padding(
            padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: const Text('Try again')),
            ])))
        : RefreshIndicator(onRefresh: load, child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  height: 252,
                  width: double.infinity,
                  child: Stack(fit: StackFit.expand, children: [
                    if (coverUrl != null)
                      Image.network(
                        coverUrl!, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF202631)),
                      )
                    else
                      const ColoredBox(color: Color(0xFF202631)),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x12000000), Color(0xCC000000)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 18, bottom: 18,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12)],
                        ),
                        child: CircleAvatar(
                          radius: 43,
                          backgroundColor: const Color(0xFF242A33),
                          backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
                          child: avatarUrl == null ? const Icon(Icons.person_outline, size: 40, color: Colors.white) : null,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 118, right: 12, bottom: 24,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _coverStat('Following', following),
                          _coverStat('Followers', followers),
                          _coverStat('Likes', likes),
                          _coverStat('Subscribers', videoSubscribers),
                        ],
                      ),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                  if (verifiedScopes.contains('shorts')) const Padding(
                    padding: EdgeInsets.only(left: 5),
                    child: Tooltip(message: 'NEXORA Shorts verified', child: Icon(Icons.verified, size: 17, color: Color(0xFF4DA3FF))),
                  ),
                  if (verifiedScopes.contains('videos')) const Padding(
                    padding: EdgeInsets.only(left: 5),
                    child: Tooltip(message: 'NEXORA Videos verified', child: Icon(Icons.verified, size: 17, color: Color(0xFFC9A96E))),
                  ),
                ]),
                if (handle.isNotEmpty) Text('@$handle', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                if ((profile?['bio'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 8), Text(profile!['bio'].toString()),
                ],
                const SizedBox(height: 8),
                Text('$postCount posts', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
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
              ]),
            ),
            const Divider(height: 1),
            if (highlights.isNotEmpty) _profileHighlights(),
            const Divider(height: 1),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _profileTab('All', 0),
                _profileTab('Shorts', 1),
                _profileTab('Videos', 2),
                _profileTab('Favorites', 3),
                _profileTab('Private', 4),
              ]),
            ),
            const Divider(height: 1),
            _profileContentGrid(),
          ],
        )),
    );
  }

  Future<void> _profileContentAction(Map<String, dynamic> item, String kind, String action) async {
    final id = item['id'].toString();
    final uid = db.auth.currentUser!.id;
    try {
      if (action == 'pin') {
        final column = kind == 'post' ? 'pinned_post_ids' : 'pinned_content_ids';
        final current = List<dynamic>.from(profile?[column] ?? const [])
          .map((value) => value.toString()).toSet();
        final allPinned = <String>{
          ...List<dynamic>.from(profile?['pinned_post_ids'] ?? const []).map((value) => value.toString()),
          ...List<dynamic>.from(profile?['pinned_content_ids'] ?? const []).map((value) => value.toString()),
        };
        if (current.contains(id)) {
          current.remove(id);
        } else {
          if (allPinned.length >= 3) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('You can pin up to three items to your profile.')),
            );
            return;
          }
          current.add(id);
        }
        await db.from('profiles').update({column: current.toList()}).eq('id', uid);
        if (profile != null) profile![column] = current.toList();
      } else if (action == 'favorite' && kind != 'post') {
        final videoKind = kind == 'short' ? 'short' : 'full';
        final existing = await db.from('saved_video_items').select('id')
          .eq('user_id', uid).eq('video_kind', videoKind).eq('video_id', id).maybeSingle();
        if (existing == null) {
          await db.from('saved_video_items').insert({
            'user_id': uid, 'video_kind': videoKind, 'video_id': id,
          });
        } else {
          await db.from('saved_video_items').delete().eq('id', existing['id']).eq('user_id', uid);
        }
      }
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update this item: $e')),
      );
    }
  }

  Widget _profileTab(String label, int value) => InkWell(
    onTap: () => setState(() => tab = value),
    child: Container(
      constraints: const BoxConstraints(minWidth: 68, minHeight: 48),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(
          color: tab == value ? Theme.of(context).colorScheme.primary : Colors.transparent,
          width: 2,
        )),
      ),
      child: Text(label, style: TextStyle(
        fontSize: 13,
        fontWeight: tab == value ? FontWeight.w800 : FontWeight.w500,
        color: tab == value ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
      )),
    ),
  );

  Future<void> _viewOwnHighlight(Map<String, dynamic> highlight) async {
    try {
      final result = await db.from('story_highlight_items')
        .select('media_path,caption,sort_order')
        .eq('highlight_id', highlight['id'])
        .order('sort_order', ascending: true);
      final items = List<Map<String, dynamic>>.from(result);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => SafeArea(child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(highlight['title'].toString(),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (items.isEmpty) const Text('This highlight has no stories yet.'),
              ...items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FutureBuilder<String>(
                    future: db.storage.from('nexora-media').createSignedUrl(item['media_path'].toString(), 1800),
                    builder: (_, snap) => snap.hasData
                      ? ClipRRect(borderRadius: BorderRadius.circular(14),
                          child: Image.network(snap.data!, width: double.infinity, fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const SizedBox(height: 120,
                              child: Center(child: Text('Media unavailable')))))
                      : const SizedBox(height: 140,
                          child: Center(child: CircularProgressIndicator())),
                  ),
                  if ((item['caption'] ?? '').toString().isNotEmpty)
                    Padding(padding: const EdgeInsets.only(top: 6),
                      child: Text(item['caption'].toString())),
                ]),
              )),
            ],
          ),
        )),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to open highlight: $e')),
      );
    }
  }

  Widget _profileHighlights() => SizedBox(
    height: 112,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      children: [
        InkWell(
          onTap: () => openMenu('highlights'),
          child: Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Column(children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: const Icon(Icons.add, size: 28),
              ),
              const SizedBox(height: 5),
              const Text('New', style: TextStyle(fontSize: 11)),
            ]),
          ),
        ),
        ...highlights.map((item) => InkWell(
          onTap: () => _viewOwnHighlight(item),
          child: Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Column(children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: const Icon(Icons.auto_awesome_outlined),
              ),
              const SizedBox(height: 5),
              SizedBox(width: 68, child: Text(item['title'].toString(),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
            ]),
          ),
        )),
      ],
    ),
  );

  List<Map<String, dynamic>> _visibleProfileItems() {
    final items = <Map<String, dynamic>>[];
    if (tab == 0 || tab == 1 || tab == 4) {
      items.addAll(profileShorts.where((item) => tab != 1 || item['status'] == 'ready')
        .map((item) => {...item, '_kind': 'short'}));
    }
    if (tab == 0 || tab == 2 || tab == 4) {
      items.addAll(fullVideos.map((item) => {...item, '_kind': 'video'}));
    }
    if (tab == 0 || tab == 4) {
      items.addAll((tab == 4 ? privatePosts : posts)
        .map((item) => {...item, '_kind': 'post'}));
    }
    if (tab == 3) {
      items.addAll(savedPosts.map((item) => {...item, '_kind': 'post'}));
      items.addAll(savedVideos);
    }
    if (tab == 4) {
      items.removeWhere((item) => item['visibility'] != 'private');
      items.removeWhere((item) => item['_kind'] == 'post' &&
        !privatePosts.any((post) => post['id'].toString() == item['id'].toString()));
    }
    items.sort((a, b) {
      final pinnedIds = <String>{
        ...List<dynamic>.from(profile?['pinned_post_ids'] ?? const []).map((v) => v.toString()),
        ...List<dynamic>.from(profile?['pinned_content_ids'] ?? const []).map((v) => v.toString()),
      };
      final ap = pinnedIds.contains(a['id'].toString()) ? 0 : 1;
      final bp = pinnedIds.contains(b['id'].toString()) ? 0 : 1;
      if (tab == 0 && ap != bp) return ap.compareTo(bp);
      return DateTime.tryParse(b['created_at']?.toString() ?? '')?.compareTo(
        DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      ) ?? 0;
    });
    return items;
  }

  Widget _profileContentGrid() {
    final items = _visibleProfileItems();
    if (items.isEmpty) {
      final message = switch (tab) {
        1 => 'Your Shorts will appear here.',
        2 => 'Your long videos will appear here.',
        3 => 'Your favorite posts and videos will appear here.',
        4 => 'Your private posts and videos will appear here. Only you can see them.',
        _ => 'Your posts and videos will appear here.',
      };
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Center(child: Text(message, textAlign: TextAlign.center)),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(2),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3, crossAxisSpacing: 2, mainAxisSpacing: 2, childAspectRatio: 0.68,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        final kind = item['_kind'].toString();
        final isPrivate = item['visibility'] == 'private';
        final pinnedIds = <String>{
          ...List<dynamic>.from(profile?['pinned_post_ids'] ?? const []).map((v) => v.toString()),
          ...List<dynamic>.from(profile?['pinned_content_ids'] ?? const []).map((v) => v.toString()),
        };
        final isPinned = pinnedIds.contains(item['id'].toString());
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
              _openPost(item);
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
                  : const ColoredBox(color: Color(0xFF20242B),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
              )
            else
              ColoredBox(
                color: const Color(0xFF20242B),
                child: Center(child: Icon(
                  kind == 'video' ? Icons.play_circle_fill : Icons.article_outlined,
                  color: Colors.white, size: 34,
                )),
              ),
            if (kind != 'post') const Positioned(
              left: 6, bottom: 6,
              child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
            ),
            if (isPinned) const Positioned(
              left: 5, top: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFFE52D55), borderRadius: BorderRadius.all(Radius.circular(4))),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text('Pinned', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
            if (isPrivate) const Positioned(
              right: 5, top: 5,
              child: CircleAvatar(
                radius: 12, backgroundColor: Color(0xCC000000),
                child: Icon(Icons.lock, size: 13, color: Colors.white),
              ),
            ),
            Positioned(
              right: 2, top: 2,
              child: PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz, color: Colors.white, size: 20),
                color: const Color(0xFF20242B),
                onSelected: (action) => _profileContentAction(item, kind, action),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'pin', child: Text(isPinned ? 'Unpin' : 'Pin to profile')),
                  if (kind != 'post') PopupMenuItem(
                    value: 'favorite',
                    child: Text(savedVideos.any((saved) => saved['id'].toString() == item['id'].toString())
                      ? 'Remove from favorites' : 'Add to favorites'),
                  ),
                ],
              ),
            ),
            if (kind == 'video' || kind == 'short') Positioned(
              left: 5, right: 5, bottom: 5,
              child: Text((item['title'] ?? item['caption'] ?? '').toString(),
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700,
                  shadows: [Shadow(color: Colors.black, blurRadius: 5)])),
            ),
          ]),
        );
      },
    );
  }

  Widget _accountDrawer() => Drawer(
    child: SafeArea(
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Text('Account & settings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          _drawerItem(Icons.edit_outlined, 'Edit profile', 'edit'),
          _drawerItem(Icons.open_in_new, 'View public profile', 'public'),
          const Divider(),
          _drawerItem(Icons.badge_outlined, 'Identity switcher', 'identity'),
          _drawerItem(Icons.flag_outlined, 'Pages', 'pages'),
          _drawerItem(Icons.event_outlined, 'Events', 'events'),
          _drawerItem(Icons.shield_outlined, 'Security center', 'security'),
          _drawerItem(Icons.bookmarks_outlined, 'My library', 'library'),
          _drawerItem(Icons.insights_outlined, 'Creator analytics', 'analytics'),
          _drawerItem(Icons.play_circle_outline, 'Videos & Stream', 'stream'),
          _drawerItem(Icons.lock_outline, 'Profile & privacy', 'privacy'),
          _drawerItem(Icons.auto_awesome_outlined, 'Story highlights', 'highlights'),
          _drawerItem(Icons.palette_outlined, 'Themes', 'themes'),
          _drawerItem(Icons.help_outline, 'Help & support', 'support'),
          const Divider(),
          _drawerItem(Icons.logout, 'Sign out', 'signout'),
        ],
      ),
    ),
  );

  Widget _drawerItem(IconData icon, String title, String value) => ListTile(
    leading: Icon(icon), title: Text(title), minLeadingWidth: 24,
    onTap: () {
      Navigator.of(context).pop();
      openMenu(value);
    },
  );

  Widget _coverStat(String label, int value) => Expanded(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(
        value.toString(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 3),
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700),
      ),
    ]),
  );

  Widget _tabButton(IconData icon, int value) => Expanded(child: InkWell(
    onTap: () => setState(() => tab = value),
    child: Container(height: 48, decoration: BoxDecoration(
      border: Border(bottom: BorderSide(
        color: tab == value ? Theme.of(context).colorScheme.primary : Colors.transparent,
        width: 2))),
      child: Icon(icon, color: tab == value ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant)),
  ));

  Future<void> _editPost(Map<String, dynamic> post) async {
    final controller = TextEditingController(text: (post['body'] ?? '').toString());
    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit post'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 3,
          maxLines: 7,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'What would you like to say?',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save changes')),
        ],
      ),
    );
    if (updated != true) { controller.dispose(); return; }
    try {
      final body = controller.text.trim();
      if (body.isEmpty && List<dynamic>.from(post['media_paths'] ?? const []).isEmpty) {
        throw Exception('A post must contain text or an image.');
      }
      await db.from('posts').update({
        'body': body,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', post['id']).eq('author_user_id', db.auth.currentUser!.id);
      if (mounted) {
        Navigator.of(context).pop();
        await load();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Post updated.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not edit post: $e')));
    } finally {
      controller.dispose();
    }
  }

  Future<void> _deletePost(Map<String, dynamic> post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this post?'),
        content: const Text('This will permanently remove the post and its attached media.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final paths = List<dynamic>.from(post['media_paths'] ?? const [])
          .map((path) => path.toString()).where((path) => path.isNotEmpty).toList();
      await db.from('posts').delete()
          .eq('id', post['id']).eq('author_user_id', db.auth.currentUser!.id);
      if (paths.isNotEmpty) {
        try { await db.storage.from('nexora-media').remove(paths); } catch (_) {}
      }
      if (mounted) {
        Navigator.of(context).pop();
        await load();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Post deleted.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete post: $e')));
    }
  }

  Future<void> _togglePostLike(Map<String, dynamic> post) async {
    final uid = db.auth.currentUser!.id;
    try {
      final existing = await db.from('post_reactions').select('post_id')
          .eq('post_id', post['id']).eq('user_id', uid).maybeSingle();
      if (existing != null) {
        await db.from('post_reactions').delete()
            .eq('post_id', post['id']).eq('user_id', uid);
      } else {
        await db.from('post_reactions').insert({
          'post_id': post['id'], 'user_id': uid, 'reaction': 'like',
        });
      }
      if (mounted) {
        await load();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(existing == null ? 'Post liked.' : 'Like removed.'),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update like: $e')));
    }
  }

  Future<void> _openPost(Map<String, dynamic> post) async {
    final media = List<dynamic>.from(post['media_paths'] ?? const []);
    try {
      final urls = <String>[];
      for (final path in media) {
        urls.add(await db.storage.from('nexora-media').createSignedUrl(path.toString(), 900));
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(dialogContext).size.height * 0.82),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((post['body'] ?? '').toString().trim().isNotEmpty)
                    Text(post['body'].toString(), style: Theme.of(dialogContext).textTheme.bodyLarge),
                  ...urls.map((url) => Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(url, width: double.infinity, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text('This media is unavailable'),
                        ),
                      ),
                    ),
                  )),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _togglePostLike(post),
                        icon: const Icon(Icons.favorite_border),
                        label: const Text('Like'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _editPost(post),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _deletePost(post),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to open this post: $e')),
        );
      }
    }
  }

  Widget _shortsProfileSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        height: 116,
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF111318),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF343943)),
        ),
        child: Row(children: [
          const Icon(Icons.play_circle_fill, color: Color(0xFF4DA3FF), size: 42),
          const SizedBox(width: 14),
          Expanded(child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('SHORTS', style: TextStyle(
                color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900,
                letterSpacing: 1.8)),
              SizedBox(height: 4),
              Text('Vertical videos · your creator space',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          )),
          Text('${profileShorts.length}',
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
        ]),
      ),
      if (profileShorts.isEmpty)
        const Padding(padding: EdgeInsets.all(32),
          child: Center(child: Text('Your Shorts will appear here.')))
      else
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(2),
          itemCount: profileShorts.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, crossAxisSpacing: 2, mainAxisSpacing: 2,
            childAspectRatio: 0.62),
          itemBuilder: (context, index) {
            final item = profileShorts[index];
            final path = item['thumbnail_path']?.toString();
            return Stack(fit: StackFit.expand, children: [
              if (path != null && path.isNotEmpty)
                FutureBuilder<String>(
                  future: db.storage.from('nexora-media').createSignedUrl(path, 900),
                  builder: (_, snap) => snap.hasData
                    ? Image.network(snap.data!, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                          color: Colors.black12, child: Icon(Icons.video_file_outlined)))
                    : const ColoredBox(color: Colors.black12,
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                )
              else
                const ColoredBox(color: Color(0xFF20242B),
                  child: Center(child: Icon(Icons.play_circle_outline, color: Colors.white, size: 34))),
              Positioned(left: 6, right: 6, bottom: 6, child: Text(
                (item['caption'] ?? 'NEXORA Short').toString(),
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 11,
                  fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 5, color: Colors.black)]))),
            ]);
          },
        ),
    ]);
  }

  Widget _postGrid(List<Map<String, dynamic>> items, {required String emptyMessage}) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(36),
        child: Center(child: Text(emptyMessage)),
      );
    }
    return GridView.builder(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(2),
      itemCount: items.length, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3, crossAxisSpacing: 2, mainAxisSpacing: 2, childAspectRatio: 0.82),
      itemBuilder: (context, index) {
        final post = items[index];
        final media = List<dynamic>.from(post['media_paths'] ?? const []);
        if (media.isEmpty) {
          return InkWell(
          onTap: () => _openPost(post),
          child: Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.all(8),
            child: Center(child: Text((post['body'] ?? 'Text post').toString(),
              maxLines: 5, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11))),
          ),
          );
        }
        return InkWell(
          onTap: () => _openPost(post),
          child: FutureBuilder<String>(
          future: db.storage.from('nexora-media').createSignedUrl(media.first.toString(), 900),
          builder: (_, snap) => snap.hasData
            ? Image.network(snap.data!, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black12, child: Icon(Icons.image_not_supported_outlined)))
            : const ColoredBox(color: Colors.black12, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          ),
        );
      },
    );
  }
}
