import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'video_watch_screen.dart';
import 'shorts_screen.dart';

class VideoPlaylistsScreen extends StatefulWidget {
  const VideoPlaylistsScreen({super.key});
  @override
  State<VideoPlaylistsScreen> createState()=>_VideoPlaylistsScreenState();
}

class _VideoPlaylistsScreenState extends State<VideoPlaylistsScreen>{
  final db=Supabase.instance.client;
  bool loading=true;
  String? error;
  List<Map<String,dynamic>> playlists=[];

  @override
  void initState(){super.initState();load();}

  Future<void> load()async{
    try{
      final rows=await db.from('video_playlists').select('id,title,description,visibility,created_at')
        .eq('owner_user_id',db.auth.currentUser!.id).order('created_at',ascending:false);
      if(mounted)setState(()=>playlists=List<Map<String,dynamic>>.from(rows));
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>loading=false);}
  }

  Future<void> createPlaylist()async{
    final title=TextEditingController();
    final description=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('New playlist'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        NexoraInputField(controller:title,decoration:const InputDecoration(labelText:'Playlist name')),
        NexoraInputField(controller:description,decoration:const InputDecoration(labelText:'Description')),
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Create')),
      ],
    ));
    if(ok==true&&title.text.trim().isNotEmpty){
      try{
        await db.from('video_playlists').insert({
          'owner_user_id':db.auth.currentUser!.id,
          'title':title.text.trim(),
          'description':description.text.trim(),
          'visibility':'private',
        });
        await load();
      }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Playlist creation failed: $e')));}
    }
    title.dispose();description.dispose();
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Your video library'),actions:[
      IconButton(tooltip:'Create playlist',onPressed:createPlaylist,icon:const Icon(Icons.add)),
    ]),
    body:loading?const Center(child:CircularProgressIndicator())
      :error!=null?Center(child:Text(error!))
      :playlists.isEmpty?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Icon(Icons.playlist_play_outlined,size:56),
        const SizedBox(height:12),
        const Text('Your saved videos and playlists will appear here.'),
        const SizedBox(height:12),
        FilledButton.icon(onPressed:createPlaylist,icon:const Icon(Icons.add),label:const Text('Create playlist')),
      ])))
      :RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[
        ...playlists.map((playlist)=>Card(child:ListTile(
          leading:const CircleAvatar(child:Icon(Icons.playlist_play_outlined)),
          title:Text(playlist['title'].toString()),
          subtitle:Text((playlist['description']??'Private playlist').toString()),
          trailing:const Icon(Icons.chevron_right),
          onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(
            builder:(_)=>VideoPlaylistDetailScreen(playlistId:playlist['id'].toString(),title:playlist['title'].toString()),
          )),
        ))),
      ])),
  );
}

class VideoPlaylistDetailScreen extends StatefulWidget{
  const VideoPlaylistDetailScreen({super.key,required this.playlistId,required this.title});
  final String playlistId;
  final String title;
  @override
  State<VideoPlaylistDetailScreen> createState()=>_VideoPlaylistDetailScreenState();
}

class _VideoPlaylistDetailScreenState extends State<VideoPlaylistDetailScreen>{
  final db=Supabase.instance.client;
  bool loading=true;
  String? error;
  List<Map<String,dynamic>> items=[];

  @override
  void initState(){super.initState();load();}

  Future<void> load()async{
    try{
      final rows=await db.from('video_playlist_items').select('id,video_kind,video_id,position')
        .eq('playlist_id',widget.playlistId).order('position');
      final result=<Map<String,dynamic>>[];
      for(final item in List<Map<String,dynamic>>.from(rows)){
        final table=item['video_kind']=='short'?'short_video_items':'video_library_items';
        final video=await db.from(table).select('id,title,caption,description,status,visibility')
          .eq('id',item['video_id']).maybeSingle();
        if(video!=null)result.add({...item,'video':Map<String,dynamic>.from(video)});
      }
      if(mounted)setState(()=>items=result);
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>loading=false);}
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.title)),
    body:loading?const Center(child:CircularProgressIndicator())
      :error!=null?Center(child:Text(error!))
      :items.isEmpty?const Center(child:Text('This playlist is empty. Save a video using Watch later.'))
      :ListView.builder(padding:const EdgeInsets.all(16),itemCount:items.length,itemBuilder:(context,index){
        final item=items[index];
        final video=item['video'] as Map<String,dynamic>;
        final isShort=item['video_kind']=='short';
        return Card(child:ListTile(
          leading:Icon(isShort?Icons.smart_display_outlined:Icons.play_circle_outline),
          title:Text((video['title']??video['caption']??'NEXORA video').toString()),
          subtitle:Text(isShort?'Short':'Full video'),
          onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(
            builder:(_)=>isShort?ShortsScreen(initialShortId:item['video_id'].toString()):VideoWatchScreen(videoId:item['video_id'].toString()),
          )),
        ));
      }),
  );
}
