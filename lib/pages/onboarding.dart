import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login.dart';

const _red = Color(0xFFFF2028);

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});
  @override State<OnboardingPage> createState() => _OnboardingPageState();
}
class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  int _page = 0;
  final List<Map<String,String>> _slides = const [
    {'title':'Seu foco te leva mais longe!','description':'O Pimbi te ajuda a manter o foco com o método Pomodoro.','image':'assets/images/apple-pimbi-bracinhos.png'},
    {'title':'Acompanhe seu progresso','description':'Visualize seus ciclos e celebre cada conquista, um passo de cada vez.','image':'assets/images/apple-pimbi-relogio-abuu.png'},
    {'title':'Crie hábitos melhores','description':'Organize seu tempo, faça pausas e conquiste seus objetivos!','image':'assets/images/apple-pimbi-plantinha.png'},
  ];
  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pimbi_onboarding_seen', true);
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
  }
  @override void dispose() { _controller.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final slide = _slides[_page];
    return Scaffold(
      backgroundColor: const Color(0xFFFFFEFE),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 24),
        child: Column(children: [
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _finish, child: const Text('Pular', style: TextStyle(color:_red,fontWeight:FontWeight.w600)))),
          Expanded(child: PageView.builder(
            controller: _controller,
            itemCount: _slides.length,
            onPageChanged: (v) => setState(() => _page=v),
            itemBuilder: (_,i) => Column(mainAxisAlignment:MainAxisAlignment.center,children:[
              Image.asset(_slides[i]['image']!,height:260,fit:BoxFit.contain),
              const SizedBox(height:34),
              Text(_slides[i]['title']!,textAlign:TextAlign.center,style:const TextStyle(fontSize:25,fontWeight:FontWeight.bold,color:Color(0xFF262626))),
              const SizedBox(height:14),
              Text(_slides[i]['description']!,textAlign:TextAlign.center,style:const TextStyle(fontSize:15,height:1.5,color:Color(0xFF555555))),
            ]),
          )),
          Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(_slides.length,(i)=>AnimatedContainer(duration:const Duration(milliseconds:180),margin:const EdgeInsets.symmetric(horizontal:4),width:_page==i?22:7,height:7,decoration:BoxDecoration(color:_page==i?_red:const Color(0xFFE6D7D7),borderRadius:BorderRadius.circular(20))))),
          const SizedBox(height:26),
          SizedBox(width:double.infinity,height:52,child:ElevatedButton(
            style:ElevatedButton.styleFrom(backgroundColor:_red,foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
            onPressed:()=>_page==_slides.length-1?_finish():_controller.nextPage(duration:const Duration(milliseconds:280),curve:Curves.easeOut),
            child:Text(_page==_slides.length-1?'Começar agora':'Próximo',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
          )),
        ]),
      )),
    );
  }
}
