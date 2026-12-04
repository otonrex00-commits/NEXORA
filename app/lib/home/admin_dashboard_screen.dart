import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'creator_verification_admin_screen.dart';
import 'video_moderation_admin_screen.dart';

class NexoraAdminDashboardScreen extends StatelessWidget {
  const NexoraAdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context){
    final admin=Supabase.instance.client.auth.currentUser?.appMetadata['role']=='admin';
    return Scaffold(
      appBar:AppBar(title:const Text('NEXORA Admin')),
      body:!admin?const Center(child:Text('Admin permission is required.'))
      :ListView(padding:const EdgeInsets.all(18),children:[
        const Text('Administration',style:TextStyle(fontSize:24,fontWeight:FontWeight.w800)),
        const SizedBox(height:6),
        const Text('Review creator verification and video publication requests. Access is controlled by server-managed admin permissions.'),
        const SizedBox(height:18),
        Card(child:ListTile(
          leading:const Icon(Icons.verified_user_outlined),
          title:const Text('Creator verification'),
          subtitle:const Text('Review Shorts and full-video verification applications'),
          trailing:const Icon(Icons.chevron_right),
          onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const CreatorVerificationAdminScreen())),
        )),
        Card(child:ListTile(
          leading:const Icon(Icons.video_library_outlined),
          title:const Text('Video moderation'),
          subtitle:const Text('Approve or reject Shorts and full videos before publication'),
          trailing:const Icon(Icons.chevron_right),
          onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const VideoModerationAdminScreen())),
        )),
      ]),
    );
  }
}
