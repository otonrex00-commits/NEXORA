import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'destination_screen.dart';
import 'creator_verification_screen.dart';

class ShortsScreen extends StatefulWidget {
  const ShortsScreen({super.key});

  @override
  State<ShortsScreen> createState() => _ShortsScreenState();
}

class _ShortsScreenState extends State<ShortsScreen> {
  final db = Supabase.instance.client;
  final picker = ImagePicker();
  bool busy = false;
  String? error;
  List<Map<String, dynamic>> uploads = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await db.from('short_video_items')
          .select('id,caption,status,visibility,created_at')
          .eq('owner_user_id', db.auth.currentUser!.id)
          .order('created_at', ascending: false)
          .limit(30);
      if (mounted) {
        setState(() => uploads = List<Map<String, dynamic>>.from(rows));
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> createShort() async {
    setState(() { busy = true; error = null; });
    String? uploadedPath;
    try {
      final file = await picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 180),
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 50 * 1024 * 1024) {
        throw Exception('Choose a Short smaller than 50 MB.');
      }
      final uid = db.auth.currentUser!.id;
      final ext = file.name.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
      final mime = ext == 'mov' ? 'video/quicktime' : 'video/mp4';
      uploadedPath = '$uid/shorts/${DateTime.now().microsecondsSinceEpoch}.$ext';
      await db.storage.from('nexora-media').uploadBinary(
        uploadedPath,
        bytes,
        fileOptions: FileOptions(contentType: mime, upsert: false),
      );
      final asset = await db.from('media_assets').insert({
        'owner_user_id': uid,
        'storage_path': uploadedPath,
        'media_type': 'video',
        'mime_type': mime,
        'byte_size': bytes.length,
        'visibility': 'private',
      }).select('id').single();
      await db.from('short_video_items').insert({
        'owner_user_id': uid,
        'media_asset_id': asset['id'],
        'caption': '',
        'status': 'processing',
        'visibility': 'public',
      });
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(
            'Short uploaded. It will appear in the public feed after processing and review are connected.',
          )),
        );
      }
    } catch (e) {
      if (uploadedPath != null) {
        try { await db.storage.from('nexora-media').remove([uploadedPath]); } catch (_) {}
      }
      if (mounted) setState(() => error = 'Short upload failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('NEXORA SHORTS'),
      actions: [
        IconButton(
          tooltip: 'Shorts creator verification',
          icon: const Icon(Icons.verified_outlined),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const CreatorVerificationScreen(),
          )),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: busy ? null : createShort,
      icon: const Icon(Icons.add),
      label: Text(busy ? 'Uploading…' : 'Create Short'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC9A96E).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.smart_display_outlined,
                      size: 38,
                      color: Color(0xFFC9A96E),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Short videos, made to move',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Upload vertical videos up to 3 minutes. Swipe playback, '
                    'public streaming and creator effects are the next stage '
                    'of the Shorts player pipeline.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const CreatorVerificationScreen(),
                    )),
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Shorts creator verification'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DestinationScreen(index: 3),
                      ),
                    ),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Open Lens'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text('Your Shorts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        if (busy) const LinearProgressIndicator(),
        if (error != null) Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(error!, style: const TextStyle(color: Colors.redAccent)),
        ),
        if (uploads.isEmpty) const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('Your uploaded Shorts will appear here.'),
        ),
        ...uploads.map((item) => Card(
          child: ListTile(
            leading: const Icon(Icons.smart_display_outlined),
            title: Text((item['caption'] ?? 'Untitled Short').toString()),
            subtitle: Text('${item['status']} · ${item['visibility']}'),
          ),
        )),
      ],
    ),
  );
}
