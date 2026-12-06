import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'onboarding.dart';
import 'login.dart';
import 'inicio.dart';
import 'package:pimbi/services/supabase_service.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override State<SplashPage> createState() => _SplashPageState();
}
class _SplashPageState extends State<SplashPage> {
  Timer? _timer;
  bool _scheduled = false;
  bool _navigated = false;

  void _schedule() {
    if (!mounted || _scheduled) return;
    _scheduled = true;
    _timer = Timer(const Duration(seconds: 3), _continue);
  }

  Future<void> _continue() async {
    if (!mounted || _navigated) return;
    _navigated = true;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final seen = prefs.getBool('pimbi_onboarding_seen') ?? false;
    final page = PimbiSupabase.isSignedIn
        ? const InicioPage()
        : seen ? const LoginPage() : const OnboardingPage();
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
  }

  @override void dispose() { _timer?.cancel(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.redAccent,
    body: Center(child: Column(mainAxisAlignment:MainAxisAlignment.center,children:[
      Transform.translate(offset:const Offset(0,10),child:Image.asset(
        'assets/images/relogio-splash.webp',width:260,height:260,fit:BoxFit.contain,
        frameBuilder:(context,child,frame,_) { if(frame!=null&&!_scheduled){WidgetsBinding.instance.addPostFrameCallback((_)=>_schedule());} return child; },
        errorBuilder:(context,error,stack){WidgetsBinding.instance.addPostFrameCallback((_)=>_schedule());return Image.asset('assets/images/apple-pimbi-relogio-abuu.png',width:260,height:260);},
      )),
      Transform.translate(offset:const Offset(0,-10),child:Image.asset('assets/images/pimbi-logo-escrita-brancaa.png',width:160,height:160)),
      Transform.translate(offset:Offset(0,-40),child:Text('Foque. Trabalhe. Conquiste.',style:TextStyle(fontSize:18,color:Colors.white))),
    ])),
  );
}
