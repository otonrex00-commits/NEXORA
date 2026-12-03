import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'destination_screen.dart';
import 'wallet_screen.dart';
import 'notification_screen.dart';
import 'identity_screen.dart';
import 'pages_screen.dart';
import 'events_screen.dart';

class NexoraHome extends StatefulWidget {
  const NexoraHome({super.key});
  @override
  State<NexoraHome> createState() => _NexoraHomeState();
}

class _NexoraHomeState extends State<NexoraHome> {
  int selected = 0;
  static const sections = [
    ('Pulse', Icons.dynamic_feed_outlined),
    ('Stream', Icons.play_circle_outline),
    ('Connect', Icons.forum_outlined),
    ('Lens', Icons.camera_alt_outlined),
    ('Arcade', Icons.sports_esports_outlined),
    ('Discover', Icons.explore_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('NEXORA', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2)),
        actions: [
          IconButton(tooltip: 'Wallet', onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WalletScreen())), icon: const Icon(Icons.account_balance_wallet_outlined)),
          IconButton(tooltip: 'Notifications', onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationScreen())), icon: const Icon(Icons.notifications_none)),
          IconButton(tooltip: 'My identity', onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const IdentityScreen())), icon: const Icon(Icons.account_circle_outlined)),
          IconButton(tooltip: 'Events', onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EventsScreen())), icon: const Icon(Icons.event_outlined)),
          IconButton(tooltip: 'Pages', onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PagesScreen())), icon: const Icon(Icons.flag_outlined)),
          IconButton(tooltip: 'Control Center', onPressed: () => _openUtility('Control Center',
            'Account, security, privacy, devices, themes, accessibility, storage and permissions.'), icon: const Icon(Icons.tune)),
          IconButton(tooltip: 'Sign out', onPressed: () async {
            await Supabase.instance.client.auth.signOut();
          }, icon: const Icon(Icons.logout)),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(child: DestinationScreen(key: ValueKey(selected), index: selected)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (value) => setState(() => selected = value),
        destinations: sections.map((section) => NavigationDestination(
          icon: Icon(section.$2), label: section.$1,
        )).toList(),
      ),
    );
  }

  void _openUtility(String title, String description) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Padding(padding: const EdgeInsets.all(24), child: Text(description,
        style: Theme.of(context).textTheme.titleMedium)),
    )));
  }
}
