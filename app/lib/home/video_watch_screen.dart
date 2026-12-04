import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import '../services/video_download_service.dart';
import 'video_engagement_widget.dart';
import 'video_channel_subscription_widget.dart';

class VideoWatchScreen extends StatefulWidget {
  const VideoWatchScreen({super.key, required this.videoId});
  final String videoId;
  @override
  State<VideoWatchScreen> createState() => _VideoWatchScreenState();
}

class _VideoWatchScreenState extends State<VideoWatchScreen> {
  final db = Supabase.instance.client;
  Map<String, dynamic>? video;
  String? streamUrl;
  VideoPlayerController? controller;
  bool loading = true;
  bool downloading = false;
  double playbackSpeed = 1.0;
  String? error;

  @override
  void initState() { super.initState(); load(); }

  @override
  void dispose() { controller?.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final row = await db.from('video_library_items')
        .select('id,title,description,created_at,channel_id,video_channels(id,name,owner_user_id)')
        .eq('id', widget.videoId).eq('status', 'ready').eq('visibility', 'public').single();
      final data = Map<String, dynamic>.from(row);
      final playback = await db.functions.invoke('nexora-video-playback', body: {'videoId': widget.videoId});
      if (playback.status != 200 || playback.data is! Map || playback.data['hlsUrl'] == null) {
        throw Exception(playback.data is Map ? playback.data['error'] : 'Secure playback is unavailable.');
      }
      final url = playback.data['hlsUrl'].toString();
      final player = VideoPlayerController.networkUrl(Uri.parse(url));
      await player.initialize();
      await player.setLooping(false);
      if (!mounted) { await player.dispose(); return; }
      setState(() { video = data; streamUrl = url; controller = player; loading = false; });
      await player.play();
      _recordView();
    } catch (e) { if (mounted) setState(() { error = e.toString(); loading = false; }); }
  }

  Future<void> _recordView() async {
    try {
      await db.from('video_views').upsert({
        'video_id': widget.videoId,
        'viewer_user_id': db.auth.currentUser!.id,
        'watched_seconds': 0,
        'last_position_seconds': 0,
      }, onConflict: 'video_id,viewer_user_id');
    } catch (_) {}
  }

  Future<void> download() async {
    if (streamUrl == null || downloading) return;
    setState(() => downloading = true);
    try {
      final path = await saveVideoOffline(url: streamUrl!, title: (video?['title'] ?? 'NEXORA video').toString());
      if (path == null) throw Exception('Offline downloads are available in the mobile app.');
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('nexora_offline_video_downloads') ?? [];
      final entries = list.map((s) { try { return Map<String,dynamic>.from(jsonDecode(s)); } catch (_) { return <String,dynamic>{}; } }).where((e) => e.isNotEmpty && e['id'] != widget.videoId).toList();
      entries.add({'id': widget.videoId, 'title': video?['title'] ?? 'NEXORA video', 'kind': 'full', 'localPath': path, 'downloadedAt': DateTime.now().toIso8601String()});
      await prefs.setStringList('nexora_offline_video_downloads', entries.map(jsonEncode).toList());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Video saved for offline viewing.')));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Download failed: $e'))); }
    finally { if (mounted) setState(() => downloading = false); }
  }

  Future<void> saveToWatchLater() async {
    try {
      final uid = db.auth.currentUser!.id;
      var playlist = await db.from('video_playlists').select('id')
        .eq('owner_user_id', uid).eq('title', 'Watch later').maybeSingle();
      playlist ??= await db.from('video_playlists').insert({
        'owner_user_id': uid, 'title': 'Watch later', 'description': 'Videos saved to watch later', 'visibility': 'private',
      }).select('id').single();
      await db.from('video_playlist_items').upsert({
        'playlist_id': playlist['id'], 'video_kind': 'full', 'video_id': widget.videoId,
      }, onConflict: 'playlist_id,video_kind,video_id', ignoreDuplicates: true);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to Watch later.')));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: $e'))); }
  }

  Future<void> shareVideo() async {
    await Share.share('Watch "${video?['title'] ?? 'this video'}" on NEXORA Connect. Video ID: ${widget.videoId}');
  }

  @override
  Widget build(BuildContext context) {
    final channel = video?['video_channels'] as Map<String, dynamic>?;
    final player = controller;
    return Scaffold(
      appBar: AppBar(title: const Text('NEXORA VIDEOS')),
      body: loading ? const Center(child: CircularProgressIndicator())
        : error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
        : ListView(padding: const EdgeInsets.only(bottom: 28), children: [
          if (player != null && player.value.isInitialized)
            GestureDetector(
              onTap: () => setState(() => player.value.isPlaying ? player.pause() : player.play()),
              child: AspectRatio(aspectRatio: player.value.aspectRatio, child: Stack(fit: StackFit.expand, children: [
                VideoPlayer(player),
                Align(alignment: Alignment.bottomCenter, child: VideoProgressIndicator(player, allowScrubbing: true, padding: const EdgeInsets.all(12))),
                if (!player.value.isPlaying) const Center(child: Icon(Icons.play_circle_fill, size: 64, color: Colors.white)),
              ])),
            ),
          Padding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
            child: Text((video?['title'] ?? 'Video').toString(), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800))),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text((video?['description'] ?? '').toString())),
          if (channel != null) Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Row(children: [
              const CircleAvatar(child: Icon(Icons.video_library_outlined)),
              const SizedBox(width: 10),
              Expanded(child: Text((channel['name'] ?? 'Creator channel').toString(), style: const TextStyle(fontWeight: FontWeight.w700))),
              VideoChannelSubscriptionWidget(channelId: channel['id'].toString()),
            ])),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(spacing: 4, children: [
              IconButton(onPressed: saveToWatchLater, tooltip: 'Watch later', icon: const Icon(Icons.watch_later_outlined)),
              IconButton(onPressed: downloading ? null : download, tooltip: 'Download', icon: downloading ? const SizedBox(width: 18,height:18,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.download_outlined)),
              IconButton(onPressed: shareVideo, tooltip: 'Share', icon: const Icon(Icons.share_outlined)),
              PopupMenuButton<double>(
                tooltip: 'Playback speed',
                initialValue: playbackSpeed,
                onSelected: (value) async {
                  setState(() => playbackSpeed = value);
                  await player?.setPlaybackSpeed(value);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 0.5, child: Text('0.5×')),
                  PopupMenuItem(value: 0.75, child: Text('0.75×')),
                  PopupMenuItem(value: 1.0, child: Text('Normal speed')),
                  PopupMenuItem(value: 1.25, child: Text('1.25×')),
                  PopupMenuItem(value: 1.5, child: Text('1.5×')),
                  PopupMenuItem(value: 2.0, child: Text('2×')),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('${playbackSpeed}×', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ])),
          VideoEngagementWidget(videoId: widget.videoId),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text('About this video', style: Theme.of(context).textTheme.titleMedium)),
          Padding(padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
            child: Text((video?['description'] ?? 'No description provided.').toString())),
        ]),
    );
  }
}
