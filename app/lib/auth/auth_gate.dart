import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'phone_auth_screen.dart';
import 'profile_setup_screen.dart';
import '../home/nexora_home.dart';
import '../admin/admin_screen.dart';

class NexoraAuthGate extends StatelessWidget {
  const NexoraAuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = Supabase.instance.client.auth.currentUser;
        if (user == null) return const PhoneAuthScreen();
        return FutureBuilder<Map<String, dynamic>?>(
          future: Supabase.instance.client.from('platform_admins')
            .select('role,is_active').eq('user_id', user.id).maybeSingle(),
          builder: (context, admin) {
            if (admin.connectionState != ConnectionState.done) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (admin.hasError) {
              return _AuthErrorScreen(message: 'Unable to verify account permissions. Please try again.');
            }
            if (admin.data?['is_active'] == true) {
              return const AdminDashboardScreen();
            }
            return FutureBuilder<List<Map<String, dynamic>>>(
              future: Supabase.instance.client.from('user_restrictions')
                .select('id,reason,starts_at,ends_at')
                .eq('user_id', user.id).eq('restriction_type', 'suspended')
                .isFilter('revoked_at', null),
              builder: (context, restrictions) {
                if (restrictions.connectionState != ConnectionState.done) {
                  return const Scaffold(body: Center(child: CircularProgressIndicator()));
                }
                if (restrictions.hasError) {
                  return _AuthErrorScreen(message: 'Unable to verify account status. Please try again.');
                }
                final now = DateTime.now().toUtc();
                final active = restrictions.data?.where((r) {
                  final start = DateTime.tryParse(r['starts_at'].toString());
                  final end = r['ends_at'] == null ? null : DateTime.tryParse(r['ends_at'].toString());
                  return start != null && !start.isAfter(now) && (end == null || end.isAfter(now));
                }).toList() ?? [];
                if (active.isNotEmpty) {
                  return SuspendedAccountScreen(reason: active.first['reason'].toString());
                }
                return FutureBuilder<Map<String, dynamic>?>(
                  future: Supabase.instance.client.from('profiles')
                    .select('username,display_name').eq('id', user.id).maybeSingle(),
                  builder: (context, profile) {
                    if (profile.connectionState != ConnectionState.done) {
                      return const Scaffold(body: Center(child: CircularProgressIndicator()));
                    }
                    if (profile.hasError || profile.data?['username'] == null ||
                        (profile.data?['display_name'] ?? '').toString().isEmpty) {
                      return const ProfileSetupScreen();
                    }
                    return const NexoraHome();
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class SuspendedAccountScreen extends StatelessWidget {
  const SuspendedAccountScreen({super.key, required this.reason});
  final String reason;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline, size: 52),
          const SizedBox(height: 18),
          Text('Account temporarily restricted',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center),
          const SizedBox(height: 10),
          const Text('Some account actions are unavailable while this restriction is active.',
            textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text('Reason: $reason', textAlign: TextAlign.center),
          const SizedBox(height: 22),
          OutlinedButton(onPressed: () => Supabase.instance.client.auth.signOut(),
            child: const Text('Sign out')),
        ]),
      ),
    ))),
  );
}

class _AuthErrorScreen extends StatelessWidget {
  const _AuthErrorScreen({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: Padding(padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: () => Supabase.instance.client.auth.signOut(),
          child: const Text('Sign out')),
      ]))),
  );
}
