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
import 'admin_dashboard_screen.dart';

class NexoraHome extends StatefulWidget {
  const NexoraHome({super.key});
  @override
  State<NexoraHome> createState() => _NexoraHomeState();
}

class _NexoraWordmark extends StatelessWidget {
  const _NexoraWordmark();

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: Color(0xFFC9A96E),
          borderRadius: BorderRadius.all(Radius.circular(2)),
        ),
        child: SizedBox(width: 3, height: 30),
      ),
      SizedBox(width: 8),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('NEXORA', style: TextStyle(
            fontSize: 14, height: 1, fontWeight: FontWeight.w900,
            letterSpacing: 2.1, color: Color(0xFFF5F5F5),
          )),
          SizedBox(height: 4),
          Text('CONNECT', style: TextStyle(
            fontSize: 9, height: 1, fontWeight: FontWeight.w800,
            letterSpacing: 2.7, color: Color(0xFFC9A96E),
          )),
        ],
      ),
    ],
  );
}

class _NexoraHomeState extends State<NexoraHome> {
  int selected = 0;
  static const sections = [
    ('Home', Icons.home_outlined),
    ('Shorts', Icons.smart_display_outlined),
    ('Explore', Icons.explore_outlined),
    ('Videos', Icons.play_circle_outline),
    ('Connect', Icons.forum_outlined),
    ('Snapshot', Icons.camera_alt_outlined),
    ('Arcade', Icons.sports_esports_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 900;\n      final compact = constraints.maxWidth < 430;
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
        automaticallyImplyLeading: false,
        titleSpacing: 12,
        toolbarHeight: 64,
        title: Row(
          children: [
            if (compact) ...[
              _headerAction(
                tooltip: 'Search',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const NexoraSearchScreen(),
                )),
                icon: Icons.search,
              ),
              _headerAction(
                tooltip: 'Profile',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const AccountProfileScreen(),
                )),
                icon: Icons.person_outline,
              ),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (value) {
                  switch (value) {
                    case 'downloads':
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()));
                      break;
                    case 'wallet':
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WalletScreen()));
                      break;
                    case 'notifications':
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationScreen()));
                      break;
                    case 'admin':
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NexoraAdminDashboardScreen()));
                      break;
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'downloads', child: Text('Downloads')),
                  const PopupMenuItem(value: 'wallet', child: Text('Wallet')),
                  const PopupMenuItem(value: 'notifications', child: Text('Notifications')),
                  if (Supabase.instance.client.auth.currentUser?.appMetadata['role'] == 'admin')
                    const PopupMenuItem(value: 'admin', child: Text('Admin review')),
                ],
                child: const SizedBox(
                  width: 39,
                  height: 44,
                  child: Icon(Icons.more_horiz),
                ),
              ),
            ] else ...[
              _headerAction(
                tooltip: 'Search',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const NexoraSearchScreen(),
                )),
                icon: Icons.search,
              ),
              _headerAction(
                tooltip: 'Downloads',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const DownloadsScreen(),
                )),
                icon: Icons.download_for_offline_outlined,
              ),
              _headerAction(
                tooltip: 'Wallet',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const WalletScreen(),
                )),
                icon: Icons.account_balance_wallet_outlined,
              ),
              FutureBuilder<int>(
                future: _unreadNotificationCount(),
                builder: (context, snapshot) => _headerAction(
                  tooltip: (snapshot.data ?? 0) > 0
                      ? '${snapshot.data} unread notifications'
                      : 'Notifications',
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const NotificationScreen(),
                  )).then((_) { if (mounted) setState(() {}); }),
                  icon: Icons.notifications_none,
                  badgeCount: snapshot.data ?? 0,
                ),
              ),
              if (Supabase.instance.client.auth.currentUser?.appMetadata['role'] == 'admin')
                _headerAction(
                  tooltip: 'Admin review',
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const NexoraAdminDashboardScreen(),
                  )),
                  icon: Icons.admin_panel_settings_outlined,
                ),
              _headerAction(
                tooltip: 'Profile',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const AccountProfileScreen(),
                )),
                icon: Icons.person_outline,
              ),
            ],
            const Spacer(),
            const _NexoraWordmark(),
          ],
        ),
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
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: Container(
              height: 66,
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

  Widget _headerAction({
    required String tooltip,
    required VoidCallback onPressed,
    required IconData icon,
    int badgeCount = 0,
  }) {
    return SizedBox(
      width: 39,
      height: 44,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        onPressed: onPressed,
        icon: Stack(clipBehavior: Clip.none, children: [
          Icon(icon, size: 21),
          if (badgeCount > 0)
            Positioned(
              right: -7,
              top: -6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFC9A96E),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeCount > 9 ? '9+' : badgeCount.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 9, color: Colors.black, fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ]),
      ),
    );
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
          ListTile(leading: const Icon(Icons.camera_alt_outlined), title: const Text('Open Snapshot'), onTap: () => Navigator.pop(ctx, 'lens')),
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
