import 'dart:convert';
import 'nexora_keyboard.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/video_download_service.dart';
import '../services/mux_upload_service.dart';
import '../services/video_upload_status.dart';
import '../services/video_edit_service.dart';
import 'destination_screen.dart';
import 'creator_verification_screen.dart';

Future<void> Function()? nexoraCreateShortAction;

class ShortsScreen extends StatefulWidget {
  const ShortsScreen({super.key, this.initialShortId});
  final String? initialShortId;
  @override
  State<ShortsScreen> createState() => _ShortsScreenState();
}

class _ShortsScreenState extends State<ShortsScreen> {
  static final Map<String, List<Map<String, dynamic>>> _shortsFeedCache = {};
  final db = Supabase.instance.client;
  final picker = ImagePicker();
  XFile? _selectedCover;
  final caption = TextEditingController();
  bool loading = true;
  bool uploading = false;
  String? error;
  List<Map<String, dynamic>> shorts = [];
  List<Map<String, dynamic>> myShorts = [];
  double uploadProgress = 0;
  String? uploadFileName;
  String uploadStage = '';
  String shortVisibility = 'public';
  PageController? pageController;

  @override
  void initState() { super.initState(); nexoraCreateShortAction = uploadShort; load(); }
  @override
  void dispose() { nexoraCreateShortAction = null; caption.dispose(); pageController?.dispose(); super.dispose(); }

  Future<void> load() async {
    final uid = db.auth.currentUser?.id;
    final cached = uid == null ? null : _shortsFeedCache[uid];
    if (mounted) setState(() {
      loading = cached == null;
      error = null;
      if (cached != null) shorts = List<Map<String, dynamic>>.from(cached);
    });
    try {
      final followingRows = uid == null
          ? <Map<String, dynamic>>[]
          : await db.from('follows')
              .select('followed_user_id')
              .eq('follower_user_id', uid);
      final followingIds = followingRows
          .map((row) => row['followed_user_id'].toString())
          .toList();

      final publicRows = await db.from('short_video_items')
          .select('id,owner_user_id,caption,created_at,status,mux_playback_id,thumbnail_path,media_assets!short_video_items_media_asset_id_fkey(storage_path)')
          .eq('status', 'ready')
          .eq('visibility', 'public')
          .order('created_at', ascending: false)
          .limit(60);

      final followerRows = followingIds.isEmpty
          ? <Map<String, dynamic>>[]
          : await db.from('short_video_items')
              .select('id,owner_user_id,caption,created_at,status,mux_playback_id,media_assets!short_video_items_media_asset_id_fkey(storage_path)')
              .eq('status', 'ready')
              .eq('visibility', 'followers')
              .inFilter('owner_user_id', followingIds)
              .order('created_at', ascending: false)
              .limit(60);

      final myRows = uid == null
          ? <Map<String, dynamic>>[]
          : await db.from('short_video_items')
              .select('id,owner_user_id,caption,created_at,status,mux_playback_id,thumbnail_path,processing_error,visibility')
              .eq('owner_user_id', uid)
              .order('created_at', ascending: false)
              .limit(20);

      final feed = <Map<String, dynamic>>[
        ...List<Map<String, dynamic>>.from(publicRows),
        ...List<Map<String, dynamic>>.from(followerRows),
      ]..sort((a, b) => DateTime.parse(b['created_at'].toString())
          .compareTo(DateTime.parse(a['created_at'].toString())));

      if (uid != null) _shortsFeedCache[uid] = feed.take(60).toList();
      if (mounted) {
        shorts = feed.take(60).toList();
        myShorts = List<Map<String, dynamic>>.from(myRows);
        final initialIndex = widget.initialShortId == null ? 0
          : shorts.indexWhere((item) => item['id'].toString() == widget.initialShortId);
        pageController?.dispose();
        pageController = PageController(initialPage: initialIndex < 0 ? 0 : initialIndex);
      }
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> uploadShort() async {
    if (uploading) return;
    setState(() { uploading = true; error = null; });
    String? shortId;
    String? thumbnailPath;
    try {
      final selectedFile = await picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 180),
      );
      if (selectedFile == null || !mounted) return;
      _selectedCover = await picker.pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1600);
      if (!mounted) return;
      var file = selectedFile;
      if (!kIsWeb) {
        final editedPath = await editVideoForPublish(context, selectedFile.path);
        if (editedPath == null) return;
        file = XFile(
          editedPath,
          name: 'nexora-short.mp4',
          mimeType: 'video/mp4',
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Video editing is available in the NEXORA iPhone and Android apps. This browser upload will use the original video.'),
        ));
      }
      if (!mounted) return;
      final confirmed = await _confirmShortDetails();
      if (!confirmed || !mounted) return;
      final uid = db.auth.currentUser?.id;
      if (uid == null || db.auth.currentSession == null) {
        throw Exception('Sign in again before uploading a Short.');
      }
      final fileSize = await file.length();
      final captionText = caption.text.trim();
      final title = captionText.isEmpty
          ? 'NEXORA Short'
          : captionText.substring(0, captionText.length > 180 ? 180 : captionText.length);
      final response = await db.functions.invoke('nexora-video-upload', body: {
        'title': title,
        'fileSize': fileSize,
        'fileName': file.name,
        'videoKind': 'short',
      });
      if (response.status != 200 || response.data is! Map ||
          response.data['uploadURL'] == null || response.data['uid'] == null) {
        final message = response.data is Map ? response.data['error'] : null;
        throw Exception(message ?? 'Unable to prepare the Short upload.');
      }
      final uploadUrl = response.data['uploadURL'].toString();
      final muxUploadId = response.data['uid'].toString();
      final ext = file.name.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
      final mime = ext == 'mov' ? 'video/quicktime' : 'video/mp4';
      if (_selectedCover != null) {
        final coverBytes = await _selectedCover!.readAsBytes();
        if (coverBytes.isEmpty || coverBytes.length > 10 * 1024 * 1024) {
          throw Exception('Choose a Short cover image smaller than 10 MB.');
        }
        final coverExt = _selectedCover!.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
        thumbnailPath = '$uid/short-thumbnails/${DateTime.now().microsecondsSinceEpoch}.$coverExt';
        await db.storage.from('nexora-media').uploadBinary(
          thumbnailPath, coverBytes,
          fileOptions: FileOptions(
            contentType: coverExt == 'png' ? 'image/png' : 'image/jpeg',
            upsert: false,
          ),
        );
      }
      final media = await db.from('media_assets').insert({
        'owner_user_id': uid,
        'storage_path': 'mux-stream/$muxUploadId',
        'media_type': 'video',
        'mime_type': file.mimeType ?? mime,
        'byte_size': fileSize,
        'visibility': 'private',
      }).select('id').single();
      final short = await db.from('short_video_items').insert({
        'owner_user_id': uid,
        'media_asset_id': media['id'],
        'caption': captionText,
        'status': 'processing',
        'visibility': shortVisibility,
        'mux_upload_id': muxUploadId,
        'thumbnail_path': thumbnailPath,
      }).select('id').single();
      shortId = short['id'].toString();
      if (mounted) setState(() { uploadFileName = file.name; uploadProgress = 0; uploadStage = 'Uploading video'; });
      nexoraActiveVideoUpload.value = {'fileName': file.name, 'progress': 0.0, 'stage': 'Uploading video'};
      await uploadToMux(
        uploadUri: Uri.parse(uploadUrl),
        file: file,
        fileSize: fileSize,
        onProgress: (sent, total) {
          if (!mounted) return;
          setState(() {
            uploadProgress = total > 0 ? (sent / total).clamp(0.0, 1.0).toDouble() : 0.0;
            uploadStage = uploadProgress >= 1 ? 'Upload complete · processing video' : 'Uploading video';
          });
          nexoraActiveVideoUpload.value = {'fileName': file.name, 'progress': total > 0 ? (sent / total).clamp(0.0, 1.0) : 0.0, 'stage': uploadProgress >= 1 ? 'Upload complete · processing video' : 'Uploading video'};
        },
      );
      if (mounted) {
        setState(() {
          uploadProgress = 1;
          uploadStage = 'Upload complete · processing video';
          uploading = false;
        });
      }
      nexoraActiveVideoUpload.value = {'fileName': file.name, 'progress': 1.0, 'stage': 'Upload complete · processing video'};
      caption.clear();
      _selectedCover = null;
      shortVisibility = 'public';
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Upload received. NEXORA is processing your Short. It will open automatically when ready.'),
        ));
      }
      await _waitForShortReadyAndPlay(shortId);
    } catch (e) {
      if (thumbnailPath != null) {
        try { await db.storage.from('nexora-media').remove([thumbnailPath]); } catch (_) {}
      }
      if (shortId != null) {
        try {
          final message = e.toString();
          await db.from('short_video_items').update({
            'status': 'failed',
            'processing_error': message.substring(0, message.length > 500 ? 500 : message.length),
          }).eq('id', shortId);
        } catch (_) {}
      }
      if (mounted) setState(() { error = 'Short upload failed: $e'; uploadStage = 'Upload failed'; });
      nexoraActiveVideoUpload.value = {'fileName': uploadFileName ?? 'Short video', 'progress': uploadProgress, 'stage': 'Upload failed'};
      await load();
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> _waitForShortReadyAndPlay(String? shortId) async {
    if (shortId == null) return;
    const maxAttempts = 120;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 5));
      if (!mounted) return;
      try {
        final row = await db.from('short_video_items')
            .select('id,owner_user_id,caption,created_at,status,mux_playback_id,thumbnail_path,processing_error,media_assets!short_video_items_media_asset_id_fkey(storage_path)')
            .eq('id', shortId)
            .maybeSingle();
        if (row == null) {
          if (mounted) setState(() => uploadStage = 'Upload record unavailable · check My uploads');
          return;
        }
        final status = row['status']?.toString();
        if (status == 'ready') {
          if (mounted) {
            setState(() => uploadStage = 'Ready · opening your Short');
            nexoraActiveVideoUpload.value = {'fileName': uploadFileName ?? 'Short video', 'progress': 1.0, 'stage': 'Ready · opening your Short'};
            await load();
            if (!mounted) return;
            await Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                backgroundColor: Colors.black,
                body: Stack(children: [
                  Positioned.fill(child: _ShortVideoPage(
                    key: ValueKey(shortId),
                    item: Map<String, dynamic>.from(row),
                  )),
                  Positioned(left: 8, top: 8, child: SafeArea(child: IconButton(
                    tooltip: 'Close video',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ))),
                ]),
              ),
            ));
          }
          return;
        }
        if (status == 'failed' || status == 'rejected') {
          final reason = row['processing_error']?.toString();
          if (mounted) setState(() => uploadStage =
              status == 'rejected' ? 'Processing complete · review required' : 'Processing failed');
          nexoraActiveVideoUpload.value = {'fileName': uploadFileName ?? 'Short video', 'progress': 1.0, 'stage': status == 'rejected' ? 'Processing complete · review required' : 'Processing failed'};
          if (mounted && reason != null && reason.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Short processing failed: $reason')),
            );
          }
          await load();
          return;
        }
        if (mounted) setState(() => uploadStage = 'Processing video · checking status');
        nexoraActiveVideoUpload.value = {'fileName': uploadFileName ?? 'Short video', 'progress': 1.0, 'stage': 'Processing video · checking status'};
      } catch (e) {
        debugPrint('Unable to refresh Short processing status: $e');
      }
    }
    if (mounted) {
      setState(() => uploadStage = 'Still processing · check My uploads shortly');
      nexoraActiveVideoUpload.value = {'fileName': uploadFileName ?? 'Short video', 'progress': 1.0, 'stage': 'Still processing · check My uploads shortly'};
      await load();
    }
  }

  Future<bool> _confirmShortDetails() async {
    var selectedVisibility = shortVisibility;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Before you post'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NexoraInputField(
                  controller: caption,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 180,
                  decoration: const InputDecoration(
                    labelText: 'Caption',
                    hintText: 'Add a caption to your Short',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedVisibility,
                  decoration: const InputDecoration(
                    labelText: 'Who can watch this?',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'public', child: Text('Everyone')),
                    DropdownMenuItem(value: 'followers', child: Text('Followers')),
                    DropdownMenuItem(value: 'private', child: Text('Only me')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedVisibility = value);
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Your Short will show here as processing while NEXORA prepares and reviews it.',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Continue to upload'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) shortVisibility = selectedVisibility;
    return confirmed == true;
  }

  void showMyUploads() {
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (sheetContext) => SafeArea(child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * .68,
        child: Column(children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 12), child: Align(
            alignment: Alignment.centerLeft,
            child: Text('My uploads', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          )),
          Expanded(child: myShorts.isEmpty
            ? const Center(child: Text('Your uploaded Shorts will appear here.'))
            : ListView.separated(
              itemCount: myShorts.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, index) {
                final item = myShorts[index];
                final itemStatus = item['status'].toString();
                final hasPlayback = (item['mux_playback_id'] ?? '').toString().isNotEmpty;
                final failed = item['processing_error'] != null ||
                    itemStatus == 'draft' || itemStatus == 'failed';
                final canPreview = hasPlayback &&
                    (itemStatus == 'processing' || itemStatus == 'ready');
                final status = failed ? 'Upload needs attention'
                    : itemStatus == 'ready' ? 'Published'
                    : itemStatus == 'rejected' ? 'Rejected by moderation'
                    : itemStatus == 'removed' ? 'Removed'
                    : canPreview ? 'Uploaded · waiting for moderation'
                    : 'Uploaded · processing video';
                return ListTile(
                  leading: _shortCover(item['thumbnail_path']?.toString(), size: 48),
                  title: Text((item['caption'] ?? 'NEXORA Short').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(status),
                  trailing: canPreview
                      ? const Icon(Icons.play_circle_outline)
                      : failed || itemStatus == 'rejected'
                          ? const Icon(Icons.error_outline)
                          : const Icon(Icons.hourglass_top),
                  onTap: canPreview ? () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
                      backgroundColor: Colors.black,
                      body: Stack(children: [
                        Positioned.fill(child: _ShortVideoPage(item: item)),
                        Positioned(left: 8, top: 8, child: SafeArea(child: IconButton(
                          tooltip: 'Close preview', onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ))),
                      ]),
                    )));
                  } : null,
                );
              },
            )),
        ]),
      )),
    );
  }

  Widget _shortCover(String? path, {double size = 48}) {
    if (path == null || path.isEmpty) {
      return SizedBox(width: size, height: size,
        child: const ColoredBox(color: Colors.black12,
          child: Icon(Icons.video_file_outlined)));
    }
    return FutureBuilder<String>(
      future: db.storage.from('nexora-media').createSignedUrl(path, 900),
      builder: (_, snapshot) => SizedBox(
        width: size, height: size,
        child: snapshot.hasData
          ? Image.network(snapshot.data!, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined))
          : const ColoredBox(color: Colors.black12,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      ),
    );
  }

  Widget _uploadProgressCard() => Card(
    margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.cloud_upload_outlined), const SizedBox(width: 8),
          Expanded(child: Text(uploadFileName ?? 'Video upload', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700))),
          Text('${(uploadProgress * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 9),
        LinearProgressIndicator(value: uploadProgress),
        const SizedBox(height: 7),
        Text(uploadStage.isEmpty ? 'Preparing upload' : uploadStage, style: Theme.of(context).textTheme.bodySmall),
      ],
    )),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('NEXORA SHORTS'),
      actions: [
        IconButton(tooltip: 'Creator verification', icon: const Icon(Icons.verified_outlined),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CreatorVerificationScreen()))),
        IconButton(tooltip: 'My uploads', icon: const Icon(Icons.video_library_outlined), onPressed: showMyUploads),
        IconButton(tooltip: 'Refresh Shorts', icon: const Icon(Icons.refresh), onPressed: load),
      ],
    ),
    body: Column(children: [
      if (uploadFileName != null) _uploadProgressCard(),
      Expanded(child: loading ? const Center(child: CircularProgressIndicator())
        : error != null && shorts.isEmpty ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
        : shorts.isEmpty ? _emptyState()
        : PageView.builder(
            controller: pageController,
            scrollDirection: Axis.vertical,
            itemCount: shorts.length,
            itemBuilder: (context, index) => _ShortVideoPage(
              key: ValueKey(shorts[index]['id']),
              item: shorts[index],
            ),
          )),
    ]),
  );

  Widget _emptyState() => Center(child: Padding(
    padding: const EdgeInsets.all(28),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.smart_display_outlined, size: 64),
      const SizedBox(height: 16),
      const Text('Your Shorts feed starts here', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Swipe vertically to move between short videos. Upload a Short to start building your creator library.', textAlign: TextAlign.center),
      const SizedBox(height: 18),
      OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CreatorVerificationScreen())),
        icon: const Icon(Icons.verified_outlined), label: const Text('Creator verification')),
      const SizedBox(height: 8),
      TextButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DestinationScreen(index: 3))),
        icon: const Icon(Icons.camera_alt_outlined), label: const Text('Open Snapshot')),
    ]),
  ));
}

class _ShortVideoPage extends StatefulWidget {
  const _ShortVideoPage({super.key, required this.item});
  final Map<String, dynamic> item;
  @override
  State<_ShortVideoPage> createState() => _ShortVideoPageState();
}

class _ShortVideoPageState extends State<_ShortVideoPage> with WidgetsBindingObserver {
  final db = Supabase.instance.client;
  VideoPlayerController? player;
  bool liked = false, following = false, requestSent = false, privateAccount = false, downloading = false;
  int likes = 0, comments = 0;
  String? error;
  String? creatorName;
  String? creatorHandle;
  String? thumbnailUrl;
  bool pausedByLifecycle = false;

  String get id => widget.item['id'].toString();
  String get ownerId => widget.item['owner_user_id'].toString();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    player?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && player?.value.isPlaying == true) {
      pausedByLifecycle = true;
      player?.pause();
    } else if (state == AppLifecycleState.resumed && pausedByLifecycle) {
      pausedByLifecycle = false;
      player?.play();
    }
  }

  Future<void> load() async {
    VideoPlayerController? nextPlayer;
    try {
      final thumbnailPath = widget.item['thumbnail_path']?.toString();
      if (thumbnailPath != null && thumbnailPath.isNotEmpty) {
        try {
          thumbnailUrl = await db.storage.from('nexora-media').createSignedUrl(thumbnailPath, 3600);
        } catch (_) {}
      }
      final asset = widget.item['media_assets'] as Map<String, dynamic>?;
      String url;
      final muxPlaybackId = widget.item['mux_playback_id']?.toString();
      if (muxPlaybackId != null && muxPlaybackId.isNotEmpty) {
        final playback = await db.functions.invoke(
          'nexora-video-playback',
          body: {'shortVideoId': id},
        );
        if (playback.status != 200 || playback.data is! Map || playback.data['hlsUrl'] == null) {
          throw Exception(playback.data is Map
              ? playback.data['error'] ?? 'Secure Short playback is unavailable.'
              : 'Secure Short playback is unavailable.');
        }
        url = playback.data['hlsUrl'].toString();
      } else {
        if (asset == null || asset['storage_path'] == null) {
          throw Exception('Video processing is not finished yet.');
        }
        url = await db.storage.from('nexora-media')
            .createSignedUrl(asset['storage_path'].toString(), 3600);
      }

      nextPlayer = VideoPlayerController.networkUrl(Uri.parse(url));
      await nextPlayer.initialize();
      await nextPlayer.setLooping(true);
      final uid = db.auth.currentUser?.id;
      if (uid != null && uid != ownerId) {
        try {
          await db.from('short_video_views').upsert({
            'short_video_id': id,
            'viewer_user_id': uid,
            'watched_seconds': 0,
            'last_position_seconds': 0,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }, onConflict: 'short_video_id,viewer_user_id');
        } catch (_) {
          // Analytics must never block video playback.
        }
      }
      if (!mounted) {
        await nextPlayer.dispose();
        return;
      }
      setState(() {
        player = nextPlayer;
        error = null;
      });
      await nextPlayer.play();

      // Creator details and engagement counts are secondary. A failed
      // metadata request must not turn a successfully initialized video into
      // a playback failure screen.
      try {
        if (uid == null) return;
        final profile = await db.from('profiles')
            .select('display_name,username,account_private')
            .eq('id', ownerId).maybeSingle();
        final likeRows = await db.from('video_engagement').select('id')
            .eq('video_kind', 'short').eq('video_id', id).eq('reaction', 'like');
        final commentRows = await db.from('video_comments').select('id')
            .eq('video_kind', 'short').eq('video_id', id);
        final ownReaction = await db.from('video_engagement').select('reaction')
            .eq('video_kind', 'short').eq('video_id', id).eq('user_id', uid).maybeSingle();
        final ownFollow = await db.from('follows').select('followed_user_id')
            .eq('follower_user_id', uid).eq('followed_user_id', ownerId).maybeSingle();
        final isPrivate = profile?['account_private'] == true;
        final pendingRequest = isPrivate && ownFollow == null
            ? await db.from('follow_requests').select('id')
                .eq('requester_user_id', uid)
                .eq('target_user_id', ownerId).eq('status', 'pending').maybeSingle()
            : null;
        if (!mounted) return;
        setState(() {
          likes = List<Map<String, dynamic>>.from(likeRows).length;
          comments = List<Map<String, dynamic>>.from(commentRows).length;
          liked = ownReaction?['reaction'] == 'like';
          following = ownFollow != null;
          privateAccount = isPrivate;
          requestSent = pendingRequest != null;
          creatorName = (profile?['display_name'] ?? 'NEXORA creator').toString();
          creatorHandle = profile?['username']?.toString();
        });
      } catch (e) {
        debugPrint('Short metadata unavailable for $id: $e');
      }
    } catch (e) {
      debugPrint('Short playback failed for $id: $e');
      if (nextPlayer != null && player != nextPlayer) {
        await nextPlayer.dispose();
      }
      if (mounted) {
        setState(() {
          player = null;
          error = 'This Short could not be played right now. Check your connection and try again.';
        });
      }
    }
  }

  Future<void> toggleLike() async {
    final uid = db.auth.currentUser!.id;
    final before = liked;
    setState(() { liked = !before; likes = (likes + (before ? -1 : 1)).clamp(0, 1 << 30).toInt(); });
    try {
      if (before) {
        await db.from('video_engagement').delete().eq('user_id',uid).eq('video_kind','short').eq('video_id',id);
      } else {
        await db.from('video_engagement').upsert({'user_id':uid,'video_kind':'short','video_id':id,'reaction':'like'},
          onConflict:'user_id,video_kind,video_id');
      }
    } catch (e) {
      if (mounted) setState(() { liked = before; likes = (likes + (before ? 1 : -1)).clamp(0, 1 << 30).toInt(); });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Like not saved: $e')));
    }
  }

  Future<void> toggleFollow() async {
    final uid = db.auth.currentUser!.id;
    if (uid == ownerId || requestSent) return;
    final before = following;
    setState(() => following = !before);
    try {
      if (before) {
        await db.from('follows').delete().eq('follower_user_id',uid).eq('followed_user_id',ownerId);
      } else if (privateAccount) {
        await db.from('follow_requests').insert({
          'requester_user_id': uid,
          'target_user_id': ownerId,
          'status': 'pending',
        });
        if (mounted) setState(() { following = false; requestSent = true; });
        return;
      } else {
        await db.from('follows').insert({'follower_user_id':uid,'followed_user_id':ownerId});
      }
    } catch (e) {
      if (mounted) setState(() => following = before);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Follow could not be updated: $e')));
    }
  }

  Future<void> openComments() async {
    final composer = TextEditingController();
    List<Map<String,dynamic>> items = [];
    try {
      final rows = await db.from('video_comments').select('id,author_user_id,body,created_at')
        .eq('video_kind','short').eq('video_id',id).order('created_at',ascending:true).limit(100);
      items = List<Map<String,dynamic>>.from(rows);
    } catch (_) {}
    if (!mounted) { composer.dispose(); return; }
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,showDragHandle:true,
      builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>Padding(
        padding:EdgeInsets.only(left:16,right:16,top:12,bottom:MediaQuery.of(ctx).viewInsets.bottom+16),
        child:SizedBox(height:MediaQuery.of(ctx).size.height*.68,child:Column(children:[
          const Align(alignment:Alignment.centerLeft,child:Text('Comments',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800))),
          const SizedBox(height:10),
          Expanded(child:items.isEmpty?const Center(child:Text('Be the first to comment.')):ListView(children:items.map((row)=>ListTile(
            leading:const CircleAvatar(child:Icon(Icons.person_outline)),
            title:const Text('NEXORA member'),subtitle:Text(row['body'].toString()),
          )).toList())),
          Row(children:[
            Expanded(child:NexoraInputField(controller:composer,minLines:1,maxLines:3,decoration:const InputDecoration(hintText:'Add a comment',border:OutlineInputBorder()))),
            IconButton.filled(onPressed:()async{
              final body=composer.text.trim(); if(body.isEmpty)return;
              try{
                await db.from('video_comments').insert({'video_id':id,'video_kind':'short','author_user_id':db.auth.currentUser!.id,'body':body});
                composer.clear();
                final rows=await db.from('video_comments').select('id,author_user_id,body,created_at').eq('video_kind','short').eq('video_id',id).order('created_at').limit(100);
                refresh(()=>items=List<Map<String,dynamic>>.from(rows));
                if(mounted)setState(()=>comments=items.length);
              }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Comment failed: $e')));}
            },icon:const Icon(Icons.send)),
          ]),
        ])),
      )));
    composer.dispose();
  }

  Future<void> download() async {
    if(downloading)return;
    setState(()=>downloading=true);
    try{
      final response = await db.functions.invoke(
        'nexora-video-playback',
        body: {'shortVideoId': id},
      );
      if (response.status != 200 || response.data is! Map || response.data['hlsUrl'] == null) {
        throw Exception(response.data is Map ? response.data['error'] : 'Secure playback is unavailable.');
      }
      final path = await saveVideoOffline(
        url: response.data['hlsUrl'].toString(),
        title: (widget.item['caption'] ?? 'NEXORA Short').toString(),
      );
      if(path==null)throw Exception('Offline downloads are available in the mobile app.');
      final prefs=await SharedPreferences.getInstance();
      final raw=prefs.getStringList('nexora_offline_video_downloads')??[];
      final entries=raw.map((s){try{return Map<String,dynamic>.from(jsonDecode(s));}catch(_){return <String,dynamic>{};}}).where((e)=>e.isNotEmpty&&e['id']!=id).toList();
      entries.add({'id':id,'title':widget.item['caption']??'NEXORA Short','kind':'short','localPath':path,'downloadedAt':DateTime.now().toIso8601String()});
      await prefs.setStringList('nexora_offline_video_downloads',entries.map(jsonEncode).toList());
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Short saved for offline viewing.')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Download failed: $e')));}
    finally{if(mounted)setState(()=>downloading=false);}
  }

  Future<void> share() async { await Share.share('Watch this NEXORA Short: ${widget.item['caption'] ?? 'Short video'} · ID $id'); }

  @override
  Widget build(BuildContext context) {
    final controller=player;
    return Stack(fit:StackFit.expand,children:[
      Container(color:Colors.black),
      if(controller==null&&thumbnailUrl!=null)
        Positioned.fill(child: Image.network(thumbnailUrl!,fit:BoxFit.cover,
          errorBuilder:(_,__,___)=>const SizedBox.shrink())),
      if(controller!=null&&controller.value.isInitialized)
        GestureDetector(onTap:()=>setState(()=>controller.value.isPlaying?controller.pause():controller.play()),
          child:Center(child:AspectRatio(aspectRatio:controller.value.aspectRatio,child:VideoPlayer(controller)))),
      if(error!=null)
        Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(
          mainAxisSize:MainAxisSize.min,children:[
            const Icon(Icons.cloud_off_outlined,color:Colors.white70,size:38),
            const SizedBox(height:12),
            Text(error!,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white)),
            const SizedBox(height:14),
            OutlinedButton.icon(
              onPressed:() { setState(() { error=null; }); load(); },
              icon:const Icon(Icons.refresh),label:const Text('Try again'),
            ),
          ],
        ))),
      if(controller==null&&error==null)const Center(child:CircularProgressIndicator()),
      Positioned(left:14,right:86,bottom:26,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(creatorName??'NEXORA creator',style:const TextStyle(color:Colors.white,fontSize:16,fontWeight:FontWeight.w800)),
        if(creatorHandle!=null)Text('@$creatorHandle',style:const TextStyle(color:Colors.white70)),
        const SizedBox(height:8),
        Text((widget.item['caption']??'').toString(),maxLines:4,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:14)),
      ])),
      Positioned(right:10,bottom:24,child:Column(children:[
        _action(Icons.favorite,liked?'$likes':'$likes',toggleLike,liked?const Color(0xFFE56C88):Colors.white),
        _action(Icons.mode_comment_outlined,'$comments',openComments,Colors.white),
        _action(Icons.share_outlined,'Share',share,Colors.white),
        _action(following?Icons.person:Icons.person_add_alt_1,following?'Following':requestSent?'Requested':privateAccount?'Request':'Follow',toggleFollow,Colors.white),
        _action(Icons.download_outlined,downloading?'Saving':'Download',download,Colors.white),
        _action(Icons.flag_outlined,'Report',()=>reportNexoraContent(context,targetType:'short',targetId:id),Colors.white),
      ])),
      if(controller!=null&&controller.value.isInitialized)
        Positioned(left:0,right:0,bottom:0,child:VideoProgressIndicator(controller,allowScrubbing:true,padding:const EdgeInsets.symmetric(horizontal:12,vertical:4))),
    ]);
  }

  Widget _action(IconData icon,String label,VoidCallback onTap,Color color)=>Padding(
    padding:const EdgeInsets.only(bottom:14),
    child:SizedBox(width:66,child:Column(children:[
      IconButton(onPressed:onTap,icon:Icon(icon,color:color,size:27),tooltip:label),
      Text(label,style:const TextStyle(color:Colors.white,fontSize:10),maxLines:1,overflow:TextOverflow.ellipsis),
    ])),
  );
}
