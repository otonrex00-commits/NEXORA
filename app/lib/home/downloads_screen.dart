import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/video_download_service.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});
  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  bool loading = true;
  String filter = 'all';
  List<Map<String, dynamic>> items = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('nexora_offline_video_downloads') ?? [];
    final parsed = <Map<String,dynamic>>[];
    for (final value in raw) {
      try {
        final item = Map<String,dynamic>.from(jsonDecode(value));
        final path = item['localPath']?.toString() ?? '';
        if (path.isNotEmpty && await downloadedFileExists(path)) parsed.add(item);
      } catch (_) {}
    }
    await prefs.setStringList('nexora_offline_video_downloads', parsed.map(jsonEncode).toList());
    if (mounted) setState(() { items = parsed; loading = false; });
  }

  Future<void> _remove(Map<String,dynamic> item) async {
    final path = item['localPath']?.toString() ?? '';
    if (path.isNotEmpty) await removeDownloadedFile(path);
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('nexora_offline_video_downloads') ?? [];
    list.removeWhere((value) {
      try { return jsonDecode(value)['id'] == item['id']; } catch (_) { return false; }
    });
    await prefs.setStringList('nexora_offline_video_downloads',list);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible = items.where((item) => filter == 'all' || item['kind'] == filter).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Downloads'), actions: [
        IconButton(tooltip:'Refresh downloads',onPressed:_load,icon:const Icon(Icons.refresh)),
      ]),
      body: loading ? const Center(child:CircularProgressIndicator()) : Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(16,12,16,8),child:SegmentedButton<String>(
          segments:const [
            ButtonSegment(value:'all',label:Text('All')),
            ButtonSegment(value:'short',label:Text('Shorts')),
            ButtonSegment(value:'full',label:Text('Videos')),
          ],
          selected:{filter},onSelectionChanged:(value)=>setState(()=>filter=value.first),
        )),
        Expanded(child:visible.isEmpty
          ? Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
              const Icon(Icons.download_for_offline_outlined,size:56),
              const SizedBox(height:16),
              const Text('No offline videos yet',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
              const SizedBox(height:8),
              Text('Use Download on a Short or full video. Saved videos will appear here and remain available offline on this device.',
                textAlign:TextAlign.center,style:TextStyle(color:Theme.of(context).colorScheme.onSurfaceVariant)),
            ])))
          : ListView.builder(padding:const EdgeInsets.all(16),itemCount:visible.length,itemBuilder:(context,index){
              final item=visible[index];
              final kind=item['kind']=='short'?'Short':'Full video';
              return Card(child:ListTile(
                leading:Icon(item['kind']=='short'?Icons.smart_display_outlined:Icons.play_circle_outline),
                title:Text((item['title']??'NEXORA video').toString(),maxLines:2,overflow:TextOverflow.ellipsis),
                subtitle:Text('$kind · Offline'),
                onTap:()=>playDownloadedVideo(context,item['localPath'].toString()),
                trailing:PopupMenuButton<String>(
                  onSelected:(value){if(value=='remove')_remove(item);},
                  itemBuilder:(_)=>const [PopupMenuItem(value:'remove',child:Text('Delete download'))],
                ),
              ));
            })),
      ]),
    );
  }
}
