import 'package:material_ui/material_ui.dart';
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CreatorVerificationAdminScreen extends StatefulWidget {
  const CreatorVerificationAdminScreen({super.key});
  @override
  State<CreatorVerificationAdminScreen> createState() => _CreatorVerificationAdminScreenState();
}

class _CreatorVerificationAdminScreenState extends State<CreatorVerificationAdminScreen> {
  final db=Supabase.instance.client;
  bool loading=true;
  String? error;
  List<Map<String,dynamic>> requests=[];

  bool get isAdmin => db.auth.currentUser?.appMetadata['role']=='admin';

  @override
  void initState(){super.initState();load();}

  Future<void> load() async {
    if(!isAdmin){setState(()=>loading=false);return;}
    try{
      final rows=await db.from('creator_verification_requests')
        .select('id,user_id,scope,status,display_name,channel_url,evidence_url,submitted_at')
        .eq('status','pending').order('submitted_at',ascending:true);
      if(mounted)setState(()=>requests=List<Map<String,dynamic>>.from(rows));
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>loading=false);}
  }

  Future<void> review(Map<String,dynamic> item,String status) async {
    final note=TextEditingController();
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(status=='verified'?'Approve verification':'Reject verification'),
      content:NexoraInputField(controller:note,minLines:2,maxLines:4,decoration:const InputDecoration(
        labelText:'Review note (optional)',border:OutlineInputBorder())),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(status=='verified'?'Approve':'Reject')),
      ],
    ));
    if(confirmed!=true){note.dispose();return;}
    try{
      await db.from('creator_verification_requests').update({
        'status':status,'reviewed_at':DateTime.now().toUtc().toIso8601String(),
        'reviewer_user_id':db.auth.currentUser!.id,'review_note':note.text.trim(),
      }).eq('id',item['id']);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(status == 'verified'
              ? 'Verification approved. The profile badge is now active.'
              : 'Verification request rejected.'),
        ));
      }
      await load();
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Review failed: $e')));}
    finally{note.dispose();}
  }

  @override
  Widget build(BuildContext context){
    if (!isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin review')),
        body: const Center(child: Text('Admin permission is required.')),
      );
    }
    return Scaffold(
      appBar:AppBar(title:const Text('Creator verification review'),actions:[
        IconButton(onPressed:load,icon:const Icon(Icons.refresh),tooltip:'Refresh queue'),
      ]),
      body:loading?const Center(child:CircularProgressIndicator())
        :error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(error!)))
        :requests.isEmpty?const Center(child:Text('No creator verification requests are waiting.'))
        :RefreshIndicator(onRefresh:load,child:ListView.builder(
          padding:const EdgeInsets.all(16),itemCount:requests.length,itemBuilder:(context,index){
            final item=requests[index];
            final scope=item['scope']=='shorts'?'NEXORA Shorts':'NEXORA Videos';
            return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(item['display_name'].toString(),style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
                const SizedBox(height:4),
                Text('$scope · Submitted ${item['submitted_at']}'),
                if((item['channel_url']??'').toString().isNotEmpty)
                  SelectableText('Channel: ${item['channel_url']}'),
                if((item['evidence_url']??'').toString().isNotEmpty)
                  SelectableText('Evidence: ${item['evidence_url']}'),
                const SizedBox(height:12),
                Row(children:[
                  Expanded(child:OutlinedButton(onPressed:()=>review(item,'rejected'),child:const Text('Reject'))),
                  const SizedBox(width:10),
                  Expanded(child:FilledButton(onPressed:()=>review(item,'verified'),child:const Text('Approve'))),
                ]),
              ],
            )));
          },
        )),
    );
  }
}
