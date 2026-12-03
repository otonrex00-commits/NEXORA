import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'phone_auth_screen.dart';
import 'profile_setup_screen.dart';
import '../home/nexora_home.dart';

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
  }
}
