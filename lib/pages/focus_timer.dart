import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_features.dart';

class PimbiFocusLock {
  static final ValueNotifier<bool> locked = ValueNotifier<bool>(false);
  static void set(bool value) {
    if (locked.value == value) return;
    locked.value = value;
    SystemChrome.setEnabledSystemUIMode(
      value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }
  static const MethodChannel _alertChannel = MethodChannel('pimbi/alerts');

  static Future<void> alert() async {
    final soundEnabled = await PimbiStore.getSoundsEnabled();
    try {
      await _alertChannel.invokeMethod<void>(
        'playFinishAlert',
        <String, Object>{'sound': soundEnabled},
      );
    } on PlatformException {
      await HapticFeedback.heavyImpact();
      await HapticFeedback.vibrate();
      if (soundEnabled) await SystemSound.play(SystemSoundType.alert);
    } on MissingPluginException {
      await HapticFeedback.heavyImpact();
      await HapticFeedback.vibrate();
      if (soundEnabled) await SystemSound.play(SystemSoundType.alert);
    }
  }
}

class PimbiTimerPage extends StatefulWidget {
  final String mode;
  const PimbiTimerPage({super.key, required this.mode});
  @override
  State<PimbiTimerPage> createState() => _PimbiTimerPageState();
}

class _PimbiTimerPageState extends State<PimbiTimerPage> with WidgetsBindingObserver {
  Timer? ticker;
  int seconds = 1500, total = 1500, cycle = 1;
  bool running = false, ready = false, finishing = false;
  DateTime? deadline;
  String get key => widget.mode == 'Curto' ? 'short' : widget.mode == 'Longo' ? 'long' : 'pomodoro';
  String get label => key == 'short' ? 'Foco curto' : key == 'long' ? 'Foco longo' : 'Pomodoro';
  int get fallback => key == 'short' ? 5 : key == 'long' ? 15 : 25;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    final values = await Future.wait([
      PimbiStore.getTime(key, fallback),
      PimbiStore.getCycle(),
    ]);
    if (!mounted) return;
    setState(() {
      total = values[0] * 60;
      seconds = total;
      cycle = values[1];
      ready = true;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && running) _tick();
  }

  void _start() {
    if (seconds <= 0) return;
    finishing = false;
    PimbiFocusLock.set(true);
    setState(() { running = true; deadline = DateTime.now().add(Duration(seconds: seconds)); });
    ticker?.cancel();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!running || deadline == null) return;
    final left = (deadline!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    if (left <= 0) {
      if (mounted) setState(() => seconds = 0);
      _finish();
    } else if (mounted) {
      setState(() => seconds = left);
    }
  }

  void _pause() {
    if (!running) return;
    final end = deadline;
    ticker?.cancel();
    if (end != null) seconds = (end.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(0, total);
    setState(() { running = false; deadline = null; });
  }

  Future<void> _finish() async {
    if (!running || finishing) return;
    finishing = true;
    ticker?.cancel();

    cycle = await PimbiStore.getCycle();
    if (!mounted) return;

    final completedMode = key;
    final longBreak = completedMode == 'long' ||
        (completedMode == 'pomodoro' && cycle >= 4);
    final elapsed = total;

    setState(() {
      running = false;
      deadline = null;
      seconds = 0;
    });

    await PimbiFocusLock.alert();
    await PimbiStore.record(
      completedMode == 'pomodoro'
          ? 'Pomodoro'
          : completedMode == 'short'
              ? 'Foco curto'
              : 'Foco longo',
      (elapsed / 60).ceil(),
    );

    cycle = cycle >= 4 ? 1 : cycle + 1;
    await PimbiStore.setCycle(cycle);

    if (!mounted) return;
    PimbiFocusLock.set(false);

    final completionTitle = completedMode == 'pomodoro'
        ? 'Pomodoro concluído! 🎉'
        : completedMode == 'short'
            ? 'Foco curto concluído! 🎉'
            : 'Foco longo concluído! 🎉';

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(
            'assets/images/apple-pimbi-bracinhos.png',
            height: 100,
            errorBuilder: (_, __, ___) => const Text('🍎', style: TextStyle(fontSize: 60)),
          ),
          const SizedBox(height: 10),
          Text(completionTitle,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
          const SizedBox(height: 8),
          Text(
            longBreak
                ? 'Você completou 4 ciclos. Hora de uma pausa longa!'
                : 'Hora de fazer uma pausa.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Text('Tempo registrado: ${(elapsed / 60).ceil()} min'),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: pimbiRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                if (mounted) {
                  setState(() => seconds = total);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PimbiBreakPage(longBreak: longBreak),
                    ),
                  );
                }
              },
              child: const Text('Iniciar pausa'),
            ),
          ),
        ]),
      ),
    );
  }
  void _abandon() {
    ticker?.cancel();
    PimbiFocusLock.set(false);
    setState(() { running = false; deadline = null; seconds = total; });
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) return const Center(child: CircularProgressIndicator(color: pimbiRed));
    final clock = '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return LayoutBuilder(builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 260, height: 260, child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            SizedBox.expand(child: CircularProgressIndicator(
              value: total == 0 ? 0 : 1 - seconds / total, strokeWidth: 7, strokeCap: StrokeCap.round,
              backgroundColor: const Color(0xFFFFDADA), color: pimbiRed)),
            Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(clock, style: const TextStyle(fontSize: 52, color: Color(0xFF222222))),
              const SizedBox(height: 10),
              Text(running ? 'Bons estudos! 💪' : 'Foque no que importa!'),
            ]),
            Positioned(top: -22, child: Image.asset('assets/images/apple-pimbi-happy-abu.png', width: 58, height: 58)),
          ])),
          const SizedBox(height: 22),
          ValueListenableBuilder<int>(
            valueListenable: PimbiStore.cycleNotifier,
            builder: (context, currentCycle, _) => Text(
              'Ciclo $currentCycle de 4  •  Meta de hoje: 4',
              style: const TextStyle(color: Colors.black54),
            ),
          ),
          const SizedBox(height: 34),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _action(Icons.refresh, 'Abandonar', _abandon),
            FloatingActionButton.large(heroTag: 'pimbi_timer_$key',
              backgroundColor: running ? pimbiRed : const Color(0xFF28B65B), foregroundColor: Colors.white,
              onPressed: running ? _pause : _start,
              child: Icon(running ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 42)),
            _action(Icons.skip_next, 'Pular', () { if (running) _finish(); }),
          ]),
        ])),
      ),
    ));
  }

  Widget _action(IconData icon, String text, VoidCallback function) => InkWell(
    onTap: function, child: SizedBox(width: 76, child: Column(children: [
      Icon(icon, color: pimbiRed, size: 26), Text(text, style: const TextStyle(fontSize: 11)),
    ])));
}

class PimbiBreakPage extends StatefulWidget {
  final bool longBreak;
  const PimbiBreakPage({super.key, required this.longBreak});
  @override
  State<PimbiBreakPage> createState() => _PimbiBreakPageState();
}

class _PimbiBreakPageState extends State<PimbiBreakPage> {
  Timer? timer;
  int seconds = 300;
  int totalSeconds = 300;
  bool running = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final minutes = await PimbiStore.getTime(
      widget.longBreak ? 'long' : 'short',
      widget.longBreak ? 15 : 5,
    );
    if (mounted) {
      setState(() {
        totalSeconds = minutes * 60;
        seconds = totalSeconds;
      });
    }
  }

  void _toggle() {
    if (seconds == 0) return;
    if (running) {
      timer?.cancel();
      setState(() => running = false);
      return;
    }
    PimbiFocusLock.set(true);
    setState(() => running = true);
    timer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) { t.cancel(); return; }
      if (seconds <= 1) {
        t.cancel();
        setState(() { seconds = 0; running = false; });
        await PimbiFocusLock.alert();
        final configuredMinutes = widget.longBreak ? (seconds ~/ 60) : (seconds ~/ 60);
        await PimbiStore.record(
          widget.longBreak ? 'Pausa longa' : 'Pausa curta',
          configuredMinutes > 0 ? configuredMinutes : (widget.longBreak ? 15 : 5),
        );
        PimbiFocusLock.set(false);
        if (mounted) setState(() {});
      } else {
        setState(() => seconds--);
      }
    });
  }

  @override
  void dispose() { timer?.cancel(); PimbiFocusLock.set(false); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final clock = '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return PopScope(canPop: !PimbiFocusLock.locked.value, child: Scaffold(
      appBar: AppBar(automaticallyImplyLeading: !PimbiFocusLock.locked.value,
        title: Text(widget.longBreak ? 'Pausa longa' : 'Pausa curta'), backgroundColor: Colors.white),
      body: LayoutBuilder(builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
          child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.longBreak ? '🌿' : '☕', style: const TextStyle(fontSize: 56)),
            Text(widget.longBreak ? 'Pausa longa' : 'Pausa curta',
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 28),
            SizedBox(width: 230, height: 230, child: Stack(alignment: Alignment.center, children: [
              const SizedBox.expand(child: CircularProgressIndicator(value: 1, strokeWidth: 8,
                color: Color(0xFFEEEEEE), backgroundColor: Colors.transparent)),
              Text(clock, style: const TextStyle(fontSize: 48)),
            ])),
            const SizedBox(height: 24),
            Text(seconds == 0 ? 'Pausa concluída! 🎉' : 'Relaxe um pouquinho!'),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: ElevatedButton(
              onPressed: seconds == 0 ? () { PimbiFocusLock.set(false); Navigator.pop(context); } : _toggle,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2DAF5B),
                foregroundColor: Colors.white, padding: const EdgeInsets.all(15)),
              child: Text(seconds == 0 ? 'Concluído' : running ? 'Pausar' : 'Iniciar pausa'))),
            if (!PimbiFocusLock.locked.value) TextButton(
              onPressed: () { PimbiFocusLock.set(false); Navigator.pop(context); },
              child: const Text('Voltar para o foco', style: TextStyle(color: pimbiRed))),
          ])),
        ),
      )),
    ));
  }
}
