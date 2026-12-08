import 'package:flutter/foundation.dart' show kIsWeb;
import 'nexora_keyboard.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'creator_verification_screen.dart';
import '../services/mux_upload_service.dart';
import '../services/video_edit_service.dart';
import 'video_watch_screen.dart';
import '../services/video_upload_status.dart';

class StreamScreen extends StatefulWidget {
  const StreamScreen({super.key});
  @override
  State<StreamScreen> createState() => _StreamScreenState();
}

class _StreamScreenState extends State<StreamScreen> {
  final db = Supabase.instance.client;
  final picker = ImagePicker();
  final title = TextEditingController();
  final description = TextEditingController();
  final channelName = TextEditingController();
  bool busy = false;
  double uploadProgress = 0;
  String? uploadFileName;
  String uploadStage = '';
  String videoVisibility = 'private';
  String? error;
  String? selectedChannelId;
  List<Map<String, dynamic>> channels = [];
  List<Map<String, dynamic>> videos = [];

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { title.dispose(); description.dispose(); channelName.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final userId = db.auth.currentUser!.id;
      final results = await Future.wait([
        db.from('video_library_items').select('id,title,description,status,visibility,created_at,channel_id,mux_playback_id,processing_error')
          .eq('owner_user_id', userId).order('created_at', ascending: false).limit(50),
        db.from('video_channels').select('id,name,description,visibility,created_at')
          .eq('owner_user_id', userId).order('created_at', ascending: false).limit(30),
      ]);
      if (mounted) {
        setState(() {
          videos = List<Map<String, dynamic>>.from(results[0]);
          channels = List<Map<String, dynamic>>.from(results[1]);
          if (selectedChannelId != null && !channels.any((c) => c['id'].toString() == selectedChannelId)) { selectedChannelId = null; }
        });
      }
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> createChannel() async {
    final name = channelName.text.trim();
    if (name.length < 2) { setState(() => error = 'Enter a channel name.'); return; }
    setState(() { busy = true; error = null; });
    try {
      final row = await db.from('video_channels').insert({
        'owner_user_id': db.auth.currentUser!.id,
        'name': name,
        'description': 'NEXORA creator channel',
        'visibility': 'public',
      }).select('id').single();
      channelName.clear();
      selectedChannelId = row['id'].toString();
      await load();
    } catch (e) { if (mounted) setState(() => error = 'Unable to create channel: $e'); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> upload() async {
    final name = title.text.trim();
    if (name.length < 2) { setState(() => error = 'Add a video title first.'); return; }
    setState(() { busy = true; error = null; uploadProgress = 0; uploadStage = 'Choosing video'; });
    String? videoId;
    try {
      final selectedFile = await picker.pickVideo(source: ImageSource.gallery);
      if (selectedFile == null || !mounted) return;
      var file = selectedFile;
      if (!kIsWeb) {
        final editedPath = await editVideoForPublish(context, selectedFile.path);
        if (editedPath == null) return;
        file = XFile(
          editedPath,
          name: 'nexora-video.mp4',
          mimeType: 'video/mp4',
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Video editing is available in the NEXORA iPhone and Android apps. This browser upload will use the original video.'),
        ));
      }
      final userId = db.auth.currentUser!.id;
      if (db.auth.currentSession == null) throw Exception('Your session expired. Sign in again.');
      final fileSize = await file.length();
      if (mounted) setState(() { uploadFileName = file.name; uploadStage = 'Preparing secure upload'; uploadProgress = 0; });
      nexoraActiveVideoUpload.value = {'fileName': file.name, 'progress': 0.0, 'stage': 'Preparing secure upload'};
      final response = await db.functions.invoke('nexora-video-upload',
        body: {'title': name, 'fileSize': fileSize, 'fileName': file.name});
      if (response.status != 200 || response.data is! Map || response.data['uploadURL'] == null) {
        final message = response.data is Map ? response.data['error'] : null;
        throw Exception(message ?? 'Unable to prepare the video upload.');
      }
      final uploadUrl = response.data['uploadURL'].toString();
      final muxUploadId = response.data['uid'].toString();
      final media = await db.from('media_assets').insert({
        'owner_user_id': userId, 'storage_path': 'mux-stream/$muxUploadId',
        'media_type': 'video', 'mime_type': file.mimeType ?? 'application/octet-stream',
        'byte_size': fileSize, 'visibility': 'private',
      }).select('id').single();
      final video = await db.from('video_library_items').insert({
        'owner_user_id': userId, 'media_asset_id': media['id'],
        'channel_id': selectedChannelId, 'title': name,
        'description': description.text.trim(), 'status': 'processing',
        'visibility': videoVisibility, 'mux_upload_id': muxUploadId,
      }).select('id').single();
      videoId = video['id'].toString();
      await db.from('video_stream_uploads').insert({
        'owner_user_id': userId, 'video_id': video['id'],
        'provider': 'mux', 'provider_uid': muxUploadId,
        'upload_status': 'uploading',
      });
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
      if (mounted) setState(() { uploadProgress = 1; uploadStage = 'Upload complete · processing video'; busy = false; });
      nexoraActiveVideoUpload.value = {'fileName': file.name, 'progress': 1.0, 'stage': 'Upload complete · processing video'};
      title.clear(); description.clear();
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Upload received. Mux is processing your video. It will open automatically when ready for playback.')),
        );
      }
      await _waitForVideoReadyAndPlay(videoId, file.name);
    } catch (e) {
      if (videoId != null) {
        try {
          await db.from('video_library_items').update({ 'status': 'failed', 'processing_error': e.toString().substring(0, e.toString().length > 500 ? 500 : e.toString().length) }).eq('id', videoId);
          await db.from('video_stream_uploads').update({ 'upload_status': 'error' }).eq('video_id', videoId).eq('provider', 'mux');
        } catch (_) {}
      }
      if (mounted) setState(() { error = e.toString(); uploadStage = 'Upload failed'; });
      nexoraActiveVideoUpload.value = {'fileName': uploadFileName ?? 'Video upload', 'progress': uploadProgress, 'stage': 'Upload failed'};
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _waitForVideoReadyAndPlay(String? videoId, String fileName) async {
    if (videoId == null) return;
    for (var attempt = 0; attempt < 120; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 5));
      if (!mounted) return;
      try {
        final row = await db.from('video_library_items')
            .select('id,status,processing_error')
            .eq('id', videoId)
            .maybeSingle();
        final status = row?['status']?.toString();
        if (status == 'ready') {
          if (mounted) {
            setState(() => uploadStage = 'Ready · opening your video');
            nexoraActiveVideoUpload.value = {'fileName': fileName, 'progress': 1.0, 'stage': 'Ready · opening your video'};
            await load();
            if (!mounted) return;
            await Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => VideoWatchScreen(videoId: videoId),
            ));
          }
          return;
        }
        if (status == 'failed' || status == 'rejected') {
          if (mounted) setState(() => uploadStage = status == 'rejected'
              ? 'Processing complete · review required' : 'Processing failed');
          nexoraActiveVideoUpload.value = {'fileName': fileName, 'progress': 1.0, 'stage': status == 'rejected'
              ? 'Processing complete · review required' : 'Processing failed'};
          await load();
          return;
        }
        nexoraActiveVideoUpload.value = {'fileName': fileName, 'progress': 1.0, 'stage': 'Processing video · checking status'};
      } catch (e) {
        debugPrint('Unable to refresh video processing status: $e');
      }
    }
    if (mounted) setState(() => uploadStage = 'Still processing · check your video library shortly');
    nexoraActiveVideoUpload.value = {'fileName': fileName, 'progress': 1.0, 'stage': 'Still processing · check your video library shortly'};
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('NEXORA VIDEOS'),
      actions: [
        IconButton(
          tooltip: 'Creator verification',
          icon: const Icon(Icons.verified_outlined),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const CreatorVerificationScreen(),
          )),
        ),
      ],
    ),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Your videos and creator library', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Create a public creator channel, organise your videos and prepare releases. Videos are uploaded to secure Mux processing, converted for adaptive playback and held for NEXORA moderation before publication.'),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const CreatorVerificationScreen(),
        )),
        icon: const Icon(Icons.verified_outlined),
        label: const Text('Apply for Shorts / Videos verification'),
      ),
      const SizedBox(height: 18),
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Creator channel', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (channels.isNotEmpty) DropdownButtonFormField<String>(initialValue: selectedChannelId,
          decoration: const InputDecoration(labelText: 'Attach upload to channel', border: OutlineInputBorder()),
          items: channels.map((channel) => DropdownMenuItem(value: channel['id'].toString(), child: Text(channel['name'].toString()))).toList(),
          onChanged: (value) => setState(() => selectedChannelId = value)),
        if (channels.isEmpty) const Text('You have not created a channel yet.'),
        const SizedBox(height: 8),
        NexoraInputField(controller: channelName, decoration: const InputDecoration(labelText: 'New channel name', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: busy ? null : createChannel,
          icon: const Icon(Icons.add), label: const Text('Create channel'))),
      ]))),
      const SizedBox(height: 18),
      NexoraInputField(controller: title, decoration: const InputDecoration(labelText: 'Video title', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      NexoraInputField(controller: description, minLines: 2, maxLines: 3,
        decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: videoVisibility,
        decoration: const InputDecoration(labelText: 'Video visibility', border: OutlineInputBorder()),
        items: const [
          DropdownMenuItem(value: 'public', child: Text('Public — anyone can discover it')),
          DropdownMenuItem(value: 'followers', child: Text('Followers — approved followers only')),
          DropdownMenuItem(value: 'unlisted', child: Text('Unlisted — link access')),
          DropdownMenuItem(value: 'private', child: Text('Private — only you')),
        ],
        onChanged: (value) => setState(() => videoVisibility = value ?? 'private'),
      ),
      const SizedBox(height: 10),
      if (uploadFileName != null) Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.cloud_upload_outlined), const SizedBox(width: 8), Expanded(child: Text(uploadFileName!, maxLines: 1, overflow: TextOverflow.ellipsis)), Text('${(uploadProgress * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800))]),
        const SizedBox(height: 9), LinearProgressIndicator(value: uploadProgress), const SizedBox(height: 7),
        Text(uploadStage, style: Theme.of(context).textTheme.bodySmall),
      ]))),
      FilledButton.icon(onPressed: busy ? null : upload,
        icon: const Icon(Icons.video_library_outlined),
        label: Text(busy ? 'Uploading...' : 'Choose and upload video')),
      if (busy) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
      if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
      const SizedBox(height: 24),
      const Text('My uploads', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      if (videos.isEmpty) const Padding(padding: EdgeInsets.only(top: 12), child: Text('Your uploaded videos will appear here.')),
      ...videos.map((video) {
        final status = video['status']?.toString() ?? '';
        final hasPlayback = (video['mux_playback_id'] ?? '').toString().isNotEmpty;
        final canPreview = hasPlayback && (status == 'processing' || status == 'ready');
        final failed = status == 'failed' || video['processing_error'] != null;
        return Card(
          child: ListTile(
            leading: Icon(failed ? Icons.error_outline : Icons.video_file_outlined),
            title: Text(video['title'].toString()),
            subtitle: Text('${failed ? 'Upload failed' : (canPreview && status == 'processing' ? 'Uploaded · awaiting moderation' : status)} · ${video['visibility']}${video['channel_id'] == null ? ' · No channel' : ' · Channel attached'}'),
            trailing: Icon(canPreview ? Icons.play_circle_outline : Icons.chevron_right),
            onTap: canPreview
                ? () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VideoWatchScreen(
                          videoId: video['id'].toString(),
                        ),
                      ),
                    )
                : null,
          ),
        );
      }),
    ]),
  );
}
