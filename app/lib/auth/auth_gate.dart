import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'phone_auth_screen.dart';
import '../home/nexora_home.dart';

class NexoraAuthGate extends StatelessWidget {
  const NexoraAuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (Supabase.instance.client.auth.currentSession == null) {
          return const PhoneAuthScreen();
        }
        return const NexoraHome();
      },
    );
  }
}
