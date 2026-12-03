import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LensScreen extends StatefulWidget {
  const LensScreen({super.key});
  @override
  State<LensScreen> createState() => _LensScreenState();
}

class _LensScreenState extends State<LensScreen> {
  final picker = ImagePicker();
  final db = Supabase.instance.client;
  bool busy = false;
  String? error;
  List<Map<String, dynamic>> assets = [];

  @override
  void initState() { super.initState(); loadAssets(); }

  Future<void> loadAssets() async {
    try {
      final userId = db.auth.currentUser!.id;
      final rows = await db.from('media_assets')
        .select('id,storage_path,media_type,mime_type,created_at')
        .eq('owner_user_id', userId).order('created_at', ascending: false).limit(30);
      final items = <Map<String, dynamic>>[];
      for (final row in List<Map<String, dynamic>>.from(rows)) {
        final signed = await db.storage.from('nexora-media')
          .createSignedUrl(row['storage_path'].toString(), 3600);
        items.add({...row, 'signed_url': signed});
      }
      if (mounted) setState(() { assets = items; error = null; });
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> capture({required bool video, required ImageSource source}) async {
    setState(() { busy = true; error = null; });
    try {
      final XFile? file = video
        ? await picker.pickVideo(source: source, maxDuration: const Duration(minutes: 5))
        : await picker.pickImage(source: source, imageQuality: 88, maxWidth: 2560);
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 50 * 1024 * 1024) {
        throw Exception('Choose a non-empty file smaller than 50 MB.');
      }
      final mime = _mime(file.name, video);
      final userId = db.auth.currentUser!.id;
      final extension = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : (video ? 'mp4' : 'jpg');
      final path = '$userId/lens/${DateTime.now().microsecondsSinceEpoch}.$extension';
      await db.storage.from('nexora-media').uploadBinary(
        path, bytes, fileOptions: FileOptions(contentType: mime, upsert: false),
      );
      await db.from('media_assets').insert({
        'owner_user_id': userId, 'storage_path': path,
        'media_type': video ? 'video' : 'image',
        'mime_type': mime, 'byte_size': bytes.length, 'visibility': 'private',
      });
      await loadAssets();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _mime(String name, bool video) {
    final ext = name.split('.').last.toLowerCase();
    if (video) return ext == 'mov' ? 'video/quicktime' : 'video/mp4';
    if (ext == 'png') return 'image/png';
    if (ext == 'webp') return 'image/webp';
    return 'image/jpeg';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('NEXORA LENS')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Capture and keep moments in your private NEXORA library.',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: FilledButton.icon(
          onPressed: busy ? null : () => capture(video: false, source: ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined), label: const Text('Take photo'),
        )),
        const SizedBox(width: 10),
        Expanded(child: OutlinedButton.icon(
          onPressed: busy ? null : () => capture(video: true, source: ImageSource.camera),
          icon: const Icon(Icons.videocam_outlined), label: const Text('Record video'),
        )),
      ]),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: busy ? null : () => capture(video: false, source: ImageSource.gallery),
        icon: const Icon(Icons.photo_library_outlined), label: const Text('Choose from photos'),
      ),
      if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
      if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 18),
      const Text('Private media library', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      if (assets.isEmpty) const Text('Your captured photos and videos will appear here.'),
      ...assets.map((asset) => Card(child: ListTile(
        leading: Icon(asset['media_type'] == 'video' ? Icons.video_file_outlined : Icons.image_outlined),
        title: Text(asset['media_type'] == 'video' ? 'Video' : 'Photo'),
        subtitle: Text(asset['created_at'].toString()),
        trailing: IconButton(
          tooltip: 'Open private media',
          icon: const Icon(Icons.open_in_new),
          onPressed: () => showDialog<void>(context: context, builder: (ctx) => AlertDialog(
            title: const Text('Private media'),
            content: SelectableText(asset['signed_url'].toString()),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
          )),
        ),
      ))),
    ]),
  );
}
