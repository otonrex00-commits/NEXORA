import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  bool loading = true;
  String filter = 'all';
  List<Map<String, dynamic>> items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('nexora_offline_video_downloads') ?? [];
    final parsed = <Map<String, dynamic>>[];
    for (final item in raw) {
      try {
        final parts = item.split('|');
        if (parts.length >= 4) {
          parsed.add({'title': parts[0], 'kind': parts[1], 'localPath': parts[2], 'downloadedAt': parts[3]});
        }
      } catch (_) {}
    }
    if (mounted) setState(() { items = parsed; loading = false; });
  }

  Future<void> _remove(int index) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('nexora_offline_video_downloads') ?? [];
    if (index < raw.length) raw.removeAt(index);
    await prefs.setStringList('nexora_offline_video_downloads', raw);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible = items.where((item) => filter == 'all' || item['kind'] == filter).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('All')),
                    ButtonSegment(value: 'short', label: Text('Shorts')),
                    ButtonSegment(value: 'full', label: Text('Videos')),
                  ],
                  selected: {filter},
                  onSelectionChanged: (value) => setState(() => filter = value.first),
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.download_for_offline_outlined, size: 56),
                              const SizedBox(height: 16),
                              const Text('Your downloads will appear here',
                                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 8),
                              Text(
                                'Shorts and full videos you download for offline viewing will be organised here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final item = visible[index];
                          return Card(
                            child: ListTile(
                              leading: Icon(item['kind'] == 'short' ? Icons.smart_display_outlined : Icons.play_circle_outline),
                              title: Text(item['title'].toString()),
                              subtitle: Text(item['kind'] == 'short' ? 'Short · Offline' : 'Full video · Offline'),
                              trailing: IconButton(
                                tooltip: 'Remove from downloads',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _remove(items.indexOf(item)),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ]),
    );
  }
}
