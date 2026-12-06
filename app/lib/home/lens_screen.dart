import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/lens_image_filter_service.dart';
import '../services/lens_video_filter_service.dart';

class _LensFilter {
  const _LensFilter(this.name, this.matrix);
  final String name;
  final List<double>? matrix;
}

const _filters = <_LensFilter>[
  _LensFilter('Original', null),
  _LensFilter('Warm', <double>[1.12,0,0,0,8, 0,1.04,0,0,3, 0,0,0.88,0,0, 0,0,0,1,0]),
  _LensFilter('Cool', <double>[0.92,0,0,0,0, 0,1.02,0,0,0, 0,0,1.16,0,8, 0,0,0,1,0]),
  _LensFilter('Mono', <double>[0.2126,0.7152,0.0722,0,0, 0.2126,0.7152,0.0722,0,0, 0.2126,0.7152,0.0722,0,0, 0,0,0,1,0]),
  _LensFilter('Fade', <double>[0.9,0,0,0,18, 0,0.9,0,0,18, 0,0,0.9,0,18, 0,0,0,1,0]),
  _LensFilter('Vivid', <double>[1.24,0,0,0,-12, 0,1.18,0,0,-10, 0,0,1.18,0,-10, 0,0,0,1,0]),
  _LensFilter('Rose', <double>[1.08,0,0,0,7, 0,0.92,0,0,0, 0,0,0.98,0,3, 0,0,0,1,0]),
  _LensFilter('Cinematic', <double>[1.10,0,0,0,-8, 0,1.04,0,0,-4, 0,0,1.12,0,-6, 0,0,0,1,0]),
  _LensFilter('Amber', <double>[1.18,0,0,0,10, 0,1.06,0,0,5, 0,0,0.82,0,-6, 0,0,0,1,0]),
  _LensFilter('Silver', <double>[0.28,0.66,0.08,0,0, 0.28,0.66,0.08,0,0, 0.28,0.66,0.08,0,0, 0,0,0,1,0]),
  _LensFilter('Soft', <double>[0.96,0,0,0,10, 0,0.96,0,0,10, 0,0,0.96,0,10, 0,0,0,1,0]),
  _LensFilter('Night', <double>[0.86,0,0,0,-8, 0,0.90,0,0,-8, 0,0,1.08,0,3, 0,0,0,1,0]),
  _LensFilter('Teal', <double>[0.92,0,0,0,-2, 0,1.06,0,0,2, 0,0,1.16,0,8, 0,0,0,1,0]),
];

class LensScreen extends StatefulWidget {
  const LensScreen({super.key});
  @override
  State<LensScreen> createState() => _LensScreenState();
}

class _LensScreenState extends State<LensScreen> {
  final db = Supabase.instance.client;
  final picker = ImagePicker();
  CameraController? camera;
  List<CameraDescription> cameras = [];
  int cameraIndex = 0;
  int filterIndex = 0;
  bool busy = false;
  bool recording = false;
  bool loadingCamera = true;
  String? error;
  List<Map<String, dynamic>> assets = [];

  @override
  void initState() {
    super.initState();
    _initCamera();
    loadAssets();
  }

  Future<void> _initCamera() async {
    try {
      cameras = await availableCameras();
      if (cameras.isEmpty) throw Exception('No camera is available on this device.');
      cameraIndex = cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
      if (cameraIndex < 0) cameraIndex = 0;
      await _startCamera();
    } catch (e) {
      if (mounted) setState(() { error = 'Camera unavailable: $e'; loadingCamera = false; });
    }
  }

  Future<void> _startCamera() async {
    final previous = camera;
    camera = null;
    await previous?.dispose();
    final next = CameraController(cameras[cameraIndex], ResolutionPreset.high,
      enableAudio: true, imageFormatGroup: ImageFormatGroup.jpeg);
    camera = next;
    await next.initialize();
    if (!mounted) { await next.dispose(); return; }
    setState(() { loadingCamera = false; error = null; });
  }

  Future<void> _switchCamera() async {
    if (busy || recording || cameras.length < 2) return;
    setState(() { loadingCamera = true; });
    cameraIndex = (cameraIndex + 1) % cameras.length;
    try { await _startCamera(); }
    catch (e) { if (mounted) setState(() { loadingCamera = false; error = e.toString(); }); }
  }

  Future<void> loadAssets() async {
    try {
      final userId = db.auth.currentUser!.id;
      final rows = await db.from('media_assets').select(
        'id,storage_path,media_type,mime_type,created_at')
        .eq('owner_user_id', userId).order('created_at', ascending: false).limit(30);
      final items = <Map<String, dynamic>>[];
      for (final row in List<Map<String, dynamic>>.from(rows)) {
        final signed = await db.storage.from('nexora-media')
          .createSignedUrl(row['storage_path'].toString(), 3600);
        items.add({...row, 'signed_url': signed});
      }
      if (mounted) setState(() { assets = items; });
    } catch (_) { /* Keep the camera usable if the library cannot load. */ }
  }

  Future<void> _upload(XFile file, {required bool video}) async {
    final sourceSize = await file.length();
    if (sourceSize == 0 || sourceSize > 50 * 1024 * 1024) {
      throw Exception('Choose media smaller than 50 MB.');
    }
    final selectedFilter = _filters[filterIndex];
    var uploadFile = file;
    if (selectedFilter.matrix != null) {
      uploadFile = video
          ? await applyLensVideoFilter(file, filterName: selectedFilter.name)
          : await applyLensImageFilter(
              file,
              filterName: selectedFilter.name,
              matrix: selectedFilter.matrix!,
            );
    }

    final bytes = await uploadFile.readAsBytes();
    if (bytes.isEmpty || bytes.length > 50 * 1024 * 1024) {
      throw Exception('Filtered media must be non-empty and smaller than 50 MB.');
    }
    final userId = db.auth.currentUser!.id;
    final ext = uploadFile.name.contains('.')
        ? uploadFile.name.split('.').last.toLowerCase()
        : (video ? 'mp4' : 'jpg');
    final mime = video
        ? switch (ext) {
            'mov' => 'video/quicktime',
            'webm' => 'video/webm',
            '3gp' => 'video/3gpp',
            _ => 'video/mp4',
          }
        : switch (ext) {
            'png' => 'image/png',
            'webp' => 'image/webp',
            'gif' => 'image/gif',
            'heic' => 'image/heic',
            'heif' => 'image/heif',
            _ => 'image/jpeg',
          };
    final path = '$userId/lens/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await db.storage.from('nexora-media').uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: mime, upsert: false));
    try {
      await db.from('media_assets').insert({
        'owner_user_id': userId,
        'storage_path': path,
        'media_type': video ? 'video' : 'image',
        'mime_type': mime,
        'byte_size': bytes.length,
        'visibility': 'private',
      });
    } catch (_) {
      await db.storage.from('nexora-media').remove([path]);
      rethrow;
    }
    await loadAssets();
    if (mounted && selectedFilter.name != 'Original') {
      final savedOriginalVideo = video && identical(uploadFile, file);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(savedOriginalVideo
              ? 'Browser video uploads keep the original file; Lens video filters are available in the mobile app.'
              : '${selectedFilter.name} filter applied and saved.'),
        ),
      );
    }
  }

  Future<void> _capture() async {
    if (busy || recording || camera == null || !camera!.value.isInitialized) return;
    setState(() { busy = true; error = null; });
    try {
      final file = await camera!.takePicture();
      await _upload(file, video: false);
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> _toggleRecording() async {
    final c = camera;
    if (c == null || busy) return;
    if (!recording) {
      try {
        await c.startVideoRecording();
        if (mounted) setState(() { recording = true; error = null; });
      } catch (e) { if (mounted) setState(() => error = e.toString()); }
      return;
    }
    setState(() { busy = true; });
    try {
      final file = await c.stopVideoRecording();
      if (mounted) setState(() => recording = false);
      await _upload(file, video: true);
    } catch (e) { if (mounted) setState(() { error = e.toString(); recording = false; }); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> _pickGallery() async {
    if (busy) return;
    setState(() { busy = true; error = null; });
    try {
      final file = await picker.pickMedia();
      if (file != null) {
        final extension = file.name.split('.').last.toLowerCase();
        final isVideo = file.mimeType?.startsWith('video/') == true ||
            const {'mp4', 'mov', 'm4v', 'webm', '3gp', 'avi'}.contains(extension);
        await _upload(file, video: isVideo);
      }
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Widget _filteredPreview(Widget child) {
    final matrix = _filters[filterIndex].matrix;
    return matrix == null ? child : ColorFiltered(
      colorFilter: ColorFilter.matrix(matrix), child: child);
  }

  @override
  void dispose() {
    camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = camera;
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('SNAPSHOT', style: TextStyle(
                      color: Colors.white, fontSize: 19,
                      fontWeight: FontWeight.w800, letterSpacing: 3,
                    )),
                  ),
                  IconButton(
                    tooltip: 'Open media library',
                    onPressed: busy || recording ? null : _openLibrary,
                    icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
                  ),
                  IconButton(
                    tooltip: 'Switch camera',
                    onPressed: busy || recording ? null : _switchCamera,
                    icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (c != null && c.value.isInitialized)
                        _filteredPreview(CameraPreview(c))
                      else
                        const ColoredBox(
                          color: Color(0xFF171717),
                          child: Center(
                            child: Icon(Icons.camera_alt_outlined,
                              color: Colors.white54, size: 54),
                          ),
                        ),
                      if (loadingCamera)
                        const Center(child: CircularProgressIndicator()),
                      if (error != null)
                        Align(
                          alignment: Alignment.topCenter,
                          child: Container(
                            margin: const EdgeInsets.all(14),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.black87,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(error!, textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white)),
                          ),
                        ),
                      Positioned(
                        left: 0, right: 0, bottom: 18,
                        child: SizedBox(
                          height: 76,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: _filters.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 10),
                            itemBuilder: (context, index) => GestureDetector(
                              onTap: busy || recording ? null : () => setState(() => filterIndex = index),
                              child: Container(
                                width: 76,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: filterIndex == index ? Colors.white : Colors.black54,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: filterIndex == index ? Colors.white : Colors.white30,
                                  ),
                                ),
                                child: Text(_filters[index].name, style: TextStyle(
                                  color: filterIndex == index ? Colors.black : Colors.white,
                                  fontSize: 12, fontWeight: FontWeight.w700,
                                )),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    tooltip: 'Choose from gallery',
                    onPressed: busy ? null : _pickGallery,
                    icon: const Icon(Icons.image_outlined, color: Colors.white, size: 28),
                  ),
                  GestureDetector(
                    onTap: _capture,
                    child: Container(
                      width: 70, height: 70,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      child: Center(
                        child: Container(
                          width: 54, height: 54,
                          decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _toggleRecording,
                    child: Container(
                      width: 54, height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: recording ? Colors.red : Colors.white24,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Icon(recording ? Icons.stop : Icons.videocam,
                        color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text('Choose a look • Capture • Save to your private library',
                style: TextStyle(color: Colors.white60, fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }

  void _openLibrary() {
    showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xFF151515),
      isScrollControlled: true, builder: (ctx) => SafeArea(child: SizedBox(height: 420,
        child: Column(children: [
          const Padding(padding: EdgeInsets.all(18), child: Text('Your Lens library',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
          Expanded(child: assets.isEmpty
            ? const Center(child: Text('Your saved captures will appear here.',
                style: TextStyle(color: Colors.white70)))
            : ListView.builder(itemCount: assets.length, itemBuilder: (_, i) {
                final a = assets[i];
                return ListTile(
                  leading: Icon(a['media_type'] == 'video' ? Icons.video_file : Icons.image,
                    color: Colors.white),
                  title: Text(a['media_type'] == 'video' ? 'Video' : 'Photo',
                    style: const TextStyle(color: Colors.white)),
                  subtitle: Text(a['created_at'].toString(),
                    style: const TextStyle(color: Colors.white54)),
                );
              })),
        ]))));
  }
}
