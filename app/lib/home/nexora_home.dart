import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'account_profile_screen.dart';
import 'arcade_screen.dart';
import 'admin_dashboard_screen.dart';
import 'destination_screen.dart';
import 'downloads_screen.dart';
import 'lens_screen.dart';
import 'notification_screen.dart';
import 'search_screen.dart';
import 'stream_screen.dart';
import 'events_screen.dart';
import 'shorts_screen.dart';
import 'wallet_screen.dart';
import '../services/online_presence_service.dart';
import '../services/video_upload_status.dart';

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
            letterSpacing: 2.1, color: Color(0xFFE5D3AC),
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

  @override
  void initState() {
    super.initState();
    unawaited(OnlinePresenceService.instance.start());
  }

  @override
  void dispose() {
    unawaited(OnlinePresenceService.instance.stop());
    super.dispose();
  }
  static const sections = [
    ('Home', Icons.home_outlined),
    ('Shorts', Icons.smart_display_outlined),
    ('Explore', Icons.explore_outlined),
    ('Connect', Icons.forum_outlined),
    ('Snapshot', Icons.camera_alt_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 900;
      final compact = constraints.maxWidth < 430;
      final content = SafeArea(
        child: IndexedStack(
          index: selected,
          children: const [
            DestinationScreen(key: ValueKey('home'), index: 0),
            ShortsScreen(key: ValueKey('shorts')),
            DestinationScreen(key: ValueKey('explore'), index: 5),
            DestinationScreen(key: ValueKey('connect'), index: 2),
            LensScreen(key: ValueKey('lens')),
          ],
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
        floatingActionButton: desktop ? FloatingActionButton.extended(
          tooltip: 'Create',
          onPressed: _openCreateSheet,
          backgroundColor: const Color(0xFFC9A96E),
          foregroundColor: const Color(0xFF080808),
          icon: const Icon(Icons.add, size: 24),
          label: const Text('CREATE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1)),
        ) : null,
        body: desktop
            ? Row(children: [
                NavigationRail(
                  backgroundColor: const Color(0xFF080808),
                  minWidth: 92,
                  groupAlignment: -0.82,
                  useIndicator: true,
                  indicatorColor: const Color(0xFF3A2F1D),
                  selectedIconTheme: const IconThemeData(color: Color(0xFFE5D3AC), size: 25),
                  unselectedIconTheme: const IconThemeData(color: Color(0xFF777777), size: 23),
                  selectedLabelTextStyle: const TextStyle(color: Color(0xFFE5D3AC), fontSize: 12, fontWeight: FontWeight.w800),
                  unselectedLabelTextStyle: const TextStyle(color: Color(0xFF929292), fontSize: 11, fontWeight: FontWeight.w600),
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
        bottomNavigationBar: ValueListenableBuilder<Map<String, dynamic>?>(
          valueListenable: nexoraActiveVideoUpload,
          builder: (context, upload, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (upload != null)
                Material(
                  color: const Color(0xFF171717),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(children: [
                      const Icon(Icons.cloud_upload_outlined, color: Color(0xFFC9A96E), size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(children: [
                            Expanded(child: Text(
                              (upload['fileName'] ?? 'Video upload').toString(),
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                            )),
                            Text('${((upload['progress'] as num?)?.toDouble() ?? 0).round()}%',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 5),
                          LinearProgressIndicator(value: ((upload['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0).toDouble()),
                          const SizedBox(height: 3),
                          Text((upload['stage'] ?? 'Uploading').toString(),
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: Color(0xFFA1A1AA))),
                        ],
                      )),
                      IconButton(
                        tooltip: 'Dismiss upload status',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => nexoraActiveVideoUpload.value = null,
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ]),
                  ),
                ),
              if (!desktop) SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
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
                _mobileItem(3, Icons.chat_bubble_outline, 'Connect'),
                _mobileItem(4, Icons.camera_alt_outlined, 'Snapshot'),
              ]),
            ),
          ),
        ),
            ],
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: TextStyle(
              fontSize: 9, fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? const Color(0xFFC9A96E) : const Color(0xFFA1A1AA),
            )),
          ),
        ),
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
          ListTile(leading: const Icon(Icons.smart_display_outlined), title: const Text('Create Short'), onTap: () => Navigator.pop(ctx, 'short')),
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
      case 'short':
        final createShort = nexoraCreateShortAction;
        if (createShort != null) await createShort();
        break;
      case 'pulse':
        setState(() => selected = 0);
        break;
      case 'stream':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StreamScreen()));
        break;
      case 'lens':
        setState(() => selected = 4);
        break;
      case 'arcade':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ArcadeScreen()));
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
