import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});
  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  final title = TextEditingController();
  final description = TextEditingController();
  DateTime startsAt = DateTime.now().add(const Duration(days: 1));
  bool loading = true;
  bool creating = false;
  String? error;
  List<Map<String, dynamic>> events = [];

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { title.dispose(); description.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final data = await Supabase.instance.client.from('events')
        .select('id,title,description,starts_at,ends_at,visibility')
        .eq('visibility', 'public').order('starts_at').limit(100);
      events = List<Map<String, dynamic>>.from(data);
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() { loading = false; }); }
  }

  Future<void> chooseDate() async {
    final date = await showDatePicker(context: context,
      initialDate: startsAt.isBefore(DateTime.now()) ? DateTime.now() : startsAt,
      firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 730)));
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(startsAt));
    if (time == null) return;
    setState(() => startsAt = DateTime(date.year,date.month,date.day,time.hour,time.minute));
  }

  Future<void> createEvent() async {
    final eventTitle = title.text.trim();
    if (eventTitle.length < 2) { setState(() => error = 'Enter an event title.'); return; }
    setState(() { creating = true; error = null; });
    try {
      await Supabase.instance.client.from('events').insert({
        'owner_user_id': Supabase.instance.client.auth.currentUser!.id,
        'title': eventTitle, 'description': description.text.trim(),
        'starts_at': startsAt.toUtc().toIso8601String(), 'visibility': 'public',
      });
      title.clear(); description.clear();
      await load();
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => creating = false); }
  }

  Future<void> attend(String id) async {
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final existing = await Supabase.instance.client.from('event_attendees').select('event_id')
        .eq('event_id', id).eq('user_id', userId).maybeSingle();
      if (existing == null) {
        await Supabase.instance.client.from('event_attendees').insert({
          'event_id': id, 'user_id': userId, 'attendance_status': 'going',
        });
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You are on the attendee list.')));
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  String dateLabel(DateTime value) => '${value.toLocal().day}/${value.toLocal().month}/${value.toLocal().year} · ${value.toLocal().hour.toString().padLeft(2,'0')}:${value.toLocal().minute.toString().padLeft(2,'0')}';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Events')),
    body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Discover what is happening.', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 16),
      const Text('Upcoming public events', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      if (loading) const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator())),
      if (!loading && events.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No public events yet.')),
      ...events.map((event) => Card(child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.event_outlined)),
        title: Text(event['title'].toString()),
        subtitle: Text('${dateLabel(DateTime.parse(event['starts_at'].toString()))}\n${event['description'] ?? ''}'),
        isThreeLine: true,
        trailing: TextButton(onPressed: () => attend(event['id'].toString()), child: const Text('Attend')),
      ))),
      const Divider(height: 32),
      const Text('Create an event', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      NexoraInputField(controller: title, decoration: const InputDecoration(labelText: 'Event title', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      NexoraInputField(controller: description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder())),
      const SizedBox(height: 10),
      OutlinedButton.icon(onPressed: chooseDate, icon: const Icon(Icons.calendar_month), label: Text(dateLabel(startsAt))),
      const SizedBox(height: 10),
      FilledButton(onPressed: creating ? null : createEvent, child: Text(creating ? 'Creating...' : 'Publish event')),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
    ])),
  );
}
