import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SecurityCenterScreen extends StatefulWidget {
  const SecurityCenterScreen({super.key});
  @override
  State<SecurityCenterScreen> createState() => _SecurityCenterScreenState();
}

class _SecurityCenterScreenState extends State<SecurityCenterScreen> {
  final db = Supabase.instance.client;
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  List<Map<String, dynamic>> devices = [];
  bool loading = true;
  bool savingPassword = false;
  String? error;
  String? message;

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { password.dispose(); confirmPassword.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final rows = await db.from('user_devices')
        .select('id,device_label,platform,last_seen_at,created_at,revoked_at')
        .eq('user_id', db.auth.currentUser!.id)
        .order('last_seen_at', ascending: false).limit(30);
      devices = List<Map<String, dynamic>>.from(rows);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> revokeDevice(String id) async {
    try {
      await db.from('user_devices').update({'revoked_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id).eq('user_id', db.auth.currentUser!.id);
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
  }

  Future<void> updatePassword() async {
    if (password.text.length < 8 || password.text != confirmPassword.text) {
      setState(() => error = 'Use at least 8 characters and make sure both passwords match.');
      return;
    }
    setState(() { savingPassword = true; error = null; message = null; });
    try {
      await db.auth.updateUser(UserAttributes(password: password.text));
      password.clear();
      confirmPassword.clear();
      if (mounted) setState(() => message = 'Password updated successfully.');
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => savingPassword = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Security Center')),
    body: loading ? const Center(child: CircularProgressIndicator()) : ListView(
      padding: const EdgeInsets.all(20), children: [
        const Text('Account security', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Keep your account protected and review devices registered for NEXORA notifications.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 24),
        const Text('Change password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        NexoraInputField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'New password', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        NexoraInputField(controller: confirmPassword, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm new password', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        FilledButton(onPressed: savingPassword ? null : updatePassword,
          child: Text(savingPassword ? 'Updating...' : 'Update password')),
        if (message != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(message!, style: const TextStyle(color: Colors.green))),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 28),
        const Text('Registered devices', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Removing a device record revokes its NEXORA notification registration. It does not remotely sign that device out of its authentication session.',
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        if (devices.isEmpty) const Text('No registered devices found.'),
        ...devices.map((device) {
          final revoked = device['revoked_at'] != null;
          return Card(child: ListTile(
            leading: const Icon(Icons.devices_outlined),
            title: Text((device['device_label'] ?? 'Device').toString()),
            subtitle: Text('${device['platform'] ?? 'Unknown platform'} · Last seen ${_date(device['last_seen_at'])}'),
            trailing: revoked ? const Text('Revoked') : IconButton(
              tooltip: 'Revoke notification registration',
              onPressed: () => revokeDevice(device['id'].toString()),
              icon: const Icon(Icons.block_outlined)),
          ));
        }),
      ],
    ),
  );

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return 'unknown';
    final d = date.toLocal();
    return '${d.day}/${d.month}/${d.year}';
  }
}
