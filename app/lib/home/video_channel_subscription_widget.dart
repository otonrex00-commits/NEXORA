import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class VideoChannelSubscriptionWidget extends StatefulWidget {
  const VideoChannelSubscriptionWidget({super.key, required this.channelId});
  final String channelId;

  @override
  State<VideoChannelSubscriptionWidget> createState() => _VideoChannelSubscriptionWidgetState();
}

class _VideoChannelSubscriptionWidgetState extends State<VideoChannelSubscriptionWidget> {
  final db = Supabase.instance.client;
  bool subscribed = false;
  bool notifications = true;
  bool loading = true;
  bool busy = false;
  int count = 0;

  @override
  void initState() { super.initState(); load(); }

  @override
  void didUpdateWidget(covariant VideoChannelSubscriptionWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.channelId != widget.channelId) load();
  }

  Future<void> load() async {
    try {
      final uid = db.auth.currentUser!.id;
      final results = await Future.wait([
        db.from('video_channel_subscriptions')
          .select('subscriber_user_id,notifications_enabled')
          .eq('channel_id', widget.channelId)
          .eq('subscriber_user_id', uid)
          .maybeSingle(),
        db.from('video_channel_subscriber_counts')
          .select('subscriber_count')
          .eq('channel_id', widget.channelId)
          .maybeSingle(),
      ]);
      final own = results[0] as Map<String, dynamic>?;
      final countRow = results[1] as Map<String, dynamic>?;
      if (mounted) setState(() {
        count = (countRow?['subscriber_count'] as num?)?.toInt() ?? 0;
        subscribed = own != null;
        notifications = own?['notifications_enabled'] as bool? ?? true;
        loading = false;
      });
    } catch (_) { if (mounted) setState(() => loading = false); }
  }

  Future<void> toggle() async {
    if (busy || loading) return;
    final uid = db.auth.currentUser?.id;
    if (uid == null) return;
    final before = subscribed;
    setState(() { subscribed = !before; count = (count + (before ? -1 : 1)).clamp(0, 1 << 30).toInt(); busy = true; });
    try {
      if (before) {
        await db.from('video_channel_subscriptions').delete()
          .eq('channel_id', widget.channelId).eq('subscriber_user_id', uid);
      } else {
        await db.from('video_channel_subscriptions').insert({
          'channel_id': widget.channelId,
          'subscriber_user_id': uid,
        });
      }
      await load();
    } catch (e) {
      if (mounted) {
        setState(() { subscribed = before; count = (count + (before ? 1 : -1)).clamp(0, 1 << 30); });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Subscription could not be updated: $e')));
      }
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> toggleNotifications() async {
    if (!subscribed || busy) return;
    final next = !notifications;
    setState(() => notifications = next);
    try {
      await db.from('video_channel_subscriptions').update({'notifications_enabled': next})
        .eq('channel_id', widget.channelId).eq('subscriber_user_id', db.auth.currentUser!.id);
    } catch (_) { if (mounted) setState(() => notifications = !next); }
  }

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    FilledButton(
      onPressed: loading || busy ? null : toggle,
      child: Text(loading ? 'Loading…' : subscribed ? 'Subscribed' : 'Subscribe'),
    ),
    if (subscribed) IconButton(
      tooltip: notifications ? 'Turn off upload notifications' : 'Turn on upload notifications',
      onPressed: toggleNotifications,
      icon: Icon(notifications ? Icons.notifications_active_outlined : Icons.notifications_off_outlined),
    ),
    const SizedBox(width: 6),
    Text('$count subscribers', style: Theme.of(context).textTheme.bodySmall),
  ]);
}
