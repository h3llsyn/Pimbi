import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const pimbiRed = Color(0xFFFF2028);

class PimbiStore {
  static Future<List<Map<String,dynamic>>> history() async {
    final p = await SharedPreferences.getInstance();
    try { return (jsonDecode(p.getString('pimbi_history') ?? '[]') as List).cast<Map<String,dynamic>>(); } catch (_) { return []; }
  }
  static Future<void> record(String type, int minutes) async {
    final p = await SharedPreferences.getInstance();
    final h = await history();
    h.insert(0, {'type':type,'minutes':minutes,'date':DateTime.now().toIso8601String()});
    await p.setString('pimbi_history', jsonEncode(h.take(300).toList()));
  }
  static Future<int> getTime(String key, int fallback) async {
    final p = await SharedPreferences.getInstance(); return p.getInt('pimbi_' + key) ?? fallback;
  }
  static Future<void> setTime(String key, int value) async {
    final p = await SharedPreferences.getInstance(); await p.setInt('pimbi_' + key, value);
  }
}

class PimbiTimerPage extends StatefulWidget {
  final String mode;
  const PimbiTimerPage({super.key, required this.mode});
  @override State<PimbiTimerPage> createState() => _PimbiTimerPageState();
}
class _PimbiTimerPageState extends State<PimbiTimerPage> with WidgetsBindingObserver {
  Timer? ticker;
  int seconds = 1500, total = 1500, cycle = 1;
  bool running = false, ready = false;
  DateTime? deadline;
  String get key => widget.mode == 'Curto' ? 'short' : widget.mode == 'Longo' ? 'long' : 'pomodoro';
  String get label => key == 'pomodoro' ? 'Pomodoro' : key == 'short' ? 'Pausa curta' : 'Pausa longa';
  int get fallback => key == 'pomodoro' ? 25 : key == 'short' ? 5 : 15;
  @override void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); _load(); }
  Future<void> _load() async { final m = await PimbiStore.getTime(key,fallback); if (!mounted) return; setState(() { total=m*60; seconds=total; ready=true; }); }
  @override void didChangeAppLifecycleState(AppLifecycleState state) { if (state == AppLifecycleState.resumed && running) _tick(); }
  void _tick() { if (deadline == null) return; final left=deadline!.difference(DateTime.now()).inSeconds; if (left <= 0) { _finish(); } else if (mounted) setState(()=>seconds=left); }
  void _start() { setState(() { running=true; deadline=DateTime.now().add(Duration(seconds:seconds)); }); ticker?.cancel(); ticker=Timer.periodic(const Duration(seconds:1),(_)=>_tick()); }
  void _pause() { _tick(); ticker?.cancel(); setState(() { running=false; deadline=null; }); }
  Future<void> _finish() async {
    if (!running) return;
    ticker?.cancel();
    setState(() { running = false; deadline = null; });
    await PimbiStore.record(label,((total-seconds)/60).ceil());
    if (!mounted) return;
    setState(() { running=false; seconds=0; deadline=null; });
    final focus=key=='pomodoro';
    final longBreak=cycle>=4;
    showDialog<void>(context:context,barrierDismissible:false,builder:(d)=>AlertDialog(
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20)),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        Image.asset('assets/images/apple-pimbi-bracinhos.png',height:100,errorBuilder:(_,__,___)=>const Text('🍎',style:TextStyle(fontSize:60))),
        const SizedBox(height:10), Text(focus?'Pomodoro concluído! 🎉':'Pausa finalizada!',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:19)),
        const SizedBox(height:8), Text(focus?'Hora de fazer uma pausa.':'Pronto para voltar ao foco?',textAlign:TextAlign.center),
        const SizedBox(height:18), Text('Tempo registrado: ' + (total~/60).toString() + ' min'),
        const SizedBox(height:14), SizedBox(width:double.infinity,child:ElevatedButton(style:ElevatedButton.styleFrom(backgroundColor:pimbiRed,foregroundColor:Colors.white),onPressed:(){
          Navigator.pop(d);
          if(focus){ if(cycle>=4) cycle=1; else cycle++; Navigator.push(context,MaterialPageRoute(builder:(_)=>PimbiBreakPage(longBreak:longBreak))); }
          else { setState(() { seconds=total; }); }
        },child:Text(focus?'Iniciar pausa':'Voltar ao foco'))),
      ]),
    ));
  }
  void _abandon() { ticker?.cancel(); setState(() { running=false; deadline=null; seconds=total; }); }
  @override void dispose() { ticker?.cancel(); WidgetsBinding.instance.removeObserver(this); super.dispose(); }
  @override Widget build(BuildContext context) {
    if(!ready) return const Center(child:CircularProgressIndicator(color:pimbiRed));
    final mins=(seconds~/60).toString().padLeft(2,'0'), secs=(seconds%60).toString().padLeft(2,'0');
    return SingleChildScrollView(padding:const EdgeInsets.all(24),child:Column(children:[
      const SizedBox(height:20),
      SizedBox(width:260,height:260,child:Stack(alignment:Alignment.center,clipBehavior:Clip.none,children:[
        SizedBox.expand(child:CircularProgressIndicator(value:total==0?0:1-seconds/total,strokeWidth:7,strokeCap:StrokeCap.round,backgroundColor:const Color(0xFFFFDADA),color:pimbiRed)),
        Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text(mins+':'+secs,style:const TextStyle(fontSize:52,color:Color(0xFF222222))),const SizedBox(height:10),Text(running?'Bons estudos! 💪':key=='pomodoro'?'Foque no que importa!':'Relaxe um pouco!')]),
        Positioned(top:-22,child:Image.asset('assets/images/apple-pimbi-happy-abu.png',width:58,height:58)),
      ])),
      const SizedBox(height:22), Text('Ciclo ' + cycle.toString() + ' de 4  •  Meta de hoje: 4',style:const TextStyle(color:Colors.black54)),
      const SizedBox(height:34),
      Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
        _action(Icons.refresh,'Abandonar',_abandon),
        FloatingActionButton.large(heroTag:'pimbi_timer',backgroundColor:running?pimbiRed:const Color(0xFF28B65B),foregroundColor:Colors.white,onPressed:running?_pause:_start,child:Icon(running?Icons.pause_rounded:Icons.play_arrow_rounded,size:42)),
        _action(Icons.skip_next,'Pular',(){if(running) _finish();}),
      ]),
    ]));
  }
  Widget _action(IconData i,String s,VoidCallback f)=>InkWell(onTap:f,child:SizedBox(width:76,child:Column(children:[Icon(i,color:pimbiRed,size:26),Text(s,style:const TextStyle(fontSize:11))])));
}

class PimbiBreakPage extends StatefulWidget {
  final bool longBreak;
  const PimbiBreakPage({super.key,required this.longBreak});
  @override State<PimbiBreakPage> createState()=>_PimbiBreakPageState();
}
class _PimbiBreakPageState extends State<PimbiBreakPage>{
  Timer? timer; int seconds=300; bool running=false;
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {final m=await PimbiStore.getTime(widget.longBreak?'long':'short',widget.longBreak?15:5);if(mounted)setState(()=>seconds=m*60);}
  void _toggle(){if(seconds==0)return;if(running){timer?.cancel();setState(()=>running=false);}else{setState(()=>running=true);timer=Timer.periodic(const Duration(seconds:1),(t){if(seconds<=1){t.cancel();setState(() { seconds=0; running=false; });PimbiStore.record(widget.longBreak?'Pausa longa':'Pausa curta',widget.longBreak?15:5);}else{setState(()=>seconds--);}});}}
  @override void dispose(){timer?.cancel();super.dispose();}
  @override Widget build(BuildContext context){final clock=(seconds~/60).toString().padLeft(2,'0')+':'+(seconds%60).toString().padLeft(2,'0');return Scaffold(appBar:AppBar(title:Text(widget.longBreak?'Pausa longa':'Pausa curta'),backgroundColor:Colors.white),body:Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text(widget.longBreak?'🌿':'☕',style:const TextStyle(fontSize:56)),Text(widget.longBreak?'Pausa longa':'Pausa curta',style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold)),const SizedBox(height:28),SizedBox(width:230,height:230,child:Stack(alignment:Alignment.center,children:[const CircularProgressIndicator(value:1,strokeWidth:8,color:Color(0xFF35B65B),backgroundColor:Color(0xFFE7EEE7)),Text(clock,style:const TextStyle(fontSize:48))])),const SizedBox(height:24),Text(seconds==0?'Pausa concluída! 🎉':'Relaxe um pouquinho!'),const SizedBox(height:24),SizedBox(width:double.infinity,child:ElevatedButton(onPressed:seconds==0?()=>Navigator.pop(context):_toggle,style:ElevatedButton.styleFrom(backgroundColor:const Color(0xFF2DAF5B),foregroundColor:Colors.white,padding:const EdgeInsets.all(15)),child:Text(seconds==0?'Concluído':running?'Pausar':'Iniciar pausa'))),TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Voltar para o foco',style:TextStyle(color:pimbiRed)))])))));
  }
}

class PimbiStatsPage extends StatefulWidget{const PimbiStatsPage({super.key});@override State<PimbiStatsPage> createState()=>_PimbiStatsPageState();}
class _PimbiStatsPageState extends State<PimbiStatsPage>{
  List<Map<String,dynamic>> items=[];String period='Dia';
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{final h=await PimbiStore.history();if(mounted)setState(()=>items=h);}
  @override Widget build(BuildContext context){final now=DateTime.now();final data=items.where((e){final d=DateTime.tryParse(e['date'].toString());if(d==null)return false;if(period=='Dia')return d.year==now.year&&d.month==now.month&&d.day==now.day;if(period=='Semana')return now.difference(d).inDays<7;return d.year==now.year&&d.month==now.month;}).toList();final focused=data.where((e)=>e['type']=='Pomodoro').fold<int>(0,(n,e)=>n+(e['minutes'] as num).toInt());final cycles=data.where((e)=>e['type']=='Pomodoro').length;return RefreshIndicator(color:pimbiRed,onRefresh:_load,child:ListView(padding:const EdgeInsets.all(20),children:[SegmentedButton<String>(segments:const[ButtonSegment(value:'Dia',label:Text('Dia')),ButtonSegment(value:'Semana',label:Text('Semana')),ButtonSegment(value:'Mês',label:Text('Mês'))],selected:{period},onSelectionChanged:(v)=>setState(()=>period=v.first)),const SizedBox(height:24),const Text('Visão geral',style:TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:12),Row(children:[_metric('Ciclos',cycles.toString()),const SizedBox(width:8),_metric('Foco total',focused.toString()+' min'),const SizedBox(width:8),_metric('Sessões',data.length.toString())]),const SizedBox(height:30),const Text('Foco por horário',style:TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:16),SizedBox(height:170,child:Row(mainAxisAlignment:MainAxisAlignment.spaceAround,crossAxisAlignment:CrossAxisAlignment.end,children:List.generate(6,(i){final count=data.where((e){final d=DateTime.tryParse(e['date'].toString());return d!=null&&d.hour>=i*4&&d.hour<(i+1)*4;}).length;return Column(mainAxisAlignment:MainAxisAlignment.end,children:[Container(width:25,height:(count*30).clamp(5,120).toDouble(),decoration:BoxDecoration(color:pimbiRed,borderRadius:BorderRadius.circular(6))),const SizedBox(height:7),Text(['06h','09h','12h','15h','18h','21h'][i],style:const TextStyle(fontSize:10))]);})))]));}
  Widget _metric(String a,String b)=>Expanded(child:Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(border:Border.all(color:const Color(0xFFEEEEEE)),borderRadius:BorderRadius.circular(12)),child:Column(children:[Text(a,style:const TextStyle(fontSize:10)),const SizedBox(height:8),Text(b,style:const TextStyle(fontSize:16,fontWeight:FontWeight.bold))])));
}

class PimbiHistoryPage extends StatefulWidget{const PimbiHistoryPage({super.key});@override State<PimbiHistoryPage> createState()=>_PimbiHistoryPageState();}
class _PimbiHistoryPageState extends State<PimbiHistoryPage>{List<Map<String,dynamic>> items=[];@override void initState(){super.initState();_load();}Future<void> _load()async{final h=await PimbiStore.history();if(mounted)setState(()=>items=h);}@override Widget build(BuildContext context)=>RefreshIndicator(color:pimbiRed,onRefresh:_load,child:items.isEmpty?ListView(children:const[ SizedBox(height:140),Icon(Icons.history,size:55,color:Colors.black26),SizedBox(height:12),Center(child:Text('Suas sessões aparecerão aqui'))]):ListView(padding:const EdgeInsets.all(18),children:items.map((e){final d=DateTime.tryParse(e['date'].toString())??DateTime.now();final today=d.year==DateTime.now().year&&d.month==DateTime.now().month&&d.day==DateTime.now().day;final time=d.hour.toString().padLeft(2,'0')+':'+d.minute.toString().padLeft(2,'0');return Card(elevation:0,child:ListTile(leading:Text(e['type']=='Pomodoro'?'🍎':'☕',style:const TextStyle(fontSize:24)),title:Text(e['type'].toString()),subtitle:Text(e['minutes'].toString()+' min'),trailing:Text(today?'Hoje · '+time:d.day.toString().padLeft(2,'0')+'/'+d.month.toString().padLeft(2,'0')));}).toList()));}

class PimbiSettingsPage extends StatefulWidget{const PimbiSettingsPage({super.key});@override State<PimbiSettingsPage> createState()=>_PimbiSettingsPageState();}
class _PimbiSettingsPageState extends State<PimbiSettingsPage>{int pomodoro=25,short=5,long=15;bool sounds=true,reminders=true;@override void initState(){super.initState();_load();}Future<void> _load()async{final a=await PimbiStore.getTime('pomodoro',25),b=await PimbiStore.getTime('short',5),c=await PimbiStore.getTime('long',15);if(mounted)setState(() { pomodoro=a; short=b; long=c; });}Widget _duration(String label,int value,ValueChanged<int> change,String key)=>ListTile(title:Text(label),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(onPressed:value>1?(){change(value-1);PimbiStore.setTime(key,value-1);}:null,icon:const Icon(Icons.remove_circle_outline,color:pimbiRed)),Text(value.toString()+' min'),IconButton(onPressed:value<120?(){change(value+1);PimbiStore.setTime(key,value+1);}:null,icon:const Icon(Icons.add_circle_outline,color:pimbiRed))]));@override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[const Card(color:Color(0xFFFFF3F2),child:ListTile(leading:CircleAvatar(backgroundColor:Colors.white,child:Text('🍎')),title:Text('Olá, Pimbi!'),subtitle:Text('Continue focando!'))),const SizedBox(height:20),const Text('Tempos',style:TextStyle(fontWeight:FontWeight.bold)),Card(elevation:0,child:Column(children:[_duration('Pomodoro',pomodoro,(v)=>setState(()=>pomodoro=v),'pomodoro'),const Divider(height:1),_duration('Pausa curta',short,(v)=>setState(()=>short=v),'short'),const Divider(height:1),_duration('Pausa longa',long,(v)=>setState(()=>long=v),'long')])),const SizedBox(height:22),const Text('Notificações',style:TextStyle(fontWeight:FontWeight.bold)),Card(elevation:0,child:Column(children:[SwitchListTile(title:const Text('Sons'),secondary:const Icon(Icons.notifications_none),activeColor:pimbiRed,value:sounds,onChanged:(v)=>setState(()=>sounds=v)),SwitchListTile(title:const Text('Lembretes'),secondary:const Icon(Icons.alarm),activeColor:pimbiRed,value:reminders,onChanged:(v)=>setState(()=>reminders=v))])),Center(child:TextButton(onPressed:()=>showAboutDialog(context:context,applicationName:'Pimbi',applicationVersion:'1.0.0'),child:const Text('Sobre o Pimbi',style:TextStyle(color:pimbiRed))))]);}
