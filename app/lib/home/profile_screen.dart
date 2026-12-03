import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final username = TextEditingController();
  final displayName = TextEditingController();
  final bio = TextEditingController();
  bool loading = true;
  bool saving = false;
  String? error;

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { username.dispose(); displayName.dispose(); bio.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final id = Supabase.instance.client.auth.currentUser!.id;
      final data = await Supabase.instance.client.from('profiles')
        .select('username,display_name,bio').eq('id', id).single();
      username.text = (data['username'] ?? '').toString();
      displayName.text = (data['display_name'] ?? '').toString();
      bio.text = (data['bio'] ?? '').toString();
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> save() async {
    final handle = username.text.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    final name = displayName.text.trim();
    if (!RegExp(r'^[a-z0-9_.]{3,30}$').hasMatch(handle)) {
      setState(() => error = 'Username must be 3–30 letters, numbers, dots or underscores.');
      return;
    }
    if (name.length < 2 || name.length > 60 || bio.text.length > 160) {
      setState(() => error = 'Check your display name and keep your bio under 160 characters.');
      return;
    }
    setState(() { saving = true; error = null; });
    try {
      await Supabase.instance.client.from('profiles').update({
        'username': handle, 'display_name': name, 'bio': bio.text.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', Supabase.instance.client.auth.currentUser!.id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated.')));
    } on PostgrestException catch (e) {
      if (mounted) setState(() => error = e.code == '23505' ? 'That username is already in use.' : e.message);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Profile')),
    body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(20), children: [
      const CircleAvatar(radius: 38, child: Icon(Icons.person_outline, size: 38)),
      const SizedBox(height: 20),
      TextField(controller: displayName, decoration: const InputDecoration(labelText: 'Display name', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: username, decoration: const InputDecoration(labelText: 'Username', prefixText: '@', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: bio, minLines: 3, maxLines: 4, maxLength: 160,
        decoration: const InputDecoration(labelText: 'Bio', border: OutlineInputBorder())),
      const SizedBox(height: 14),
      FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving...' : 'Save profile')),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
    ]),
  );
}
