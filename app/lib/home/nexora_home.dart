import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'destination_screen.dart';
import 'wallet_screen.dart';
import 'notification_screen.dart';
import 'events_screen.dart';
import 'account_profile_screen.dart';
import 'search_screen.dart';
import 'stream_screen.dart';
import 'shorts_screen.dart';
import 'downloads_screen.dart';
import 'creator_verification_admin_screen.dart';

class NexoraHome extends StatefulWidget {
  const NexoraHome({super.key});
  @override
  State<NexoraHome> createState() => _NexoraHomeState();
}

class _NexoraHomeState extends State<NexoraHome> {
  int selected = 0;
  static const sections = [
    ('Home', Icons.home_outlined),
    ('Shorts', Icons.smart_display_outlined),
    ('Explore', Icons.explore_outlined),
    ('Videos', Icons.play_circle_outline),
    ('Connect', Icons.forum_outlined),
    ('Lens', Icons.camera_alt_outlined),
    ('Arcade', Icons.sports_esports_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 900;
      final content = SafeArea(
        child: selected == 1
            ? const ShortsScreen(key: ValueKey('shorts'))
            : DestinationScreen(
                key: ValueKey(selected),
                index: selected == 0 ? 0 : selected == 2 ? 5 : selected == 3 ? 1 : selected == 4 ? 2 : selected == 5 ? 3 : 4,
              ),
      );
      return Scaffold(
        appBar: AppBar(
          title: const Text('Nexora Connect',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.35)),
          actions: [
            IconButton(
              tooltip: 'Search',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const NexoraSearchScreen())),
              icon: const Icon(Icons.search),
            ),
            IconButton(
              tooltip: 'Downloads',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const DownloadsScreen())),
              icon: const Icon(Icons.download_for_offline_outlined),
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

            if (Supabase.instance.client.auth.currentUser?.appMetadata['role'] == 'admin')
              IconButton(
                tooltip: 'Admin review',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const CreatorVerificationAdminScreen(),
                )),
                icon: const Icon(Icons.admin_panel_settings_outlined),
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: const Color(0xFF171717),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFF252525)),
                boxShadow: const [
                  BoxShadow(color: Color(0x55000000), blurRadius: 24, offset: Offset(0, 8)),
                ],
              ),
              child: Row(children: [
                _mobileItem(0, Icons.home_outlined, 'Home'),
                _mobileItem(1, Icons.smart_display_outlined, 'Shorts'),
                _mobileItem(2, Icons.explore_outlined, 'Explore'),
                Expanded(child: Center(child: SizedBox(
                  width: 48, height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: const Color(0xFFC9A96E),
                      foregroundColor: const Color(0xFF080808),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    onPressed: _openCreateSheet,
                    child: const Icon(Icons.add, size: 26),
                  ),
                ))),
                _mobileItem(4, Icons.chat_bubble_outline, 'Connect'),
                _mobileItem(3, Icons.play_circle_outline, 'Videos'),
                Expanded(child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AccountProfileScreen())),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: const [
                    Icon(Icons.person_outline), SizedBox(height: 3), Text('Profile', style: TextStyle(fontSize: 10)),
                  ]),
                )),
              ]),
            ),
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
        Icon(icon, color: active ? const Color(0xFFC9A96E) : const Color(0xFF71717A)),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(fontSize: 9, fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: active ? const Color(0xFFC9A96E) : const Color(0xFFA1A1AA))),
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
        setState(() => selected = 5);
        break;
      case 'arcade':
        setState(() => selected = 6);
        break;
      case 'discover':
        setState(() => selected = 2);
        break;
      case 'events':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EventsScreen()));
        break;
    }
  }

}
