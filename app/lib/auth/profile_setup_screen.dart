import 'package:material_ui/material_ui.dart';
import '../home/nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../home/nexora_home.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});
  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final username = TextEditingController();
  final displayName = TextEditingController();
  bool saving = false;
  String? error;

  @override
  void dispose() { username.dispose(); displayName.dispose(); super.dispose(); }

  Future<void> save() async {
    final handle = username.text.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    final name = displayName.text.trim();
    if (!RegExp(r'^[a-z0-9_.]{3,30}$').hasMatch(handle)) {
      setState(() => error = 'Use 3–30 characters: letters, numbers, dots or underscores.');
      return;
    }
    if (name.length < 2 || name.length > 60) {
      setState(() => error = 'Display name must be 2–60 characters.');
      return;
    }
    setState(() { saving = true; error = null; });
    try {
      final user = Supabase.instance.client.auth.currentUser!;
      await Supabase.instance.client.from('profiles').upsert({
        'id': user.id, 'username': handle, 'display_name': name,
      });
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const NexoraHome()));
    } on PostgrestException catch (e) {
      setState(() => error = e.code == '23505' ? 'That username is already in use.' : e.message);
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24), child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Set up your profile', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Choose a public username so people can find and message you.'),
          const SizedBox(height: 24),
          NexoraInputField(controller: displayName, textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Display name', border: OutlineInputBorder())),
          const SizedBox(height: 14),
          NexoraInputField(controller: username, autocorrect: false,
            decoration: const InputDecoration(labelText: 'Username', prefixText: '@',
              helperText: '3–30 letters, numbers, dots or underscores', border: OutlineInputBorder())),
          const SizedBox(height: 20),
          FilledButton(onPressed: saving ? null : save,
            child: Text(saving ? 'Saving...' : 'Continue')),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 14),
            child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
        ]),
      ),
    ))),
  );
}
