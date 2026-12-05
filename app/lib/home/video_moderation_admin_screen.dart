import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class VideoModerationAdminScreen extends StatefulWidget {
  const VideoModerationAdminScreen({super.key});
  @override
  State<VideoModerationAdminScreen> createState()=>_VideoModerationAdminScreenState();
}

class _VideoModerationAdminScreenState extends State<VideoModerationAdminScreen>{
  final db=Supabase.instance.client;
  bool loading=true;
  String? error;
  List<Map<String,dynamic>> shorts=[],videos=[];
  bool get isAdmin=>db.auth.currentUser?.appMetadata['role']=='admin';

  @override
  void initState(){super.initState();load();}

  Future<void> load()async{
    if(!isAdmin){setState(()=>loading=false);return;}
    setState(()=>loading=true);
    try{
      final results=await Future.wait([
        db.from('short_video_items').select('id,owner_user_id,caption,created_at,mux_playback_id,processing_error').eq('status','processing').not('mux_playback_id','is',null).order('created_at').limit(100),
        db.from('video_library_items').select('id,owner_user_id,title,description,created_at,video_stream_uploads!inner(upload_status)').eq('status','processing').eq('video_stream_uploads.upload_status','ready').order('created_at').limit(100),
      ]);
      if (mounted) {
        setState(() {
          shorts = List<Map<String, dynamic>>.from(results[0]);
          videos = List<Map<String, dynamic>>.from(results[1]);
        });
      }
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>loading=false);}
  }

  Future<void> moderate(Map<String,dynamic> item,{required bool isShort,required bool approve})async{
    try{
      final table=isShort?'short_video_items':'video_library_items';
      await db.from(table).update({'status':approve?'ready':isShort?'rejected':'failed'}).eq('id',item['id']);
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(approve?'Video approved and published.':'Video rejected.')));
      await load();
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Moderation failed: $e')));}
  }

  @override
  Widget build(BuildContext context){
    if(!isAdmin)return Scaffold(appBar:AppBar(title:const Text('Video moderation')),body:const Center(child:Text('Admin permission is required.')));
    return Scaffold(appBar:AppBar(title:const Text('Video moderation'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),
      body:loading?const Center(child:CircularProgressIndicator())
      :error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(error!)))
      :RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[
        _section('Shorts awaiting review',shorts,true),
        const SizedBox(height:18),
        _section('Full videos awaiting review',videos,false),
        if(shorts.isEmpty&&videos.isEmpty)const Padding(padding:EdgeInsets.all(28),child:Center(child:Text('No videos are waiting for review.'))),
      ])),
    );
  }

  Widget _section(String title,List<Map<String,dynamic>> items,bool isShort)=>Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(title,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      if(items.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('No pending items.')),
      ...items.map((item)=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text((isShort?(item['caption']??'Untitled Short'):(item['title']??'Untitled video')).toString(),
            style:const TextStyle(fontWeight:FontWeight.w700)),
          const SizedBox(height:4),
          Text('Creator ID: ${item['owner_user_id']}'),
          Text('Submitted: ${item['created_at']}'),
          const SizedBox(height:10),
          Row(children:[
            Expanded(child:OutlinedButton(onPressed:()=>moderate(item,isShort:isShort,approve:false),child:const Text('Reject'))),
            const SizedBox(width:10),
            Expanded(child:FilledButton(onPressed:()=>moderate(item,isShort:isShort,approve:true),child:const Text('Approve & publish'))),
          ]),
        ],
      )))),
    ],
  );
}
