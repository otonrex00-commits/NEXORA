import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PagesScreen extends StatefulWidget {
  const PagesScreen({super.key});
  @override
  State<PagesScreen> createState() => _PagesScreenState();
}

class _PagesScreenState extends State<PagesScreen> {
  final name = TextEditingController();
  final description = TextEditingController();
  String type = 'business';
  String visibility = 'public';
  bool loading = true;
  bool creating = false;
  String? error;
  List<Map<String, dynamic>> pages = [];
  static const types = ['business','creator','community','public_figure','custom'];

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { name.dispose(); description.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final data = await Supabase.instance.client.from('pages')
        .select('id,page_type,name,description,visibility,created_at')
        .eq('owner_user_id', Supabase.instance.client.auth.currentUser!.id)
        .order('created_at', ascending: false);
      pages = List<Map<String, dynamic>>.from(data);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> createPage() async {
    final pageName = name.text.trim();
    if (pageName.length < 2) { setState(() => error = 'Page name must be at least 2 characters.'); return; }
    setState(() { creating = true; error = null; });
    try {
      await Supabase.instance.client.from('pages').insert({
        'owner_user_id': Supabase.instance.client.auth.currentUser!.id,
        'page_type': type, 'name': pageName, 'description': description.text.trim(),
        'visibility': visibility,
      });
      name.clear(); description.clear();
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() { creating = false; }); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pages')),
    body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Create and manage separate public identities.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
      const SizedBox(height: 18),
      const Text('Your Pages', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      if (loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
      if (!loading && pages.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('You have not created a Page yet.')),
      ...pages.map((page) => Card(child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.flag_outlined)),
        title: Text(page['name'].toString()),
        subtitle: Text('${page['page_type']} · ${page['visibility']}'),
      ))),
      const Divider(height: 32),
      const Text('Create a Page', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      NexoraInputField(controller: name, decoration: const InputDecoration(labelText: 'Page name', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: type, decoration: const InputDecoration(labelText: 'Page type', border: OutlineInputBorder()),
        items: types.map((value) => DropdownMenuItem(value: value, child: Text(value.replaceAll('_', ' ')))).toList(),
        onChanged: (value) => setState(() => type = value ?? 'business')),
      const SizedBox(height: 12),
      NexoraInputField(controller: description, minLines: 2, maxLines: 4,
        decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: visibility, decoration: const InputDecoration(labelText: 'Visibility', border: OutlineInputBorder()),
        items: const [DropdownMenuItem(value: 'public', child: Text('Public')), DropdownMenuItem(value: 'private', child: Text('Private'))],
        onChanged: (value) => setState(() => visibility = value ?? 'public')),
      const SizedBox(height: 14),
      FilledButton(onPressed: creating ? null : createPage, child: Text(creating ? 'Creating...' : 'Create Page')),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
    ])),
  );
}
