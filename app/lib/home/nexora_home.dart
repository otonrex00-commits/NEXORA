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
import 'account_profile_screen.dart';
import 'support_screen.dart';
import 'search_screen.dart';
import 'stream_screen.dart';
import 'my_library_screen.dart';
import 'security_center_screen.dart';
import 'creator_analytics_screen.dart';
import 'profile_privacy_screen.dart';
import 'story_highlights_screen.dart';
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
              tooltip: 'Search',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const NexoraSearchScreen())),
              icon: const Icon(Icons.search),
            ),
            IconButton(
              tooltip: 'Wallet',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const WalletScreen())),
              icon: const Icon(Icons.account_balance_wallet_outlined),
            ),
            FutureBuilder<int>(
              future: _unreadNotificationCount(),
              builder: (context, snapshot) {
                final count = snapshot.data ?? 0;
                return IconButton(
                  tooltip: count > 0 ? '$count unread notifications' : 'Notifications',
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const NotificationScreen())).then((_) { if (mounted) setState(() {}); }),
                  icon: Stack(clipBehavior: Clip.none, children: [
                    const Icon(Icons.notifications_none),
                    if (count > 0) Positioned(right: -5, top: -5, child: Container(
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0xFF8EA2FF), borderRadius: BorderRadius.circular(10)),
                      child: Text(count > 9 ? '9+' : count.toString(),
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 9, color: Colors.black, fontWeight: FontWeight.w800)),
                    )),
                  ]),
                );
              },
            ),

            IconButton(tooltip: 'Profile', onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AccountProfileScreen())), icon: const Icon(Icons.person_outline)),
            const SizedBox(width: 8),
          ],
        ),
        floatingActionButton: desktop ? FloatingActionButton(
          tooltip: 'Create',
          onPressed: _openCreateSheet,
          child: const Icon(Icons.add),
        ) : null,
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
        bottomNavigationBar: desktop ? null : SafeArea(
          top: false,
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.45))),
            ),
            child: Row(children: [
              _mobileItem(0, Icons.home_outlined, 'Home'),
              _mobileItem(5, Icons.explore_outlined, 'Discover'),
              Expanded(child: Center(child: SizedBox(
                width: 52, height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: _openCreateSheet,
                  child: const Icon(Icons.add, size: 28),
                ),
              ))),
              _mobileItem(2, Icons.chat_bubble_outline, 'Inbox'),
              Expanded(child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AccountProfileScreen())),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: const [
                  Icon(Icons.person_outline), SizedBox(height: 3), Text('Profile', style: TextStyle(fontSize: 10)),
                ]),
              )),
            ]),
          ),
        ),
      );
    });
  }

  Widget _mobileItem(int destination, IconData icon, String label) {
    final active = selected == destination;
    return Expanded(child: InkWell(
      onTap: () => setState(() => selected = destination),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: active ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(fontSize: 10, fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: active ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant)),
      ]),
    ));
  }

  Future<int> _unreadNotificationCount() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return 0;
      final rows = await Supabase.instance.client.from('notifications')
        .select('id').eq('recipient_user_id', uid).filter('read_at', 'is', null).limit(50);
      return List<Map<String, dynamic>>.from(rows).length;
    } catch (_) { return 0; }
  }

  Future<void> _openCreateSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Align(alignment: Alignment.centerLeft, child: Text(
            'Create something', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          const SizedBox(height: 12),
          ListTile(leading: const Icon(Icons.article_outlined), title: const Text('Post or story'), onTap: () => Navigator.pop(ctx, 'pulse')),
          ListTile(leading: const Icon(Icons.camera_alt_outlined), title: const Text('Open Lens'), onTap: () => Navigator.pop(ctx, 'lens')),
          ListTile(leading: const Icon(Icons.sports_esports_outlined), title: const Text('Play Arcade'), onTap: () => Navigator.pop(ctx, 'arcade')),
          ListTile(leading: const Icon(Icons.videocam_outlined), title: const Text('Video'), onTap: () => Navigator.pop(ctx, 'stream')),
          ListTile(leading: const Icon(Icons.groups_outlined), title: const Text('Browse circles'), onTap: () => Navigator.pop(ctx, 'discover')),
          ListTile(leading: const Icon(Icons.event_outlined), title: const Text('Event'), onTap: () => Navigator.pop(ctx, 'events')),
        ]),
      )),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'pulse':
        setState(() => selected = 0);
        break;
      case 'stream':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StreamScreen()));
        break;
      case 'lens':
        setState(() => selected = 3);
        break;
      case 'arcade':
        setState(() => selected = 4);
        break;
      case 'discover':
        setState(() => selected = 5);
        break;
      case 'events':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EventsScreen()));
        break;
    }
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
