import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'arcade_screen.dart';
import 'creator_analytics_screen.dart';
import 'digital_store_screen.dart';
import 'events_screen.dart';
import 'group_conversation_screen.dart';
import 'lens_screen.dart';
import 'message_requests_screen.dart';
import 'nexora_keyboard.dart';
import 'pages_screen.dart';
import 'public_profile_screen.dart';
import 'rex_assistant_screen.dart';
import 'stream_screen.dart';
import 'video_channel_subscription_widget.dart';
import 'video_engagement_widget.dart';
import 'video_playlists_screen.dart';
import 'video_watch_screen.dart';

final db = Supabase.instance.client;

Future<void> reportNexoraContent(
  BuildContext context, {
  required String targetType,
  required String targetId,
}) async {
  final details = TextEditingController();
  String reason = 'other';
  final submitted = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: Text('Report $targetType'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            initialValue: reason,
            decoration: const InputDecoration(labelText: 'Reason'),
            items: const [
              DropdownMenuItem(value: 'harassment', child: Text('Harassment or bullying')),
              DropdownMenuItem(value: 'spam', child: Text('Spam or misleading content')),
              DropdownMenuItem(value: 'hate', child: Text('Hateful or abusive content')),
              DropdownMenuItem(value: 'sexual', child: Text('Sexual or explicit content')),
              DropdownMenuItem(value: 'violence', child: Text('Violence or dangerous content')),
              DropdownMenuItem(value: 'other', child: Text('Other')),
            ],
            onChanged: (value) => refresh(() => reason = value ?? 'other'),
          ),
          const SizedBox(height: 12),
          NexoraInputField(
            controller: details,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Additional details (optional)',
              border: OutlineInputBorder(),
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit report')),
        ],
      ),
    ),
  );
  if (submitted != true) {
    details.dispose();
    return;
  }
  try {
    await db.from('content_reports').insert({
      'reporter_user_id': db.auth.currentUser!.id,
      'target_type': targetType,
      'target_id': targetId,
      'reason': reason,
      'details': details.text.trim(),
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report submitted for review.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to submit report: $e')),
      );
    }
  } finally {
    details.dispose();
  }
}

class DestinationScreen extends StatefulWidget {
  const DestinationScreen({super.key, required this.index});
  final int index;
  @override
  State<DestinationScreen> createState() => _DestinationScreenState();
}

class _DestinationScreenState extends State<DestinationScreen> {
  static final Map<String, List<Map<String, dynamic>>> _homeFeedCache = {};
  bool loading = false;
  String? error;
  List<Map<String, dynamic>> rows = [];
  final Set<String> followedIds = {};
  final Set<String> pendingFollowRequestIds = {};
  final composer = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  XFile? _postImage;
  List<Map<String, dynamic>> stories = [];
  final Map<String, Future<String>> _avatarUrlCache = {};
  double _rexRight = 18;
  double _rexBottom = 112;
  String feedPreference = 'for_you';
  late final Stream<List<Map<String, dynamic>>> pendingRequestsStream;

  static const titles = ['PULSE', 'VIDEOS', 'CONNECT', 'SNAPSHOT', 'ARCADE', 'DISCOVER'];
  static const descriptions = [
    'A thoughtful space for updates, people and communities.',
    'Watch full-length NEXORA videos and explore creator channels.',
    'Private conversations, groups, channels and calls.',
    'Camera, effects, filters, stories and creative moments.',
    'Games, challenges and friendly competition.',
    'Find communities, creators, services and new interests.',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.index == 2) {
      final userId = db.auth.currentUser!.id;
      pendingRequestsStream = db.from('message_requests')
          .stream(primaryKey: ['id'])
          .eq('recipient_user_id', userId);
    }
    load();
  }

  @override
  void dispose() {
    composer.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (!mounted) return;
    final cacheUserId = db.auth.currentUser?.id;
    final cachedFeed = widget.index == 0 && cacheUserId != null
        ? _homeFeedCache[cacheUserId]
        : null;
    setState(() {
      loading = cachedFeed == null;
      error = null;
      if (cachedFeed != null) rows = List<Map<String, dynamic>>.from(cachedFeed);
    });
    try {
      switch (widget.index) {
        case 0:
          final uid = db.auth.currentUser!.id;
          final preferences = await db.from('user_preferences').select('feed_preference')
            .eq('user_id', uid).maybeSingle();
          feedPreference = (preferences?['feed_preference'] ?? 'for_you').toString();
          final following = await db.from('follows').select('followed_user_id')
            .eq('follower_user_id', uid);
          followedIds
            ..clear()
            ..addAll(List<Map<String, dynamic>>.from(following)
              .map((item) => item['followed_user_id'].toString()));
          final pendingFollowRequests = await db.from('follow_requests')
              .select('target_user_id')
              .eq('requester_user_id', uid)
              .eq('status', 'pending');
          pendingFollowRequestIds
            ..clear()
            ..addAll(List<Map<String, dynamic>>.from(pendingFollowRequests)
              .map((item) => item['target_user_id'].toString()));
          if (feedPreference == 'following' && followedIds.isEmpty) {
            rows = [];
          } else {
            final publicQuery = db.from('posts')
                .select('id,author_user_id,body,media_paths,created_at,profiles!posts_author_profile_fkey(username,display_name,avatar_path),identities!posts_identity_id_fkey(display_name,identity_type)')
                .eq('visibility', 'public');
            final filteredPublicQuery = feedPreference == 'following'
                ? publicQuery.inFilter('author_user_id', followedIds.toList())
                : publicQuery;
            final publicPosts = await filteredPublicQuery
                .order('created_at', ascending: false).limit(40);
            final followerPosts = followedIds.isEmpty
                ? <Map<String, dynamic>>[]
                : await db.from('posts')
                    .select('id,author_user_id,body,media_paths,created_at,profiles!posts_author_profile_fkey(username,display_name,avatar_path),identities!posts_identity_id_fkey(display_name,identity_type)')
                    .eq('visibility', 'followers')
                    .inFilter('author_user_id', followedIds.toList())
                    .order('created_at', ascending: false)
                    .limit(40);
            final combinedById = <String, Map<String, dynamic>>{
              for (final post in [
                ...List<Map<String, dynamic>>.from(publicPosts),
                ...List<Map<String, dynamic>>.from(followerPosts),
              ]) post['id'].toString(): post,
            };
            final combinedPosts = combinedById.values.toList();
            if (feedPreference == 'for_you' && combinedPosts.isNotEmpty) {
              final postIds = combinedPosts.map((post) => post['id'].toString()).toList();
              final engagement = await Future.wait([
                db.from('post_reactions').select('post_id').inFilter('post_id', postIds),
                db.from('post_comments').select('post_id').inFilter('post_id', postIds),
              ]);
              final scores = <String, double>{for (final id in postIds) id: 0};
              for (final reaction in List<Map<String, dynamic>>.from(engagement[0])) {
                final id = reaction['post_id'].toString();
                scores[id] = (scores[id] ?? 0) + 2;
              }
              for (final comment in List<Map<String, dynamic>>.from(engagement[1])) {
                final id = comment['post_id'].toString();
                scores[id] = (scores[id] ?? 0) + 3;
              }
              final now = DateTime.now().toUtc();
              for (final post in combinedPosts) {
                final id = post['id'].toString();
                final created = DateTime.tryParse(post['created_at'].toString())?.toUtc();
                final ageHours = created == null
                    ? 48.0
                    : now.difference(created).inMinutes / 60;
                final recency = (48 - ageHours).clamp(0.0, 48.0) / 12;
                final followedBoost = followedIds.contains(post['author_user_id'].toString()) ? 2.0 : 0.0;
                scores[id] = (scores[id] ?? 0) + recency + followedBoost;
              }
              combinedPosts.sort((a, b) => (scores[b['id'].toString()] ?? 0)
                  .compareTo(scores[a['id'].toString()] ?? 0));
            } else {
              combinedPosts.sort((a, b) => DateTime.parse(b['created_at'].toString())
                  .compareTo(DateTime.parse(a['created_at'].toString())));
            }
            rows = combinedPosts.take(40).toList();
          }
          final storyData = await db.from('stories').select('id,author_user_id,media_path,caption,expires_at,created_at').gt('expires_at', DateTime.now().toUtc().toIso8601String()).order('created_at', ascending: false).limit(30);
          stories = List<Map<String, dynamic>>.from(storyData);
          break;
        case 1:
          final uid = db.auth.currentUser!.id;
          final followingRows = await db.from('follows')
              .select('followed_user_id')
              .eq('follower_user_id', uid);
          final videoFollowingIds = followingRows
              .map((row) => row['followed_user_id'].toString())
              .toList();
          final publicVideos = await db.from('video_library_items')
              .select('id,title,description,created_at,channel_id,video_channels(id,name)')
              .eq('status', 'ready')
              .eq('visibility', 'public')
              .order('created_at', ascending: false)
              .limit(40);
          final followerVideos = videoFollowingIds.isEmpty
              ? <Map<String, dynamic>>[]
              : await db.from('video_library_items')
                  .select('id,title,description,created_at,channel_id,video_channels(id,name)')
                  .eq('status', 'ready')
                  .eq('visibility', 'followers')
                  .inFilter('owner_user_id', videoFollowingIds)
                  .order('created_at', ascending: false)
                  .limit(40);
          final combinedVideos = <Map<String, dynamic>>[
            ...List<Map<String, dynamic>>.from(publicVideos),
            ...List<Map<String, dynamic>>.from(followerVideos),
          ]..sort((a, b) => DateTime.parse(b['created_at'].toString())
              .compareTo(DateTime.parse(a['created_at'].toString())));
          rows = combinedVideos.take(40).toList();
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
      if (widget.index == 0 && cacheUserId != null) {
        _homeFeedCache[cacheUserId] = List<Map<String, dynamic>>.from(rows);
      }
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() { loading = false; });
    }
  }

  Future<void> publishPost() async {
    final body = composer.text.trim();
    if (body.isEmpty && _postImage == null) {
      if (mounted) setState(() => error = 'Write something or add a photo before posting.');
      return;
    }
    if (loading) return;
    setState(() { loading = true; error = null; });
    String? uploadedPath;
    try {
      final userId = db.auth.currentUser?.id;
      if (userId == null) throw Exception('Sign in again before publishing.');
      final activeIdentity = await db.from('identities').select('id')
        .eq('owner_user_id', userId).eq('is_active', true).maybeSingle();
      final mediaPaths = <String>[];
      final image = _postImage;
      if (image != null) {
        final bytes = await image.readAsBytes();
        if (bytes.isEmpty || bytes.length > 15 * 1024 * 1024) {
          throw Exception('Choose an image smaller than 15 MB.');
        }
        final ext = image.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
        uploadedPath = '$userId/posts/${DateTime.now().microsecondsSinceEpoch}.$ext';
        await db.storage.from('nexora-media').uploadBinary(uploadedPath, bytes,
          fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg', upsert: false));
        mediaPaths.add(uploadedPath);
      }
      await db.from('posts').insert({
        'author_user_id': userId,
        'identity_id': activeIdentity?['id'],
        'body': body,
        'media_paths': mediaPaths,
        'visibility': 'public',
      }).select('id').single();
      composer.clear();
      if (mounted) {
        setState(() => _postImage = null);
      }
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your post is now live.')),
        );
      }
    } catch (e) {
      if (uploadedPath != null) {
        try {
          await db.storage.from('nexora-media').remove([uploadedPath]);
        } catch (_) {}
      }
      if (mounted) setState(() { error = 'Unable to publish post: $e'; loading = false; });
    }
  }

  Future<void> createStory() async {
    if (loading) return;
    String? uploadedPath;
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
      if (file == null) return;
      setState(() { loading = true; error = null; });
      final userId = db.auth.currentUser?.id;
      if (userId == null) throw Exception('Sign in again before publishing a story.');
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 15 * 1024 * 1024) {
        throw Exception('Choose an image smaller than 15 MB.');
      }
      final ext = file.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      uploadedPath = '$userId/stories/${DateTime.now().microsecondsSinceEpoch}.$ext';
      await db.storage.from('nexora-media').uploadBinary(uploadedPath, bytes,
        fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg', upsert: false));
      await db.from('stories').insert({
        'author_user_id': userId,
        'media_path': uploadedPath,
        'caption': '',
      }).select('id').single();
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your story is live for 24 hours.')),
        );
      }
    } catch (e) {
      if (uploadedPath != null) {
        try { await db.storage.from('nexora-media').remove([uploadedPath]); } catch (_) {}
      }
      if (mounted) setState(() { error = 'Unable to publish story: $e'; loading = false; });
    }
  }

  Future<void> openStory(Map<String, dynamic> story) async {
    try {
      final url = await db.storage.from('nexora-media').createSignedUrl(story['media_path'].toString(), 900);
      await db.from('story_views').upsert({'story_id': story['id'], 'viewer_user_id': db.auth.currentUser!.id}, onConflict: 'story_id,viewer_user_id', ignoreDuplicates: true);
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (ctx) => Dialog.fullscreen(child: Stack(fit: StackFit.expand, children: [
        Container(color: Colors.black, alignment: Alignment.center, child: Image.network(url, fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Center(child: Text('Story unavailable', style: TextStyle(color: Colors.white))))),
        Positioned(top: 24, right: 12, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: Colors.white))),
        if ((story['caption'] ?? '').toString().isNotEmpty) Positioned(left: 20, right: 20, bottom: 32,
          child: Text(story['caption'].toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
      ])));
    } catch (e) {
      if (mounted) setState(() => error = 'Unable to open story: $e');
    }
  }

  Future<void> createDirectConversation() async {
    final username = composer.text.trim().replaceFirst(RegExp(r'^@'), '');
    if (username.length < 3) return;
    setState(() { loading = true; error = null; });
    try {
      final recipient = await db.from('profiles').select('id,username').eq('username', username).maybeSingle();
      if (recipient == null) throw Exception('No NEXORA account found for @$username.');
      final me = db.auth.currentUser!.id;
      final recipientId = recipient['id'].toString();
      if (recipientId == me) throw Exception('You cannot start a chat with yourself.');

      final existing = await db.from('conversation_members')
        .select('conversation_id,conversations!inner(conversation_type)')
        .eq('user_id', me)
        .eq('conversations.conversation_type', 'direct');
      String? conversationId;
      for (final membership in List<Map<String, dynamic>>.from(existing)) {
        final match = await db.from('conversation_members')
          .select('conversation_id')
          .eq('conversation_id', membership['conversation_id'])
          .eq('user_id', recipientId)
          .maybeSingle();
        if (match != null) {
          conversationId = membership['conversation_id'].toString();
          break;
        }
      }

      if (conversationId == null) {
        final followsMe = await db.from('follows').select('follower_user_id')
          .eq('follower_user_id', recipientId).eq('followed_user_id', me).maybeSingle();
        if (followsMe == null) {
          final pending = await db.from('message_requests').select('id')
            .eq('requester_user_id', me).eq('recipient_user_id', recipientId)
            .eq('status', 'pending').maybeSingle();
          if (pending == null) {
            await db.from('message_requests').insert({
              'requester_user_id': me,
              'recipient_user_id': recipientId,
              'initial_message': 'I would like to connect with you on NEXORA.',
            });
          }
          composer.clear();
          if (mounted) {
            setState(() { loading = false; });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(pending == null
                ? 'Message request sent to @$username.'
                : 'Your request to @$username is still pending.')),
            );
          }
          await load();
          return;
        }

        final conversation = await db.from('conversations').insert({
          'conversation_type': 'direct',
          'created_by': me,
        }).select('id').single();
        conversationId = conversation['id'].toString();
        await db.from('conversation_members').insert([
          {'conversation_id': conversationId, 'user_id': me, 'member_role': 'owner'},
          {'conversation_id': conversationId, 'user_id': recipientId, 'member_role': 'member'},
        ]);
      }

      composer.clear();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
        ConversationScreen(conversationId: conversationId!, title: '@$username')));
      await load();
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString().contains('message_requests')
            ? 'This member is not accepting message requests right now.'
            : e.toString();
          loading = false;
        });
      }
    }
  }

  Future<void> toggleFollow(String targetUserId) async {
    final me = db.auth.currentUser!.id;
    if (targetUserId == me || pendingFollowRequestIds.contains(targetUserId)) return;
    try {
      if (followedIds.contains(targetUserId)) {
        await db.from('follows').delete()
          .eq('follower_user_id', me).eq('followed_user_id', targetUserId);
        followedIds.remove(targetUserId);
      } else {
        final profile = await db.from('profiles').select('account_private')
          .eq('id', targetUserId).maybeSingle();
        if (profile?['account_private'] == true) {
          await db.from('follow_requests').insert({
            'requester_user_id': me,
            'target_user_id': targetUserId,
            'status': 'pending',
          });
          pendingFollowRequestIds.add(targetUserId);
        } else {
          await db.from('follows').insert({
            'follower_user_id': me, 'followed_user_id': targetUserId,
          });
          followedIds.add(targetUserId);
        }
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> openMemberProfile(String userId) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PublicProfileScreen(userId: userId),
    ));
  }

  Future<void> choosePostReaction(String postId) async {
    const reactions = <String, String>{
      'like': 'Like', 'love': 'Love', 'laugh': 'Laugh',
      'wow': 'Wow', 'support': 'Support',
    };
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('React to this post', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: reactions.entries.map((entry) =>
            ActionChip(label: Text(entry.value), onPressed: () => Navigator.pop(ctx, entry.key)),
          ).toList()),
        ]),
      )),
    );
    if (selected == null) return;
    try {
      await db.from('post_reactions').upsert({
        'post_id': postId, 'user_id': db.auth.currentUser!.id,
        'reaction': selected,
      }, onConflict: 'post_id,user_id');
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> reportPost(String postId) async {
    await reportNexoraContent(
      context,
      targetType: 'post',
      targetId: postId,
    );
  }

  Future<Map<String, int>> _postStats(String postId) async {
    final reactions = await db.from('post_reactions').select('post_id')
      .eq('post_id', postId).eq('reaction', 'like');
    final comments = await db.from('post_comments').select('id')
      .eq('post_id', postId);
    return {
      'likes': List<Map<String, dynamic>>.from(reactions).length,
      'comments': List<Map<String, dynamic>>.from(comments).length,
    };
  }

  Future<void> toggleLike(String postId) async {
    try {
      final userId = db.auth.currentUser!.id;
      final existing = await db.from('post_reactions').select('reaction')
        .eq('post_id', postId).eq('user_id', userId).maybeSingle();
      if (existing?['reaction'] == 'like') {
        await db.from('post_reactions').delete()
          .eq('post_id', postId).eq('user_id', userId);
      } else {
        await db.from('post_reactions').upsert({
          'post_id': postId, 'user_id': userId, 'reaction': 'like',
        }, onConflict: 'post_id,user_id');
      }
      if (mounted) await load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> joinCircle(String circleId) async {
    try {
      final userId = db.auth.currentUser!.id;
      final existing = await db.from('circle_members').select('circle_id')
        .eq('circle_id', circleId).eq('user_id', userId).maybeSingle();
      if (existing == null) {
        await db.from('circle_members').insert({
          'circle_id': circleId, 'user_id': userId, 'member_role': 'member',
        });
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Circle joined.')));
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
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
    return Stack(
      children: [
        RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(titles[index], style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, letterSpacing: 2, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(descriptions[index], style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          if (index == 1) ...[
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const VideoPlaylistsScreen(),
              )),
              icon: const Icon(Icons.playlist_play_outlined),
              label: const Text('Your library · Watch later'),
            )),
          ],
          const SizedBox(height: 22),
          if (index == 0) ...[
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'for_you', label: Text('For You')),
                ButtonSegment(value: 'following', label: Text('Following')),
                ButtonSegment(value: 'latest', label: Text('Latest')),
              ],
              selected: {feedPreference},
              onSelectionChanged: (values) async {
                final next = values.first;
                setState(() => feedPreference = next);
                try {
                  await db.from('user_preferences').upsert({
                    'user_id': db.auth.currentUser!.id,
                    'feed_preference': next,
                  }, onConflict: 'user_id');
                  await load();
                } catch (e) {
                  if (mounted) setState(() => error = e.toString());
                }
              },
            ),
            const SizedBox(height: 14),
          ],
          if (index == 1) ...[
            Card(child: ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('My video studio'),
              subtitle: const Text('Upload and manage private video drafts'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StreamScreen())),
            )),
          ],
          if (index == 4) ...[
            Card(child: ListTile(
              leading: const Icon(Icons.sports_esports_outlined),
              title: const Text('Play Tic Tac Toe'),
              subtitle: const Text('Two players can take turns on this device'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ArcadeScreen())),
            )),
          ],
          if (index == 3) ...[
            Card(child: ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Open NEXORA Snapshot'),
              subtitle: const Text('Capture photos and videos or choose media from your library'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LensScreen())),
            )),
          ],
          if (index == 0) ...[
            _storyRail(),
            _composer('Share an update with your audience', publishPost, 'Post'),
          ],
          if (index == 2) ...[
            _composer('Enter a NEXORA username to start a direct chat', createDirectConversation, 'Start chat'),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: pendingRequestsStream,
              builder: (context, snapshot) {
                final count = snapshot.data?.where((row) => row['status'] == 'pending').length ?? 0;
                return Card(child: ListTile(
                  leading: const Icon(Icons.mark_chat_unread_outlined),
                  title: const Text('Message requests'),
                  subtitle: Text(snapshot.hasError
                    ? 'Unable to load requests'
                    : count == 0
                      ? 'Review messages from new people'
                      : '$count pending request${count == 1 ? '' : 's'} waiting for you'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (count > 0) Container(
                      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.center,
                      child: Text('$count', style: const TextStyle(
                        color: Color(0xFF101010), fontSize: 12, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right),
                  ]),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const MessageRequestsScreen(),
                    ));
                    if (mounted) setState(() {});
                    await load();
                  },
                ));
              },
            ),
            Card(child: ListTile(
              leading: const Icon(Icons.group_add_outlined),
              title: const Text('Create group conversation'),
              subtitle: const Text('Add multiple NEXORA usernames'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GroupConversationScreen())),
            )),
          ],
          if (index == 5) ...[
            Text('Quick access',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            _exploreShortcuts(),
            const SizedBox(height: 18),
            _composer('Create a public Circle', createCircle, 'Create Circle'),
          ],
          if (loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (error != null) _errorCard(error!),
          if (!loading && error == null && rows.isEmpty && [0, 1, 2, 5].contains(index)) _emptyState(index),
          ...rows.map((row) => _rowCard(index, row)),

        ],
      ),
    ),
    if (index == 2)
      Positioned(
            right: _rexRight,
            bottom: _rexBottom,
            child: GestureDetector(
              onPanUpdate: (details) {
                final size = MediaQuery.sizeOf(context);
                setState(() {
                  _rexRight = (_rexRight - details.delta.dx).clamp(8.0, size.width - 72);
                  _rexBottom = (_rexBottom - details.delta.dy).clamp(88.0, size.height - 132);
                });
              },
              child: FloatingActionButton.small(
                heroTag: 'nexora-rex-assistant',
                tooltip: 'Open Rex AI',
                backgroundColor: const Color(0xFFC9A96E),
                foregroundColor: const Color(0xFF101010),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const RexAssistantScreen(),
                )),
                child: const Icon(Icons.auto_awesome),
              ),
            ),
          ),
      ],
    );
  }

  Widget _storyRail() => SizedBox(height: 112, child: ListView(scrollDirection: Axis.horizontal, children: [
    InkWell(onTap: createStory, borderRadius: BorderRadius.circular(14), child: Container(width: 76, margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
      child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_circle_outline, size: 30), SizedBox(height: 6), Text('Add story', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700))]))),
    ...stories.map((story) => InkWell(onTap: () => openStory(story), borderRadius: BorderRadius.circular(14), child: Container(width: 76, margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2)),
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: FutureBuilder<String>(
        future: db.storage.from('nexora-media').createSignedUrl(story['media_path'].toString(), 900),
        builder: (_, snap) => snap.hasData ? Image.network(snap.data!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_outlined)) : const Center(child: CircularProgressIndicator(strokeWidth: 2))))))),
  ]));

  Widget _composer(String hint, VoidCallback action, String button) => Card(
    color: Theme.of(context).colorScheme.surface,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        NexoraInputField(controller: composer, minLines: 1, maxLines: 4,
          decoration: InputDecoration(hintText: hint, border: InputBorder.none)),
        if (_postImage != null) ...[
          const SizedBox(height: 8),
          Row(children: [const Icon(Icons.image_outlined), Expanded(child: Text(_postImage!.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
            IconButton(onPressed: () => setState(() => _postImage = null), icon: const Icon(Icons.close))]),
        ],
        const Divider(height: 18),
        Row(children: [
          IconButton(tooltip: 'Add photo', onPressed: loading ? null : () async {
            final image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1800);
            if (image != null && mounted) setState(() => _postImage = image);
          }, icon: const Icon(Icons.photo_outlined)),
          const Spacer(),
          FilledButton(onPressed: loading ? null : action, child: Text(button)),
        ]),
      ]),
    ),
  );

  Widget _profileAvatar(String? path) {
    if (path == null || path.isEmpty) {
      return CircleAvatar(radius: 22, backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Icon(Icons.person_outline));
    }
    final future = _avatarUrlCache.putIfAbsent(path, () =>
        db.storage.from('nexora-media').createSignedUrl(path, 3600));
    return FutureBuilder<String>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return CircleAvatar(radius: 22, backgroundImage: NetworkImage(snapshot.data!));
        }
        return CircleAvatar(radius: 22, backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: snapshot.hasError ? const Icon(Icons.person_outline) : const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)));
      },
    );
  }

  Widget _rowCard(int index, Map<String, dynamic> row) {
    if (index == 0) {
      final profile = row['profiles'] as Map<String, dynamic>? ?? {};
      final identity = row['identities'] as Map<String, dynamic>? ?? {};
      final name = (identity['display_name'] ?? profile['display_name'] ?? profile['username'] ?? 'NEXORA member').toString();
      return InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PostDetailScreen(postId: row['id'].toString()),
        )),
        child: Card( margin: const EdgeInsets.only(bottom: 12),
        child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              InkWell(onTap: () => openMemberProfile(row['author_user_id'].toString()), child: _profileAvatar(profile['avatar_path']?.toString())),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(onTap: () => openMemberProfile(row['author_user_id'].toString()), child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700))),
                if ((profile['username'] ?? '').toString().isNotEmpty)
                  Text('@${profile['username']}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
              ])),
              if (row['author_user_id'] != db.auth.currentUser!.id) ...[
                TextButton(
                  onPressed: () => toggleFollow(row['author_user_id'].toString()),
                  child: Text(followedIds.contains(row['author_user_id'].toString()) ? 'Following' : pendingFollowRequestIds.contains(row['author_user_id'].toString()) ? 'Requested' : 'Follow'),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Member actions',
                  onSelected: (value) {
                    if (value == 'report') {
                      reportNexoraContent(
                        context,
                        targetType: 'user',
                        targetId: row['author_user_id'].toString(),
                      );
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'report', child: Text('Report member')),
                  ],
                ),
              ],
            ]),
            const SizedBox(height: 10),
            if ((row['body'] ?? '').toString().isNotEmpty) Text((row['body'] ?? '').toString()),
            ...((row['media_paths'] as List<dynamic>? ?? const <dynamic>[]).map((path) => Padding(padding: const EdgeInsets.only(top: 10), child: FutureBuilder<String>(
              future: db.storage.from('nexora-media').createSignedUrl(path.toString(), 900),
              builder: (_, snap) => snap.hasData ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(snap.data!, width: double.infinity, height: 240, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Text('Image unavailable'))) : const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(strokeWidth: 2))))))),
            const SizedBox(height: 12),
            Text(_date(row['created_at']), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
            const Divider(height: 20),
            FutureBuilder<Map<String, int>>(
              future: _postStats(row['id'].toString()),
              builder: (context, snapshot) {
                final stats = snapshot.data ?? const <String, int>{};
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Text('${stats['likes'] ?? 0} ${(stats['likes'] ?? 0) == 1 ? 'like' : 'likes'}',
                      style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(width: 14),
                    Text('${stats['comments'] ?? 0} ${(stats['comments'] ?? 0) == 1 ? 'comment' : 'comments'}',
                      style: Theme.of(context).textTheme.bodySmall),
                  ]),
                );
              },
            ),
            Row(children: [
              GestureDetector(
                onLongPress: () => choosePostReaction(row['id'].toString()),
                child: TextButton.icon(onPressed: () => toggleLike(row['id'].toString()),
                  icon: const Icon(Icons.thumb_up_alt_outlined, size: 18), label: const Text('Like')),
              ),
              TextButton.icon(onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
                  PostCommentsScreen(postId: row['id'].toString())));
                if (mounted) await load();
              }, icon: const Icon(Icons.mode_comment_outlined, size: 18),
                label: const Text('Comment')),
              TextButton.icon(onPressed: () => reportPost(row['id'].toString()),
                icon: const Icon(Icons.flag_outlined, size: 18), label: const Text('Report')),
            ]),
          ]))),
      );
    }
    if (index == 1) {
      final channel = row['video_channels'] as Map<String, dynamic>? ?? {};
      return Card( child: Column(
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.play_arrow_rounded)),
            title: Text((row['title'] ?? 'Video').toString()),
            subtitle: Text('${channel['name'] ?? 'NEXORA creator'} · ${row['description'] ?? ''}'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => VideoWatchScreen(videoId: row['id'].toString()),
            )),
            trailing: IconButton(
              tooltip: 'Report video',
              icon: const Icon(Icons.flag_outlined),
              onPressed: () => reportNexoraContent(
                context,
                targetType: 'video',
                targetId: row['id'].toString(),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VideoWatchScreen(videoId: row['id'].toString()))),
            icon: const Icon(Icons.play_circle_outline), label: const Text('Watch video'),
          ),
          if (row['channel_id'] != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: VideoChannelSubscriptionWidget(channelId: row['channel_id'].toString()),
            ),
          VideoEngagementWidget(videoId: row['id'].toString()),
        ],
      ));
    }
    if (index == 2) {
      final c = row['conversations'] as Map<String, dynamic>? ?? {};
      return Card(color: const Color(0xFF171717), child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.forum_outlined)),
        title: Text((c['title'] ?? 'Direct conversation').toString()),
        subtitle: Text((c['conversation_type'] ?? 'direct').toString()),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
          ConversationScreen(conversationId: c['id'].toString(), title: (c['title'] ?? 'Conversation').toString()))),
      ));
    }
    return Card(color: const Color(0xFF171717), child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.groups_2_outlined)),
      title: Text((row['name'] ?? 'Circle').toString()),
      subtitle: Text((row['description'] ?? 'Public community').toString()),
      trailing: Wrap(spacing: 2, children: [
        FilledButton.tonal(onPressed: () => joinCircle(row['id'].toString()), child: const Text('Join')),
        IconButton(
          tooltip: 'Report Circle',
          onPressed: () => reportNexoraContent(
            context,
            targetType: 'circle',
            targetId: row['id'].toString(),
          ),
          icon: const Icon(Icons.flag_outlined),
        ),
      ]),
    ));
  }

  Widget _emptyState(int index) => Padding(padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(children: [
      Icon(index == 0 ? Icons.dynamic_feed_outlined : index == 2 ? Icons.forum_outlined : Icons.explore_outlined, size: 34, color: Theme.of(context).colorScheme.onSurfaceVariant),
      const SizedBox(height: 10),
      Text(index == 0 ? 'No public posts yet' : index == 1 ? 'No public videos yet' : index == 2 ? 'Your conversations will appear here' : 'No public Circles yet',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      Text('Pull down to refresh', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
    ]));

  Widget _errorCard(String value) => Card(color: Theme.of(context).colorScheme.errorContainer,
    child: Padding(padding: const EdgeInsets.all(14), child: Text(value, style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer, fontWeight: FontWeight.w600))));

  Widget _exploreShortcuts() {
    final items = <(String, IconData, VoidCallback)>[
      ('Long videos', Icons.video_library_outlined, () {
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const DestinationScreen(index: 1),
        ));
      }),
      ('Video studio', Icons.movie_outlined, () {
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const StreamScreen(),
        ));
      }),
      ('Arcade', Icons.sports_esports_outlined, () {
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const ArcadeScreen(),
        ));
      }),
      ('Digital store', Icons.storefront_outlined, () {
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const DigitalStoreScreen(),
        ));
      }),
      ('Creator analytics', Icons.analytics_outlined, () {
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const CreatorAnalyticsScreen(),
        ));
      }),
      ('Events', Icons.event_outlined, () {
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const EventsScreen(),
        ));
      }),
      ('Pages', Icons.article_outlined, () {
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const PagesScreen(),
        ));
      }),
      ('Rex AI', Icons.auto_awesome, () {
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const RexAssistantScreen(),
        ));
      }),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.15,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: item.$3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(item.$2, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      item.$1,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year} · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}


class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.postId});
  final String postId;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final db = Supabase.instance.client;
  Map<String, dynamic>? post;
  String? mediaUrl;
  String? mediaError;
  bool loading = true;
  bool liked = false;
  int likes = 0;
  int comments = 0;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      // Load the post itself first. Optional profile, media and engagement
      // requests must not turn a valid post into a full-screen error state.
      final rawRow = await db.from('posts').select(
        'id,author_user_id,identity_id,body,media_paths,created_at',
      ).eq('id', widget.postId).single();
      final row = Map<String, dynamic>.from(rawRow);
      // Fetch display metadata separately so a missing optional relation never
      // prevents the actual post from opening.
      try {
        final profileRow = await db.from('profiles')
            .select('username,display_name,avatar_path')
            .eq('id', row['author_user_id']).maybeSingle();
        row['profiles'] = profileRow;
      } catch (_) { row['profiles'] = null; }
      try {
        final identityId = row['identity_id']?.toString();
        row['identities'] = identityId == null ? null
            : await db.from('identities').select('display_name,identity_type')
                .eq('id', identityId).maybeSingle();
      } catch (_) { row['identities'] = null; }
      if (!mounted) return;
      setState(() { post = row; loading = false; });

      final paths = List<dynamic>.from(row['media_paths'] ?? const []);
      if (paths.isNotEmpty) {
        try {
          final signed = await db.storage.from('nexora-media')
              .createSignedUrl(paths.first.toString(), 1800);
          if (mounted) setState(() => mediaUrl = signed);
        } catch (mediaError) {
          if (mounted) setState(() => this.mediaError = mediaError.toString());
        }
      }

      try {
        final reactionRows = await db.from('post_reactions').select('id')
            .eq('post_id', widget.postId).eq('reaction', 'like');
        final own = await db.from('post_reactions').select('reaction')
            .eq('post_id', widget.postId)
            .eq('user_id', db.auth.currentUser!.id).maybeSingle();
        if (mounted) setState(() {
          likes = List<Map<String, dynamic>>.from(reactionRows).length;
          liked = own?['reaction'] == 'like';
        });
      } catch (_) {}

      try {
        final commentRows = await db.from('post_comments').select('id')
            .eq('post_id', widget.postId);
        if (mounted) setState(() => comments = List<Map<String, dynamic>>.from(commentRows).length);
      } catch (_) {}
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> _editOwnPost() async {
    final current = post;
    if (current == null || current['author_user_id'] != db.auth.currentUser?.id) return;
    final controller = TextEditingController(text: (current['body'] ?? '').toString());
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit post'),
        content: TextField(
          controller: controller, autofocus: true, minLines: 3, maxLines: 7,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (save != true) { controller.dispose(); return; }
    try {
      await db.from('posts').update({
        'body': controller.text.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', widget.postId).eq('author_user_id', db.auth.currentUser!.id);
      if (mounted) {
        setState(() => post = {...current, 'body': controller.text.trim()});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Post updated.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not edit post: $e')));
    } finally { controller.dispose(); }
  }

  Future<void> _deleteOwnPost() async {
    final current = post;
    if (current == null || current['author_user_id'] != db.auth.currentUser?.id) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this post?'),
        content: const Text('This action cannot be undone.'),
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
    if (confirm != true) return;
    try {
      final paths = List<dynamic>.from(current['media_paths'] ?? const [])
          .map((value) => value.toString()).where((value) => value.isNotEmpty).toList();
      await db.from('posts').delete()
          .eq('id', widget.postId).eq('author_user_id', db.auth.currentUser!.id);
      if (paths.isNotEmpty) {
        try { await db.storage.from('nexora-media').remove(paths); } catch (_) {}
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete post: $e')));
    }
  }

  Future<void> toggleLike() async {
    final uid = db.auth.currentUser!.id;
    final before = liked;
    setState(() { liked = !before; likes = (likes + (before ? -1 : 1)).clamp(0, 1 << 30).toInt(); });
    try {
      if (before) {
        await db.from('post_reactions').delete()
            .eq('post_id', widget.postId).eq('user_id', uid);
      } else {
        await db.from('post_reactions').upsert({
          'post_id': widget.postId, 'user_id': uid, 'reaction': 'like',
        }, onConflict: 'post_id,user_id');
      }
    } catch (e) {
      if (mounted) {
        setState(() { liked = before; likes = (likes + (before ? 1 : -1)).clamp(0, 1 << 30).toInt(); });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Like not saved: $e')));
      }
    }
  }

  Future<void> openComments() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PostCommentsScreen(postId: widget.postId),
    ));
    if (mounted) {
      try {
        final rows = await db.from('post_comments').select('id').eq('post_id', widget.postId);
        if (mounted) setState(() => comments = List<Map<String, dynamic>>.from(rows).length);
      } catch (_) {}
    }
  }

  Future<void> sharePost() async {
    final body = (post?['body'] ?? '').toString();
    await Share.share(body.isEmpty ? 'See this post on NEXORA Connect.' : '$body\n\nShared from NEXORA Connect.');
  }

  @override
  Widget build(BuildContext context) {
    final profile = post?['profiles'] as Map<String, dynamic>? ?? {};
    final identity = post?['identities'] as Map<String, dynamic>? ?? {};
    final name = (identity['display_name'] ?? profile['display_name'] ?? profile['username'] ?? 'NEXORA member').toString();
    final body = (post?['body'] ?? '').toString();
    return Scaffold(
      backgroundColor: Colors.black,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!, style: const TextStyle(color: Colors.white))))
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    if (mediaUrl != null)
                      Image.network(
                        mediaUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF171717)),
                      )
                    else
                      const ColoredBox(color: Color(0xFF111111)),
                    if (mediaError != null)
                      Positioned(
                        left: 18, right: 18, bottom: 12,
                        child: SafeArea(
                          child: Text(
                            'Image unavailable. The post is still open.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ),
                      ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x99000000), Colors.transparent, Color(0xE6000000)],
                          stops: [0, 0.38, 1],
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Stack(
                        children: [
                          Positioned(
                            top: 8, left: 12, right: 88,
                            child: Row(children: [
                              IconButton(
                                tooltip: 'Back',
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(Icons.arrow_back, color: Colors.white),
                              ),
                              CircleAvatar(
                                radius: 17,
                                backgroundColor: const Color(0xFF303030),
                                child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'N',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                              ),
                              const SizedBox(width: 9),
                              Expanded(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                                  if ((profile['username'] ?? '').toString().isNotEmpty)
                                    Text('@${profile['username']}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                ],
                              )),
                            ]),
                          ),
                          Positioned(
                            left: 18, right: 88, bottom: 24,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                                if (body.isNotEmpty) ...[
                                  const SizedBox(height: 7),
                                  Text(body, maxLines: 8, overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.35)),
                                ],
                                const SizedBox(height: 7),
                                Text(_date(post?['created_at']),
                                  style: const TextStyle(color: Colors.white70, fontSize: 11)),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 8, bottom: 28,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _action(Icons.favorite, likes.toString(), toggleLike,
                                  liked ? const Color(0xFFE56C88) : Colors.white),
                                _action(Icons.mode_comment_outlined, comments.toString(), openComments, Colors.white),
                                _action(Icons.share_outlined, 'Share', sharePost, Colors.white),
                                _action(Icons.flag_outlined, 'Report', () => reportNexoraContent(
                                  context, targetType: 'post', targetId: widget.postId,
                                ), Colors.white),
                                if (post?['author_user_id'] == db.auth.currentUser?.id)
                                  PopupMenuButton<String>(
                                    tooltip: 'More post actions',
                                    icon: const Icon(Icons.more_horiz, color: Colors.white, size: 30),
                                    onSelected: (value) {
                                      if (value == 'edit') _editOwnPost();
                                      if (value == 'delete') _deleteOwnPost();
                                      if (value == 'share') sharePost();
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(value: 'edit', child: Text('Edit post')),
                                      PopupMenuItem(value: 'delete', child: Text('Delete post')),
                                      PopupMenuItem(value: 'share', child: Text('Share post')),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback action, Color color) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: SizedBox(
          width: 68,
          child: Column(children: [
            IconButton(
              onPressed: action,
              tooltip: label,
              icon: Icon(icon, color: color, size: 28),
            ),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 11),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }
}

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key, required this.conversationId, required this.title});
  final String conversationId;
  final String title;
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final message = TextEditingController();
  final FocusNode messageFocusNode = FocusNode();
  bool sending = false;
  bool recording = false;
  bool _viewOnceAttachment = false;
  Map<String, dynamic>? _replyTo;
  String? error;
  final Set<String> _receiptedMessageIds = {};
  final List<Map<String, dynamic>> _olderMessages = [];
  bool _loadingOlderMessages = false;
  bool _hasMoreHistory = true;
  final AudioRecorder recorder = AudioRecorder();
  StreamSubscription<Uint8List>? voiceSubscription;
  Completer<void>? voiceStreamDone;
  final BytesBuilder voiceBuffer = BytesBuilder();
  late final Stream<List<Map<String, dynamic>>> _messageStream;
  Uint8List? _chatWallpaperBytes;
  String? _resolvedTitle;

  @override
  void initState() {
    super.initState();
    unawaited(_loadChatWallpaper());
    unawaited(_loadConversationTitle());
    _messageStream = db.from('messages').stream(primaryKey: ['id'])
      .eq('conversation_id', widget.conversationId)
      .order('created_at', ascending: false)
      .limit(100);
  }


  String get _wallpaperKey => 'nexora_chat_wallpaper_${db.auth.currentUser?.id}_${widget.conversationId}';
  String get _allChatsWallpaperKey => 'nexora_chat_wallpaper_all_${db.auth.currentUser?.id}';

  Future<void> _loadChatWallpaper() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = prefs.getString(_wallpaperKey) ?? prefs.getString(_allChatsWallpaperKey);
      if (encoded == null || encoded.isEmpty) return;
      final bytes = base64Decode(encoded);
      if (mounted) setState(() => _chatWallpaperBytes = bytes);
    } catch (_) {}
  }

  Future<void> _chooseChatWallpaper({required bool allChats}) async {
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty || bytes.length > 3 * 1024 * 1024) {
        throw Exception('Choose a chat wallpaper smaller than 3 MB.');
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(allChats ? _allChatsWallpaperKey : _wallpaperKey, base64Encode(bytes));
      if (mounted) setState(() => _chatWallpaperBytes = bytes);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to set chat wallpaper: $e')));
    }
  }

  Future<void> _clearChatWallpaper({required bool allChats}) async {
    final prefs = await SharedPreferences.getInstance();
    if (allChats) {
      final prefix = 'nexora_chat_wallpaper_${db.auth.currentUser?.id}_';
      for (final key in prefs.getKeys().where((key) => key.startsWith(prefix)).toList()) {
        await prefs.remove(key);
      }
    } else {
      await prefs.remove(_wallpaperKey);
    }
    if (mounted) {
      final fallback = allChats ? null : prefs.getString(_allChatsWallpaperKey);
      setState(() => _chatWallpaperBytes = fallback == null ? null : base64Decode(fallback));
    }
  }

  Future<void> _loadConversationTitle() async {
    try {
      final me = db.auth.currentUser?.id;
      if (me == null) return;
      final conversation = await db.from('conversations').select('conversation_type')
        .eq('id', widget.conversationId).maybeSingle();
      if (conversation?['conversation_type'] != 'direct') return;
      final members = await db.from('conversation_members').select('user_id')
        .eq('conversation_id', widget.conversationId);
      final others = List<Map<String, dynamic>>.from(members)
        .map((row) => row['user_id'].toString()).where((id) => id != me).toList();
      if (others.isEmpty) return;
      final profile = await db.from('profiles').select('display_name')
        .eq('id', others.first).maybeSingle();
      final name = profile?['display_name']?.toString().trim();
      if (mounted) setState(() => _resolvedTitle = name != null && name.isNotEmpty ? name : 'NEXORA member');
    } catch (_) {}
  }

  @override
  void dispose() {
    message.dispose();
    messageFocusNode.dispose();
    unawaited(voiceSubscription?.cancel());
    unawaited(recorder.dispose());
    super.dispose();
  }

  Future<void> showMembers() async {
    try {
      final members = await db.from('conversation_members')
        .select('user_id,member_role,joined_at')
        .eq('conversation_id', widget.conversationId)
        .order('joined_at');
      final rows = List<Map<String, dynamic>>.from(members);
      final ids = rows.map((row) => row['user_id'].toString()).toList();
      final profiles = ids.isEmpty
        ? <Map<String, dynamic>>[]
        : List<Map<String, dynamic>>.from(await db.from('profiles')
            .select('id,username,display_name').inFilter('id', ids));
      final byId = {for (final profile in profiles) profile['id'].toString(): profile};
      final ownMembershipRows = rows.where((row) =>
        row['user_id'].toString() == db.auth.currentUser!.id).toList();
      final ownMembership = ownMembershipRows.isEmpty ? null : ownMembershipRows.first;
      final conversation = await db.from('conversations').select('conversation_type')
        .eq('id', widget.conversationId).maybeSingle();
      final canAddMembers = conversation?['conversation_type'] == 'group'
        && ownMembership?['member_role'] == 'owner';
      final canLeaveGroup = conversation?['conversation_type'] == 'group'
        && ownMembership != null && ownMembership['member_role'] != 'owner';
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              const Text('Conversation members', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (canAddMembers)
                ListTile(
                  leading: const Icon(Icons.person_add_alt_1),
                  title: const Text('Add people'),
                  onTap: () {
                    Navigator.pop(ctx);
                    unawaited(addMembers());
                  },
                ),
              if (canLeaveGroup)
                ListTile(
                  leading: const Icon(Icons.exit_to_app_outlined),
                  title: const Text('Leave group'),
                  onTap: () {
                    Navigator.pop(ctx);
                    unawaited(leaveGroup());
                  },
                ),
              ...rows.map((row) {
                final profile = byId[row['user_id'].toString()] ?? {};
                final username = profile['username']?.toString();
                final display = profile['display_name']?.toString();
                final memberId = row['user_id'].toString();
                final isOwner = row['member_role'] == 'owner';
                final canRemove = canAddMembers && !isOwner && memberId != db.auth.currentUser!.id;
                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                  title: Text((display?.isNotEmpty == true ? display : username) ?? 'NEXORA member'),
                  subtitle: Text(username == null ? row['member_role'].toString() : '@$username · ${row['member_role']}'),
                  trailing: isOwner
                    ? const Icon(Icons.shield_outlined)
                    : canRemove
                      ? IconButton(
                          tooltip: 'Remove from group',
                          onPressed: () {
                            Navigator.pop(ctx);
                            unawaited(removeGroupMember(memberId, username ?? 'this member'));
                          },
                          icon: const Icon(Icons.person_remove_outlined),
                        )
                      : null,
                );
              }),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> removeGroupMember(String userId, String label) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove group member?'),
        content: Text('Remove $label from this group? They will lose access to its messages and shared media.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await db.from('conversation_members').delete()
        .eq('conversation_id', widget.conversationId).eq('user_id', userId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label was removed from the group.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> leaveGroup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave group?'),
        content: const Text('You will lose access to this group and its shared messages.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Leave')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await db.from('conversation_members').delete()
        .eq('conversation_id', widget.conversationId)
        .eq('user_id', db.auth.currentUser!.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> addMembers() async {
    final controller = TextEditingController();
    final input = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add people to group'),
        content: NexoraInputField(
          controller: controller,
          minLines: 1,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: '@alex, @sam',
            helperText: 'Separate usernames with commas',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Add')),
        ],
      ),
    );
    controller.dispose();
    if (input == null || input.trim().isEmpty) return;
    try {
      final handles = input.split(',')
        .map((value) => value.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase())
        .where((value) => value.isNotEmpty).toSet();
      final existing = await db.from('conversation_members').select('user_id')
        .eq('conversation_id', widget.conversationId);
      final existingIds = List<Map<String, dynamic>>.from(existing)
        .map((row) => row['user_id'].toString()).toSet();
      final additions = <Map<String, dynamic>>[];
      for (final handle in handles) {
        final profile = await db.from('profiles').select('id')
          .eq('username', handle).maybeSingle();
        if (profile == null) throw Exception('No NEXORA account found for @$handle.');
        final userId = profile['id'].toString();
        if (existingIds.contains(userId)) continue;
        additions.add({
          'conversation_id': widget.conversationId,
          'user_id': userId,
          'member_role': 'member',
        });
      }
      if (additions.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Everyone entered is already in this group.')),
          );
        }
        return;
      }
      await db.from('conversation_members').insert(additions);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${additions.length} member(s) added.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> loadOlderMessages(List<Map<String, dynamic>> items) async {
    if (_loadingOlderMessages || !_hasMoreHistory || items.isEmpty) return;
    setState(() => _loadingOlderMessages = true);
    try {
      final oldest = items.last['created_at'].toString();
      final result = await db.from('messages').select()
        .eq('conversation_id', widget.conversationId)
        .lt('created_at', oldest)
        .order('created_at', ascending: false)
        .limit(100);
      final page = List<Map<String, dynamic>>.from(result);
      if (mounted) setState(() {
        final existing = _olderMessages.map((row) => row['id'].toString()).toSet();
        _olderMessages.addAll(page.where((row) => !existing.contains(row['id'].toString())));
        _olderMessages.sort((a, b) => DateTime.parse(b['created_at'].toString())
            .compareTo(DateTime.parse(a['created_at'].toString())));
        _hasMoreHistory = page.length == 100;
        _loadingOlderMessages = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loadingOlderMessages = false; error = 'Unable to load older messages: $e'; });
    }
  }

  Future<void> markMessagesRead(List<Map<String, dynamic>> items) async {
    final me = db.auth.currentUser?.id;
    if (me == null) return;
    try {
      final preferences = await db.from('user_preferences').select('read_receipts_enabled')
        .eq('user_id', me).maybeSingle();
      if (preferences?['read_receipts_enabled'] == false) return;
      final pending = items.where((item) => item['sender_user_id'] != me &&
        !_receiptedMessageIds.contains(item['id'].toString())).toList();
      if (pending.isEmpty) return;
      final now = DateTime.now().toUtc().toIso8601String();
      final rows = pending.map((item) => {
        'message_id': item['id'], 'user_id': me, 'delivered_at': now, 'read_at': now,
      }).toList();
      _receiptedMessageIds.addAll(pending.map((item) => item['id'].toString()));
      try {
        await db.from('message_receipts').upsert(rows, onConflict: 'message_id,user_id');
      } catch (_) {
        _receiptedMessageIds.removeAll(pending.map((item) => item['id'].toString()));
      }
    } catch (_) {
      // Read receipts are best-effort; never let them interrupt message rendering.
    }
  }

  Future<void> reactToMessage(Map<String, dynamic> item, String reaction) async {
    final me = db.auth.currentUser?.id;
    if (me == null) return;
    try {
      final existing = await db.from('message_reactions').select('reaction')
        .eq('message_id', item['id'].toString()).eq('user_id', me)
        .eq('reaction', reaction).maybeSingle();
      if (existing == null) {
        await db.from('message_reactions').insert({
          'message_id': item['id'], 'user_id': me, 'reaction': reaction,
        });
      } else {
        await db.from('message_reactions').delete()
          .eq('message_id', item['id'].toString()).eq('user_id', me)
          .eq('reaction', reaction);
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reaction could not be saved: $e')));
    }
  }

  Future<void> editMessage(Map<String, dynamic> item) async {
    final controller = TextEditingController(text: item['body'].toString());
    final edited = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Edit message'),
      content: NexoraInputField(controller: controller, autofocus: true, minLines: 1, maxLines: 5),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
      ],
    ));
    controller.dispose();
    if (edited == null || edited.isEmpty) return;
    try {
      await db.from('messages').update({'body': edited, 'edited_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', item['id']).eq('sender_user_id', db.auth.currentUser!.id);
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> deleteMessage(Map<String, dynamic> item) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Delete message?'),
      content: const Text('This removes the message from this conversation.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
      ],
    ));
    if (confirm != true) return;
    try {
      final mediaPath = item['media_path']?.toString();
      await db.from('messages').delete()
        .eq('id', item['id']).eq('sender_user_id', db.auth.currentUser!.id);
      // Remove the media only after the message row is deleted successfully.
      // A cleanup failure may leave an inaccessible orphan, but never a live
      // message whose attachment has already disappeared.
      if (mediaPath != null && mediaPath.isNotEmpty) {
        try { await db.storage.from('nexora-media').remove([mediaPath]); } catch (_) {}
      }
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> startVoiceNote() async {
    if (sending || recording) return;
    try {
      final allowed = await recorder.hasPermission();
      if (!allowed) throw Exception('Microphone permission is required to record a voice note.');
      voiceBuffer.clear();
      final stream = await recorder.startStream(const RecordConfig(
        // PCM streaming is supported on iOS, Android and browsers. Wrapping
        // it as WAV gives every client one reliable playback format.
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 24000,
        numChannels: 1,
      ));
      final streamDone = Completer<void>();
      voiceStreamDone = streamDone;
      voiceSubscription = stream.listen(
        voiceBuffer.add,
        onError: (Object error) {
          if (!streamDone.isCompleted) streamDone.complete();
          if (mounted) setState(() => this.error = error.toString());
        },
        onDone: () {
          if (!streamDone.isCompleted) streamDone.complete();
        },
      );
      if (mounted) setState(() { recording = true; error = null; });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Uint8List _wrapPcmAsWav(
    Uint8List pcm, {
    required int sampleRate,
    required int channels,
  }) {
    final header = Uint8List(44);
    final data = ByteData.view(header.buffer);
    header.setRange(0, 4, const [82, 73, 70, 70]); // RIFF
    data.setUint32(4, 36 + pcm.length, Endian.little);
    header.setRange(8, 12, const [87, 65, 86, 69]); // WAVE
    header.setRange(12, 16, const [102, 109, 116, 32]); // fmt
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, channels, Endian.little);
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * channels * 2, Endian.little);
    data.setUint16(32, channels * 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    header.setRange(36, 40, const [100, 97, 116, 97]); // data
    data.setUint32(40, pcm.length, Endian.little);
    return Uint8List.fromList([...header, ...pcm]);
  }

  Future<void> stopVoiceNote() async {
    if (!recording || sending) return;
    String? uploadedPath;
    try {
      final streamDone = voiceStreamDone;
      await recorder.stop();
      if (streamDone != null) {
        try {
          await streamDone.future.timeout(const Duration(seconds: 3));
        } on TimeoutException {
          // The recorder has stopped; use the bytes already delivered.
        }
      }
      await voiceSubscription?.cancel();
      voiceSubscription = null;
      voiceStreamDone = null;
      var bytes = voiceBuffer.takeBytes();
      if (mounted) setState(() { recording = false; sending = true; error = null; });
      if (bytes.isEmpty) {
        throw Exception('No voice audio was captured. Check microphone access and try again.');
      }
      bytes = _wrapPcmAsWav(bytes, sampleRate: 24000, channels: 1);
      if (bytes.length > 50 * 1024 * 1024) {
        throw Exception('Voice notes must be smaller than 50 MB.');
      }
      final userId = db.auth.currentUser!.id;
      const extension = 'wav';
      final storagePath = '$userId/chat/${widget.conversationId}/${DateTime.now().microsecondsSinceEpoch}.$extension';
      uploadedPath = storagePath;
      await db.storage.from('nexora-media').uploadBinary(
        storagePath,
        bytes,
        fileOptions: FileOptions(
          contentType: 'audio/wav',
          upsert: false,
        ),
      );
      await db.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_user_id': userId,
        'message_type': 'audio',
        'body': 'Voice note',
        'media_path': storagePath,
        'view_once': _viewOnceAttachment,
      });
      if (mounted) setState(() => _viewOnceAttachment = false);
    } catch (e) {
      if (uploadedPath != null) {
        try { await db.storage.from('nexora-media').remove([uploadedPath]); } catch (_) {}
      }
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() { sending = false; recording = false; });
    }
  }

  Future<void> send() async {
    final body = message.text.trim();
    if (body.isEmpty || sending) return;
    final userId = db.auth.currentUser?.id;
    if (userId == null) {
      setState(() => error = 'Sign in again before sending a message.');
      return;
    }
    setState(() { sending = true; error = null; });
    try {
      await db.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_user_id': userId,
        'message_type': 'text',
        'body': body,
        'reply_to_message_id': _replyTo?['id'],
      });
      message.clear();
      if (mounted) setState(() => _replyTo = null);
      NexoraKeyboardManager.hide();
    } catch (e) {
      if (mounted) setState(() => error = 'Message was not sent: $e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _showAttachmentMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CheckboxListTile(
              value: _viewOnceAttachment,
              title: const Text('View once'),
              subtitle: const Text('The recipient can open this media once.'),
              onChanged: (value) {
                setState(() => _viewOnceAttachment = value ?? false);
                updateSheet(() {});
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Choose photo'),
              onTap: () => Navigator.pop(sheetContext, 'photo_gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Choose video'),
              onTap: () => Navigator.pop(sheetContext, 'video_gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(sheetContext, 'photo_camera'),
            ),
            ListTile(
              leading: const Icon(Icons.video_camera_back_outlined),
              title: const Text('Record video'),
              onTap: () => Navigator.pop(sheetContext, 'video_camera'),
            ),
          ]),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final video = choice.startsWith('video');
    final source = choice.endsWith('camera') ? ImageSource.camera : ImageSource.gallery;
    await _pickAndSendMedia(video: video, source: source);
  }

  Future<void> _pickAndSendMedia({
    required bool video,
    required ImageSource source,
  }) async {
    if (sending) return;
    String? uploadedPath;
    try {
      final picker = ImagePicker();
      final file = video
          ? await picker.pickVideo(source: source, maxDuration: const Duration(minutes: 5))
          : await picker.pickImage(source: source, imageQuality: 88, maxWidth: 1800);
      if (file == null || !mounted) return;
      setState(() { sending = true; error = null; });
      final userId = db.auth.currentUser?.id;
      if (userId == null) throw Exception('Sign in again before sharing media.');
      final fileSize = await file.length();
      if (fileSize <= 0 || fileSize > 50 * 1024 * 1024) {
        throw Exception('Chat media must be smaller than 50 MB.');
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length != fileSize) {
        throw Exception('The selected media could not be read completely. Choose it again and retry.');
      }
      final extension = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : (video ? 'mp4' : 'jpg');
      final contentType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        'heic' => 'image/heic',
        'heif' => 'image/heif',
        'mov' => 'video/quicktime',
        'webm' => video ? 'video/webm' : 'image/webp',
        '3gp' => 'video/3gpp',
        _ => video ? 'video/mp4' : 'image/jpeg',
      };
      final cleanedExtension = extension.replaceAll(RegExp(r'[^a-z0-9]'), '');
      final safeExtension = cleanedExtension.isEmpty ? (video ? 'mp4' : 'jpg') : cleanedExtension;
      uploadedPath = '$userId/chat/${widget.conversationId}/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
      await db.storage.from('nexora-media').uploadBinary(
        uploadedPath,
        bytes,
        fileOptions: FileOptions(contentType: contentType, upsert: false),
      );
      await db.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_user_id': userId,
        'message_type': video ? 'video' : 'image',
        'body': video ? 'Video' : 'Photo',
        'media_path': uploadedPath,
        'view_once': _viewOnceAttachment,
        'reply_to_message_id': _replyTo?['id'],
      });
      if (mounted) setState(() {
        _viewOnceAttachment = false;
        _replyTo = null;
      });
    } catch (e) {
      if (uploadedPath != null) {
        try { await db.storage.from('nexora-media').remove([uploadedPath]); } catch (_) {}
      }
      if (mounted) setState(() => error = 'Media was not sent: $e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _openViewOnce(Map<String, dynamic> item) async {
    final messageId = item['id'].toString();
    final me = db.auth.currentUser!.id;
    try {
      final prior = await db.from('message_media_views')
        .select('id').eq('message_id', messageId).eq('viewer_user_id', me).maybeSingle();
      if (prior != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This view-once item has already been opened.')),
          );
        }
        return;
      }
      final path = item['media_path']?.toString();
      if (path == null || path.isEmpty) return;
      final url = await db.storage.from('nexora-media').createSignedUrl(path, 60);
      await db.from('message_media_views').insert({
        'message_id': messageId, 'viewer_user_id': me,
      });
      if (!mounted) return;
      final type = item['message_type']?.toString();
      if (type == 'audio') {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Voice note · View once'),
            content: VoiceNotePlayer(url: url),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          ),
        );
        return;
      }
      if (type == 'video') {
        await showDialog<void>(
          context: context,
          builder: (ctx) => Dialog.fullscreen(
            backgroundColor: Colors.black,
            child: Stack(children: [
              Center(child: ChatVideoPlayer(url: url)),
              Positioned(
                top: 24,
                right: 12,
                child: IconButton(
                  tooltip: 'Close video',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ]),
          ),
        );
        return;
      }
      await showDialog<void>(context: context, builder: (ctx) => Dialog.fullscreen(
        child: Stack(fit: StackFit.expand, children: [
          Container(color: Colors.black, alignment: Alignment.center,
            child: Image.network(url, fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Center(
                child: Text('Media unavailable', style: TextStyle(color: Colors.white)),
              ),
            ),
          ),
          Positioned(top: 24, right: 12, child: IconButton(
            onPressed: () => Navigator.pop(ctx),
            icon: const Icon(Icons.close, color: Colors.white),
          )),
          const Positioned(left: 16, bottom: 24, right: 16,
            child: Text('View once · This media will not be available again in NEXORA',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white))),
        ]),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to open view-once media: $e')),
        );
      }
    }
  }

  void _setReply(Map<String, dynamic> item) {
    setState(() => _replyTo = item);
    message.selection = TextSelection.collapsed(offset: message.text.length);
    messageFocusNode.requestFocus();
    NexoraKeyboardManager.show(NexoraKeyboardTarget(controller: message));
  }

  Future<void> _startChatGameChallenge() async {
    final me = db.auth.currentUser!.id;
    try {
      final members = await db.from('conversation_members').select('user_id')
          .eq('conversation_id', widget.conversationId);
      final memberIds = List<Map<String, dynamic>>.from(members)
          .map((r) => r['user_id'].toString()).where((id) => id != me).toSet().toList();
      if (memberIds.isEmpty) throw Exception('There are no other people in this chat.');
      final profiles = List<Map<String, dynamic>>.from(await db.from('profiles')
          .select('id,username,display_name').inFilter('id', memberIds));
      if (profiles.isEmpty) throw Exception('Friend profiles are not available right now.');
      if (!mounted) return;
      String friendId = memberIds.first;
      String gameKey = 'nexora_match';
      final send = await showDialog<bool>(context: context, builder: (ctx) =>
        StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
          title: const Text('Challenge a friend'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: friendId,
              decoration: const InputDecoration(labelText: 'Friend'),
              items: profiles.map((p) => DropdownMenuItem<String>(
                value: p['id'].toString(),
                child: Text((p['display_name']?.toString().trim().isNotEmpty == true)
                  ? p['display_name'].toString() : '@${p['username']}'),
              )).toList(),
              onChanged: (v) => refresh(() => friendId = v ?? friendId),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: gameKey,
              decoration: const InputDecoration(labelText: 'Game'),
              items: const [
                DropdownMenuItem(value: 'duel', child: Text('DUEL')),
                DropdownMenuItem(value: 'nexora_match', child: Text('NEXORA MATCH')),
                DropdownMenuItem(value: 'blast', child: Text('BLAST')),
                DropdownMenuItem(value: 'words', child: Text('WORDS')),
              ],
              onChanged: (v) => refresh(() => gameKey = v ?? gameKey),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send challenge')),
          ],
        )));
      if (send != true) return;
      await db.rpc('create_game_challenge', params: {
        'p_opponent_user_id': friendId,
        'p_game_key': gameKey,
        'p_conversation_id': widget.conversationId,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Game challenge sent in this chat.')));
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> _respondToChatChallenge(String id, bool accept, String gameKey) async {
    try {
      await db.rpc('respond_game_challenge', params: {
        'p_challenge_id': id, 'p_accept': accept,
      });
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(accept
          ? (gameKey == 'duel' ? 'Challenge accepted. Play DUEL here in the chat.' : 'Challenge accepted. Open Arcade from this chat to play.')
          : 'Challenge declined.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to respond: $e')));
    }
  }

  Future<void> _checkAndOpenChallenge(String id, String gameKey) async {
    try {
      final row = await db.from('game_challenges').select('status')
          .eq('id', id).maybeSingle();
      if (row?['status'] != 'accepted') {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Challenge status: ${row?['status'] ?? 'unavailable'}')));
        return;
      }
      if (!mounted) return;
      if (gameKey == 'duel') {
        setState(() {});
        return;
      }
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ArcadeScreen(initialGame: gameKey, challengeId: id)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to check challenge: $e')));
    }
  }

  Widget _gameInviteMessage(Map<String, dynamic> item, bool mine) {
    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(item['body'].toString());
      if (decoded is Map) data = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    final id = data['challenge_id']?.toString();
    final isTarget = data['challenged_user_id']?.toString() == db.auth.currentUser?.id;
    final gameKey = data['game_key']?.toString() ?? 'nexora_match';
    final game = switch (gameKey) {
      'duel' => 'DUEL',
      'nexora_match' => 'NEXORA MATCH',
      'blast' => 'BLAST',
      'words' => 'WORDS',
      _ => 'NEXORA game',
    };
    if (id == null) {
      return const Card(child: Padding(
        padding: EdgeInsets.all(12),
        child: Text('This game invitation is incomplete.'),
      ));
    }
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: db.from('game_challenges').stream(primaryKey: ['id']).eq('id', id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(child: Padding(padding: const EdgeInsets.all(12),
            child: Text('Challenge status unavailable: ${snapshot.error}')));
        }
        if (!snapshot.hasData) {
          return const Card(child: Padding(padding: EdgeInsets.all(12),
            child: Row(children: [SizedBox(width: 16,height: 16,child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 10), Text('Loading game challenge...')])));
        }
        if (snapshot.data!.isEmpty) {
          return const Card(child: Padding(padding: EdgeInsets.all(12),
            child: Text('This challenge is no longer available.')));
        }
        final challenge = snapshot.data!.first;
        final status = challenge['status'].toString();
        final expiresAt = DateTime.tryParse(challenge['expires_at']?.toString() ?? '');
        final expired = status == 'pending' && expiresAt != null &&
            DateTime.now().toUtc().isAfter(expiresAt.toUtc());
        final resolvedGame = challenge['game_key']?.toString() ?? gameKey;
        return Card(margin: EdgeInsets.zero, child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.sports_esports_outlined), SizedBox(width: 8),
              Text('GAME CHALLENGE', style: TextStyle(fontWeight: FontWeight.w800))]),
            const SizedBox(height: 6),
            Text('$game · ${mine ? 'You sent a challenge' : 'You have been challenged'}'),
            if (status == 'pending' && expired)
              const Text('This challenge has expired.')
            else if (status == 'pending' && !mine && isTarget) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                OutlinedButton(onPressed: () => _respondToChatChallenge(id, false, resolvedGame),
                  child: const Text('Decline')),
                FilledButton(onPressed: () => _respondToChatChallenge(id, true, resolvedGame),
                  child: const Text('Accept')),
              ]),
            ] else if (status == 'pending') ...[
              const Text('Waiting for your friend to respond.'),
            ] else if (status == 'accepted') ...[
              const Text('Your challenge is accepted. Continue in Arcade.'),
              TextButton.icon(
                onPressed: () => _checkAndOpenChallenge(id, resolvedGame),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Open game'),
              ),
            ] else
              Text('Challenge $status.'),
          ]),
        ));
      },
    );
  }


  String _messageTime(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final hour = (local.hour % 12 == 0 ? 12 : local.hour % 12).toString();
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Widget _messageBubble(Map<String, dynamic> item) {
    final mine = item['sender_user_id']?.toString() == db.auth.currentUser?.id;
    final type = item['message_type']?.toString() ?? 'text';
    final viewOnce = item['view_once'] == true;
    final mediaPath = item['media_path']?.toString();
    final body = (item['body'] ?? '').toString();
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _setReply(item),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: mine ? Theme.of(context).colorScheme.primaryContainer
                : Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (item['reply_to_message_id'] != null)
              const Text('Replying to a message', style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
            if (type == 'game_invite')
              _gameInviteMessage(item, mine)
            else if (viewOnce)
              TextButton.icon(
                onPressed: () => _openViewOnce(item),
                icon: const Icon(Icons.visibility_outlined),
                label: Text(type == 'video' ? 'View video once' : 'View photo once'),
              )
            else if ((type == 'image' || type == 'video' || type == 'audio') &&
                mediaPath != null && mediaPath.isNotEmpty)
              FutureBuilder<String>(
                future: db.storage.from('nexora-media').createSignedUrl(mediaPath, 900),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return TextButton.icon(
                      onPressed: () => setState(() {}),
                      icon: const Icon(Icons.refresh, size: 17),
                      label: const Text('Retry loading media'),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const SizedBox(width: 210, height: 110,
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                  }
                  if (type == 'audio') return VoiceNotePlayer(url: snapshot.data!);
                  if (type == 'video') return ChatVideoPlayer(url: snapshot.data!);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(snapshot.data!, width: 220, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Text('Photo unavailable')),
                  );
                },
              )
            else
              Text(body, style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 3),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(_messageTime(item['created_at']), style: Theme.of(context).textTheme.labelSmall),
              PopupMenuButton<String>(
                tooltip: 'Message actions',
                padding: EdgeInsets.zero,
                onSelected: (value) {
                  if (value == 'reply') _setReply(item);
                  if (value == 'love') reactToMessage(item, 'love');
                  if (value == 'like') reactToMessage(item, 'like');
                  if (value == 'edit') editMessage(item);
                  if (value == 'delete') deleteMessage(item);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'reply', child: Text('Reply')),
                  const PopupMenuItem(value: 'like', child: Text('Like')),
                  const PopupMenuItem(value: 'love', child: Text('Love')),
                  if (mine && type == 'text') const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  if (mine) const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
                child: const Padding(padding: EdgeInsets.only(left: 8),
                  child: Icon(Icons.more_horiz, size: 16)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_resolvedTitle ?? widget.title),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Chat appearance',
            icon: const Icon(Icons.wallpaper_outlined),
            onSelected: (value) {
              if (value == 'this') unawaited(_chooseChatWallpaper(allChats: false));
              if (value == 'all') unawaited(_chooseChatWallpaper(allChats: true));
              if (value == 'clear_this') unawaited(_clearChatWallpaper(allChats: false));
              if (value == 'clear_all') unawaited(_clearChatWallpaper(allChats: true));
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'this', child: Text('Set wallpaper for this chat')),
              const PopupMenuItem(value: 'all', child: Text('Set wallpaper for all chats')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'clear_this', child: Text('Reset this chat')),
              const PopupMenuItem(value: 'clear_all', child: Text('Reset all chats')),
            ],
          ),
          IconButton(tooltip: 'Challenge a friend', onPressed: _startChatGameChallenge,
            icon: const Icon(Icons.sports_esports_outlined)),
          IconButton(tooltip: 'Conversation members', onPressed: showMembers,
            icon: const Icon(Icons.group_outlined)),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          image: _chatWallpaperBytes == null ? null : DecorationImage(
            image: MemoryImage(_chatWallpaperBytes!),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.42), BlendMode.darken),
          ),
        ),
        child: Column(children: [
        if (error != null)
          MaterialBanner(
            content: Text(error!),
            actions: [TextButton(onPressed: () => setState(() => error = null), child: const Text('Dismiss'))],
          ),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _messageStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) return Center(child: Text('Unable to load messages: ${snapshot.error}'));
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final latest = List<Map<String, dynamic>>.from(snapshot.data!);
              final ids = latest.map((row) => row['id'].toString()).toSet();
              final items = <Map<String, dynamic>>[
                ...latest,
                ..._olderMessages.where((row) => !ids.contains(row['id'].toString())),
              ]..sort((a, b) => DateTime.parse(b['created_at'].toString())
                  .compareTo(DateTime.parse(a['created_at'].toString())));
              if (latest.isNotEmpty) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) unawaited(markMessagesRead(latest));
                });
              }
              if (items.isEmpty) return const Center(child: Text('No messages yet. Start the conversation.'));
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.symmetric(vertical: 10),
                itemCount: items.length + (_hasMoreHistory ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_hasMoreHistory && index == items.length) {
                    return Center(child: TextButton(
                      onPressed: _loadingOlderMessages ? null : () => loadOlderMessages(latest),
                      child: Text(_loadingOlderMessages ? 'Loading older messages…' : 'Load older messages'),
                    ));
                  }
                  return _messageBubble(items[index]);
                },
              );
            },
          ),
        ),
        if (_replyTo != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Row(children: [
              const Icon(Icons.reply, size: 18),
              const SizedBox(width: 8),
              const Expanded(child: Text('Replying to selected message')),
              IconButton(onPressed: () => setState(() => _replyTo = null),
                icon: const Icon(Icons.close, size: 18)),
            ]),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              IconButton(tooltip: 'Attachments', onPressed: sending ? null : _showAttachmentMenu,
                icon: const Icon(Icons.add_circle_outline)),
              Expanded(child: NexoraInputField(
                controller: message,
                focusNode: messageFocusNode,
                minLines: 1,
                maxLines: 5,
                enableNexoraKeyboard: true,
                onSubmitted: (_) => send(),
                decoration: const InputDecoration(
                  hintText: 'Message…',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                ),
              )),
              const SizedBox(width: 4),
              IconButton(
                tooltip: recording ? 'Stop and send voice note' : 'Record voice note',
                onPressed: sending ? null : (recording ? stopVoiceNote : startVoiceNote),
                icon: Icon(recording ? Icons.stop_circle_outlined : Icons.mic_none,
                  color: recording ? Colors.redAccent : null),
              ),
              IconButton.filled(
                tooltip: 'Send message',
                onPressed: sending ? null : send,
                icon: sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send),
              ),
            ]),
          ),
        ),
        ]),
      ),
    );
  }
}

class ChatVideoPlayer extends StatefulWidget {
  const ChatVideoPlayer({super.key, required this.url});
  final String url;

  @override
  State<ChatVideoPlayer> createState() => _ChatVideoPlayerState();
}

class _ChatVideoPlayerState extends State<ChatVideoPlayer> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ChatVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _load();
  }

  Future<void> _load() async {
    final previous = _controller;
    _controller = null;
    previous?.removeListener(_syncPlaybackState);
    await previous?.dispose();
    try {
      final next = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      await next.initialize();
      if (!mounted) {
        await next.dispose();
        return;
      }
      next.addListener(_syncPlaybackState);
      setState(() {
        _controller = next;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Video preview unavailable');
    }
  }

  void _syncPlaybackState() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.removeListener(_syncPlaybackState);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: Colors.white)));
    }
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    final ratio = controller.value.aspectRatio > 0 ? controller.value.aspectRatio : 16 / 9;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 900),
        child: AspectRatio(
          aspectRatio: ratio,
          child: Stack(fit: StackFit.expand, children: [
            VideoPlayer(controller),
            Center(
              child: IconButton.filled(
                tooltip: controller.value.isPlaying ? 'Pause video' : 'Play video',
                onPressed: () => controller.value.isPlaying ? controller.pause() : controller.play(),
                icon: Icon(controller.value.isPlaying ? Icons.pause : Icons.play_arrow, size: 36),
              ),
            ),
            Positioned(
              left: 12, right: 12, bottom: 8,
              child: VideoProgressIndicator(
                controller, allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: Colors.white,
                  bufferedColor: Colors.white38,
                  backgroundColor: Colors.white24,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}


class VoiceNotePlayer extends StatefulWidget {
  const VoiceNotePlayer({super.key, required this.url});
  final String url;

  @override
  State<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> {
  late final AudioPlayer _player;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _prepare();
  }

  @override
  void didUpdateWidget(covariant VoiceNotePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _loading = true;
      _error = null;
      _prepare();
    }
  }

  Future<void> _prepare() async {
    try {
      await _player.setUrl(widget.url);
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Voice note unavailable';
        });
      }
    }
  }

  Future<void> _togglePlayback() async {
    try {
      if (_player.playing) {
        await _player.pause();
      } else {
        if (_player.processingState == ProcessingState.completed) {
          await _player.seek(Duration.zero);
        }
        unawaited(_player.play());
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to play this voice note');
    }
  }

  String _time(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, size: 18),
        const SizedBox(width: 8),
        Text(_error!, style: Theme.of(context).textTheme.bodySmall),
      ]);
    }
    if (_loading) {
      return const SizedBox(width: 190, child: LinearProgressIndicator(minHeight: 3));
    }
    return SizedBox(
      width: 230,
      child: Row(children: [
        IconButton(
          tooltip: 'Play or pause voice note',
          onPressed: _togglePlayback,
          icon: StreamBuilder<PlayerState>(
            stream: _player.playerStateStream,
            builder: (context, snapshot) => Icon(
              snapshot.data?.playing == true ? Icons.pause_circle_filled : Icons.play_circle_fill,
              size: 34,
            ),
          ),
        ),
        Expanded(child: StreamBuilder<Duration?>(
          stream: _player.durationStream,
          builder: (context, durationSnapshot) {
            final duration = durationSnapshot.data ?? Duration.zero;
            return StreamBuilder<Duration>(
              stream: _player.positionStream,
              builder: (context, positionSnapshot) {
                final position = positionSnapshot.data ?? Duration.zero;
                final maxMs = duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0;
                final value = position.inMilliseconds.toDouble().clamp(0.0, maxMs).toDouble();
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  Slider(
                    min: 0,
                    max: maxMs,
                    value: value,
                    onChanged: duration == Duration.zero
                      ? null
                      : (next) => _player.seek(Duration(milliseconds: next.round())),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${_time(position)} / ${_time(duration)}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ]);
              },
            );
          },
        )),
      ]),
    );
  }
}


class PostCommentsScreen extends StatefulWidget {
  const PostCommentsScreen({super.key, required this.postId});
  final String postId;
  @override
  State<PostCommentsScreen> createState() => _PostCommentsScreenState();
}

class _PostCommentsScreenState extends State<PostCommentsScreen> {
  final input = TextEditingController();
  bool sending = false;
  String? error;
  @override
  void dispose() { input.dispose(); super.dispose(); }

  Future<void> send() async {
    final body = input.text.trim();
    if (body.isEmpty || sending) return;
    setState(() { sending = true; error = null; });
    try {
      await db.from('post_comments').insert({
        'post_id': widget.postId, 'author_user_id': db.auth.currentUser!.id, 'body': body,
      });
      input.clear();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Comments')),
    body: Column(children: [
      Expanded(child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: db.from('post_comments').stream(primaryKey: ['id'])
          .eq('post_id', widget.postId).order('created_at'),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('Unable to load comments: ${snapshot.error}'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final items = snapshot.data!;
          if (items.isEmpty) return const Center(child: Text('No comments yet.'));
          return ListView.builder(padding: const EdgeInsets.all(16), itemCount: items.length,
            itemBuilder: (context, index) => ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(items[index]['body'].toString()),
              subtitle: Text(items[index]['created_at'].toString()),
              trailing: PopupMenuButton<String>(
                tooltip: 'Comment actions',
                onSelected: (value) {
                  if (value == 'report') {
                    reportNexoraContent(
                      context,
                      targetType: 'comment',
                      targetId: items[index]['id'].toString(),
                    );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'report', child: Text('Report comment')),
                ],
              ),
            ));
        })),
      if (error != null) Padding(padding: const EdgeInsets.all(8), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
      SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
        Expanded(child: NexoraInputField(controller: input, decoration: const InputDecoration(hintText: 'Write a comment', border: OutlineInputBorder()))),
        const SizedBox(width: 8),
        IconButton.filled(onPressed: sending ? null : send, icon: const Icon(Icons.send)),
      ]))),
    ]),
  );
}
