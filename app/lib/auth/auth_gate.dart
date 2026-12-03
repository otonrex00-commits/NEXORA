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
    final auth = Supabase.instance.client.auth;
    final db = Supabase.instance.client;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = auth.currentUser;
        if (user == null) return const PhoneAuthScreen();

        // Check suspension before administrator routing so a restricted
        // administrator cannot bypass the account lockout screen.
        return FutureBuilder<List<Map<String, dynamic>>>(
          future: db.from('user_restrictions')
            .select('id,reason,starts_at,ends_at')
            .eq('user_id', user.id)
            .eq('restriction_type', 'suspended')
            .isFilter('revoked_at', null),
          builder: (context, restrictions) {
            if (restrictions.connectionState != ConnectionState.done) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (restrictions.hasError) {
              return const _AuthErrorScreen(
                message: 'Unable to verify account status. Access is paused until verification succeeds.',
              );
            }

            final now = DateTime.now().toUtc();
            final active = restrictions.data?.where((r) {
              final start = DateTime.tryParse(r['starts_at'].toString());
              final end = r['ends_at'] == null
                  ? null
                  : DateTime.tryParse(r['ends_at'].toString());
              return start != null &&
                  !start.isAfter(now) &&
                  (end == null || end.isAfter(now));
            }).toList() ?? [];

            if (active.isNotEmpty) {
              return SuspendedAccountScreen(
                restrictionId: active.first['id'].toString(),
                reason: active.first['reason'].toString(),
              );
            }

            return FutureBuilder<Map<String, dynamic>?>(
              future: db.from('platform_admins')
                .select('role,is_active')
                .eq('user_id', user.id)
                .maybeSingle(),
              builder: (context, admin) {
                if (admin.connectionState != ConnectionState.done) {
                  return const Scaffold(body: Center(child: CircularProgressIndicator()));
                }
                if (admin.hasError) {
                  return const _AuthErrorScreen(
                    message: 'Unable to verify account permissions. Please try again.',
                  );
                }
                if (admin.data?['is_active'] == true) {
                  return const AdminDashboardScreen();
                }

                return FutureBuilder<Map<String, dynamic>?>(
                  future: db.from('profiles')
                    .select('username,display_name')
                    .eq('id', user.id)
                    .maybeSingle(),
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

class SuspendedAccountScreen extends StatefulWidget {
  const SuspendedAccountScreen({
    super.key,
    required this.restrictionId,
    required this.reason,
  });

  final String restrictionId;
  final String reason;

  @override
  State<SuspendedAccountScreen> createState() => _SuspendedAccountScreenState();
}

class _SuspendedAccountScreenState extends State<SuspendedAccountScreen> {
  final explanation = TextEditingController();
  bool submitting = false;
  String? message;
  bool submitted = false;

  @override
  void dispose() {
    explanation.dispose();
    super.dispose();
  }

  Future<void> submitAppeal() async {
    final text = explanation.text.trim();
    if (text.length < 10) {
      setState(() => message = 'Please explain your appeal in at least 10 characters.');
      return;
    }
    setState(() { submitting = true; message = null; });
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Your session has expired. Sign in again.');
      await Supabase.instance.client.from('restriction_appeals').insert({
        'user_id': user.id,
        'restriction_id': widget.restrictionId,
        'explanation': text,
      });
      if (mounted) {
        setState(() {
          submitted = true;
          message = 'Your appeal has been submitted for moderator review.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          message = 'An appeal may already exist for this restriction. Contact NEXORA Support if you need further help.';
        });
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460),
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
          Text('Reason: ${widget.reason}', textAlign: TextAlign.center),
          const SizedBox(height: 24),
          TextField(
            controller: explanation,
            minLines: 4,
            maxLines: 7,
            maxLength: 3000,
            enabled: !submitted,
            decoration: const InputDecoration(
              labelText: 'Appeal this restriction',
              hintText: 'Explain why you believe this restriction should be reviewed.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: submitting || submitted ? null : submitAppeal,
            child: Text(submitting ? 'Submitting...' : submitted ? 'Appeal submitted' : 'Submit appeal'),
          )),
          if (message != null) Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(message!, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => Supabase.instance.client.auth.signOut(),
            child: const Text('Sign out'),
          ),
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
        OutlinedButton(
          onPressed: () => Supabase.instance.client.auth.signOut(),
          child: const Text('Sign out'),
        ),
      ]))),
  );
}
