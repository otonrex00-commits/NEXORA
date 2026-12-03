import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'destination_screen.dart';
import 'wallet_screen.dart';
import 'digital_store_screen.dart';
import 'notification_screen.dart';
import 'identity_screen.dart';
import 'pages_screen.dart';
import 'events_screen.dart';
import 'profile_screen.dart';
import 'support_screen.dart';
import '../theme/theme_settings_screen.dart';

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
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 900;
      final content = SafeArea(
        child: DestinationScreen(key: ValueKey(selected), index: selected),
      );
      return Scaffold(
        appBar: AppBar(
          title: const Text('NEXORA',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2)),
          actions: [
            IconButton(
              tooltip: 'Wallet',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const WalletScreen())),
              icon: const Icon(Icons.account_balance_wallet_outlined),
            ),
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const NotificationScreen())),
              icon: const Icon(Icons.notifications_none),
            ),
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (value) {
                switch (value) {
                  case 'profile':
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const ProfileScreen()));
                    break;
                  case 'identity':
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const IdentityScreen()));
                    break;
                  case 'pages':
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const PagesScreen()));
                    break;
                  case 'events':
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const EventsScreen()));
                    break;
                  case 'control':
                    _openUtility('Control Center',
                        'Account, security, privacy, devices, themes, accessibility, storage and permissions.');
                    break;
                  case 'themes':
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const ThemeSettingsScreen()));
                    break;
                  case 'store':
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const DigitalStoreScreen()));
                    break;
                  case 'support':
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const SupportScreen()));
                    break;
                  case 'signout':
                    Supabase.instance.client.auth.signOut();
                    break;
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'profile', child: Text('My Profile')),
                PopupMenuItem(value: 'identity', child: Text('Identity switcher')),
                PopupMenuItem(value: 'pages', child: Text('Pages')),
                PopupMenuItem(value: 'events', child: Text('Events')),
                PopupMenuItem(value: 'control', child: Text('Control Center')),
                PopupMenuItem(value: 'themes', child: Text('Themes')),
                PopupMenuItem(value: 'store', child: Text('Digital Store')),
                PopupMenuItem(value: 'support', child: Text('Help & Support')),
                PopupMenuItem(value: 'signout', child: Text('Sign out')),
              ],
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: desktop
            ? Row(children: [
                NavigationRail(
                  selectedIndex: selected,
                  onDestinationSelected: (value) =>
                      setState(() => selected = value),
                  labelType: NavigationRailLabelType.all,
                  destinations: sections
                      .map((section) => NavigationRailDestination(
                            icon: Icon(section.$2),
                            selectedIcon: Icon(section.$2),
                            label: Text(section.$1),
                          ))
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ])
            : content,
        bottomNavigationBar: desktop
            ? null
            : NavigationBar(
                selectedIndex: selected,
                onDestinationSelected: (value) =>
                    setState(() => selected = value),
                destinations: sections
                    .map((section) => NavigationDestination(
                          icon: Icon(section.$2),
                          label: section.$1,
                        ))
                    .toList(),
              ),
      );
    });
  }

  void _openUtility(String title, String description) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Scaffold(
              appBar: AppBar(title: Text(title)),
              body: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(description,
                      style: Theme.of(context).textTheme.titleMedium)),
            )));
  }
}
