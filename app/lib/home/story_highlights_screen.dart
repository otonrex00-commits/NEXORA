import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StoryHighlightsScreen extends StatefulWidget {
  const StoryHighlightsScreen({super.key});
  @override
  State<StoryHighlightsScreen> createState() => _StoryHighlightsScreenState();
}

class _StoryHighlightsScreenState extends State<StoryHighlightsScreen> {
  final db = Supabase.instance.client;
  bool loading = true, busy = false;
  String? error;
  List<Map<String, dynamic>> highlights = [], stories = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final uid = db.auth.currentUser!.id;
      final result = await Future.wait([
        db.from('story_highlights').select('id,title,cover_path,created_at')
          .eq('owner_user_id', uid).order('created_at', ascending: false),
        db.from('stories').select('id,media_path,caption,created_at,expires_at')
          .eq('author_user_id', uid).order('created_at', ascending: false).limit(100),
      ]);
      highlights = List<Map<String, dynamic>>.from(result[0]);
      stories = List<Map<String, dynamic>>.from(result[1]);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> createHighlight() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('New Story Highlight'),
      content: NexoraInputField(controller: controller, maxLength: 32, autofocus: true,
        decoration: const InputDecoration(hintText: 'e.g. Travel, Moments, Work')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Create')),
      ],
    ));
    controller.dispose();
    if (title == null || title.isEmpty) return;
    try {
      await db.from('story_highlights').insert({
        'owner_user_id': db.auth.currentUser!.id, 'title': title,
      });
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> addStory(Map<String, dynamic> highlight) async {
    if (stories.isEmpty) {
      setState(() => error = 'You have no saved story media available to add.');
      return;
    }
    final selected = <String>{};
    final chosen = await showDialog<List<String>>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: Text('Add to ${highlight['title']}'),
        content: SizedBox(width: 420, height: 360, child: ListView(children: stories.map((story) {
          final id = story['id'].toString();
          final expired = DateTime.tryParse(story['expires_at'].toString())?.isBefore(DateTime.now()) ?? false;
          return CheckboxListTile(value: selected.contains(id),
            title: Text((story['caption'] ?? 'Story').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(expired ? 'Expired story' : 'Active story'),
            onChanged: (v) => refresh(() {
              if (v == true) {
                selected.add(id);
              } else {
                selected.remove(id);
              }
            }));
        }).toList())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: selected.isEmpty ? null : () => Navigator.pop(ctx, selected.toList()),
            child: Text('Add ${selected.length}')),
        ],
      ),
    ));
    if (chosen == null || chosen.isEmpty) return;
    setState(() { busy = true; error = null; });
    try {
      final source = stories.where((s) => chosen.contains(s['id'].toString())).toList();
      final current = await db.from('story_highlight_items').select('sort_order')
        .eq('highlight_id', highlight['id']);
      var order = List<Map<String, dynamic>>.from(current).length;
      for (final story in source) {
        await db.from('story_highlight_items').insert({
          'highlight_id': highlight['id'], 'owner_user_id': db.auth.currentUser!.id,
          'media_path': story['media_path'], 'caption': story['caption'] ?? '',
          'sort_order': order++,
        });
      }
      await db.from('story_highlights').update({'cover_path': source.first['media_path'],
        'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('id', highlight['id']);
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> deleteHighlight(String id) async {
    try { await db.from('story_highlights').delete().eq('id', id); await load(); }
    catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Story Highlights'), actions: [
      IconButton(tooltip: 'Create highlight', onPressed: createHighlight, icon: const Icon(Icons.add)),
    ]),
    body: loading ? const Center(child: CircularProgressIndicator()) :
      RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Keep your favourite stories on your profile, even after the 24-hour story expires.',
          style: TextStyle(fontSize: 14)),
        const SizedBox(height: 16),
        if (highlights.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: Text('No highlights yet. Create one to get started.'))),
        ...highlights.map((item) => Card(child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.auto_awesome_outlined)),
          title: Text(item['title'].toString()),
          subtitle: const Text('Story collection'),
          trailing: PopupMenuButton<String>(onSelected: (v) {
            if (v == 'add') addStory(item);
            if (v == 'delete') deleteHighlight(item['id'].toString());
          }, itemBuilder: (_) => const [
            PopupMenuItem(value: 'add', child: Text('Add stories')),
            PopupMenuItem(value: 'delete', child: Text('Delete highlight')),
          ]),
        ))),
        if (busy) const LinearProgressIndicator(),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ])),
  );
}
