import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  bool busy = false;
  String? error;
  List<Map<String, dynamic>> videos = [];

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { title.dispose(); description.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final data = await db.from('video_library_items')
        .select('id,title,description,status,visibility,created_at')
        .eq('owner_user_id', db.auth.currentUser!.id)
        .order('created_at', ascending: false).limit(50);
      if (mounted) setState(() => videos = List<Map<String, dynamic>>.from(data));
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> upload() async {
    final name = title.text.trim();
    if (name.length < 2) { setState(() => error = 'Add a video title first.'); return; }
    setState(() { busy = true; error = null; });
    try {
      final file = await picker.pickVideo(source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 5));
      if (file == null) {
        return;
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 50 * 1024 * 1024) {
        throw Exception('This upload currently supports video files up to 50 MB.');
      }
      final userId = db.auth.currentUser!.id;
      final ext = file.name.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
      final mime = ext == 'mov' ? 'video/quicktime' : 'video/mp4';
      final path = '$userId/stream/${DateTime.now().microsecondsSinceEpoch}.$ext';
      await db.storage.from('nexora-media').uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: mime, upsert: false));
      final media = await db.from('media_assets').insert({
        'owner_user_id': userId, 'storage_path': path, 'media_type': 'video',
        'mime_type': mime, 'byte_size': bytes.length, 'visibility': 'private',
      }).select('id').single();
      await db.from('video_library_items').insert({
        'owner_user_id': userId, 'media_asset_id': media['id'],
        'title': name, 'description': description.text.trim(),
        'status': 'processing', 'visibility': 'private',
      });
      title.clear(); description.clear();
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video uploaded to your private library. Processing services are not connected yet.')),
        );
      }
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('NEXORA STREAM')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Your videos and creator library', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Uploads are private by default. Public playback will be enabled after secure transcoding and streaming are connected.'),
      const SizedBox(height: 18),
      TextField(controller: title, decoration: const InputDecoration(labelText: 'Video title', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      TextField(controller: description, minLines: 2, maxLines: 3,
        decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder())),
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
        subtitle: Text('${video['status']} · ${video['visibility']}'),
      ))),
    ]),
  );
}
