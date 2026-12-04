import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'creator_verification_screen.dart';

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
        db.from('video_library_items').select('id,title,description,status,visibility,created_at,channel_id')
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
    setState(() { busy = true; error = null; });
    try {
      final file = await picker.pickVideo(source: ImageSource.gallery);
      if (file == null) return;
      final userId = db.auth.currentUser!.id;
      if (db.auth.currentSession == null) throw Exception('Your session expired. Sign in again.');
      final response = await db.functions.invoke('nexora-video-upload',
        body: {'title': name, 'maxDurationSeconds': 21600});
      if (response.status != 200 || response.data is! Map || response.data['uploadURL'] == null) {
        final message = response.data is Map ? response.data['error'] : null;
        throw Exception(message ?? 'Unable to prepare the video upload.');
      }
      final uploadUrl = response.data['uploadURL'].toString();
      final streamUid = response.data['uid'].toString();
      final media = await db.from('media_assets').insert({
        'owner_user_id': userId, 'storage_path': 'cloudflare-stream/$streamUid',
        'media_type': 'video', 'mime_type': 'video/mp4',
        'byte_size': await file.length(), 'visibility': 'private',
      }).select('id').single();
      final video = await db.from('video_library_items').insert({
        'owner_user_id': userId, 'media_asset_id': media['id'],
        'channel_id': selectedChannelId, 'title': name,
        'description': description.text.trim(), 'status': 'processing',
        'visibility': videoVisibility, 'cloudflare_stream_uid': streamUid,
      }).select('id').single();
      await db.from('video_stream_uploads').insert({
        'owner_user_id': userId, 'video_id': video['id'],
        'provider': 'cloudflare_stream', 'provider_uid': streamUid,
        'upload_status': 'uploading',
      });
      final request = http.MultipartRequest('POST', Uri.parse(uploadUrl));
      if (kIsWeb) {
        request.files.add(http.MultipartFile.fromBytes('file', await file.readAsBytes(),
          filename: file.name, contentType: MediaType('video','mp4')));
      } else {
        request.files.add(await http.MultipartFile.fromPath('file', file.path,
          filename: file.name, contentType: MediaType('video','mp4')));
      }
      final streamed = await request.send();
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        final detail = await streamed.stream.bytesToString();
        await db.from('video_library_items').update({'status':'failed','processing_error':'Upload failed: ${streamed.statusCode}'}).eq('id',video['id']);
        await db.from('video_stream_uploads').update({'upload_status':'error'}).eq('video_id',video['id']);
        throw Exception('Video upload failed (${streamed.statusCode}). $detail');
      }
      title.clear(); description.clear();
      await load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Upload complete. NEXORA is processing your video for adaptive streaming. It will publish after processing and moderation.')),
      );
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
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
      const Text('Create a public creator channel, organise your videos and prepare releases. Videos are uploaded to secure Cloudflare Stream processing, converted for adaptive playback and held for NEXORA moderation before publication.'),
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
        TextField(controller: channelName, decoration: const InputDecoration(labelText: 'New channel name', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: busy ? null : createChannel,
          icon: const Icon(Icons.add), label: const Text('Create channel'))),
      ]))),
      const SizedBox(height: 18),
      TextField(controller: title, decoration: const InputDecoration(labelText: 'Video title', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      TextField(controller: description, minLines: 2, maxLines: 3,
        decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: videoVisibility,
        decoration: const InputDecoration(labelText: 'Video visibility', border: OutlineInputBorder()),
        items: const [
          DropdownMenuItem(value: 'public', child: Text('Public — anyone can discover it')),
          DropdownMenuItem(value: 'unlisted', child: Text('Unlisted — link access')),
          DropdownMenuItem(value: 'private', child: Text('Private — only you')),
        ],
        onChanged: (value) => setState(() => videoVisibility = value ?? 'private'),
      ),
      const SizedBox(height: 10),
      FilledButton.icon(onPressed: busy ? null : upload,
        icon: const Icon(Icons.video_library_outlined),
        label: Text(busy ? 'Uploading...' : 'Choose and upload video')),
      if (busy) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
      if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
      const SizedBox(height: 24),
      const Text('My uploads', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      if (videos.isEmpty) const Padding(padding: EdgeInsets.only(top: 12), child: Text('Your uploaded videos will appear here.')),
      ...videos.map((video) => Card(child: ListTile(
        leading: const Icon(Icons.video_file_outlined),
        title: Text(video['title'].toString()),
        subtitle: Text('${video['status']} · ${video['visibility']}${video['channel_id'] == null ? ' · No channel' : ' · Channel attached'}'),
      ))),
    ]),
  );
}
