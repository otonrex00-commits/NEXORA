import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'destination_screen.dart';

class GroupConversationScreen extends StatefulWidget {
  const GroupConversationScreen({super.key});
  @override
  State<GroupConversationScreen> createState() => _GroupConversationScreenState();
}

class _GroupConversationScreenState extends State<GroupConversationScreen> {
  final db = Supabase.instance.client;
  final title = TextEditingController();
  final usernames = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() { title.dispose(); usernames.dispose(); super.dispose(); }

  Future<void> create() async {
    final groupTitle = title.text.trim();
    final handles = usernames.text.split(',').map((s) => s.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase())
      .where((s) => s.isNotEmpty).toSet().toList();
    if (groupTitle.length < 2 || handles.isEmpty) {
      setState(() => error = 'Enter a group name and at least one other username.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      final me = db.auth.currentUser!.id;
      final ids = <String>[me];
      for (final handle in handles) {
        final profile = await db.from('profiles').select('id').eq('username', handle).maybeSingle();
        if (profile == null) throw Exception('No NEXORA user found for @$handle.');
        final id = profile['id'].toString();
        if (id == me) throw Exception('You do not need to add your own username.');
        if (!ids.contains(id)) ids.add(id);
      }
      final conversation = await db.from('conversations').insert({
        'conversation_type': 'group', 'title': groupTitle, 'created_by': me,
      }).select('id').single();
      await db.from('conversation_members').insert([
        {'conversation_id': conversation['id'], 'user_id': me, 'member_role': 'owner'},
        ...ids.skip(1).map((id) => {'conversation_id': conversation['id'], 'user_id': id, 'member_role': 'member'}),
      ]);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) =>
        ConversationScreen(conversationId: conversation['id'].toString(), title: groupTitle)));
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Create group conversation')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Bring people into one conversation.', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 18),
      NexoraInputField(controller: title, decoration: const InputDecoration(labelText: 'Group name', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      NexoraInputField(controller: usernames, minLines: 2, maxLines: 4,
        decoration: const InputDecoration(labelText: 'Usernames, separated by commas', hintText: '@alex, @sam', border: OutlineInputBorder())),
      const SizedBox(height: 8),
      const Text('Every person must already have a NEXORA account.'),
      const SizedBox(height: 16),
      FilledButton(onPressed: busy ? null : create, child: Text(busy ? 'Creating group...' : 'Create group')),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12),
        child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
    ]),
  );
}
