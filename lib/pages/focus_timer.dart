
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

    await HapticFeedback.heavyImpact();
    await HapticFeedback.vibrate();

    if (soundEnabled) await PimbiStore.playFinishSound();

    try {
      await _alertChannel.invokeMethod<void>('playFinishAlert');
    } on PlatformException {
      // Sem vibração nativa.
    } on MissingPluginException {
      // Plataforma sem canal nativo.
    }
  }
}

class PimbiTimerPage extends StatefulWidget {
  final String mode;

  const PimbiTimerPage({super.key, required this.mode});

  @override
  State<PimbiTimerPage> createState() => _PimbiTimerPageState();
}

class _PimbiTimerPageState extends State<PimbiTimerPage>
    with WidgetsBindingObserver {
  Timer? ticker;
  int seconds = 1500, total = 1500, cycle = 1;
  bool running = false, ready = false, finishing = false;
  DateTime? deadline;

  String get key => 'pomodoro';
  String get label => 'Pomodoro';
  int get fallback => 25;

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

    setState(() {
      running = true;
      deadline = DateTime.now().add(Duration(seconds: seconds));
    });

    ticker?.cancel();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!running || deadline == null) return;

    final left =
        (deadline!.difference(DateTime.now()).inMilliseconds / 1000).ceil();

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

    if (end != null) {
      seconds = (end.difference(DateTime.now()).inMilliseconds / 1000)
          .ceil()
          .clamp(0, total);
    }

    setState(() {
      running = false;
      deadline = null;
    });
  }

  Future<void> _finish() async {
    if (!running || finishing) return;

    finishing = true;
    ticker?.cancel();

    cycle = await PimbiStore.getCycle();
    if (!mounted) return;

    final longBreak = cycle >= 4;
    final elapsed = total;

    setState(() {
      running = false;
      deadline = null;
      seconds = 0;
    });

    await PimbiFocusLock.alert();
    await PimbiStore.record('Pomodoro', (elapsed / 60).ceil());

    cycle = cycle >= 4 ? 1 : cycle + 1;
    await PimbiStore.setCycle(cycle);

    if (!mounted) return;

    PimbiFocusLock.set(false);

    const completionTitle = 'Pomodoro concluído! 🎉';

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/apple-pimbi-bracinhos.png',
              height: 100,
              errorBuilder: (_, __, ___) =>
                  const Text('🍎', style: TextStyle(fontSize: 60)),
            ),
            const SizedBox(height: 10),
            Text(
              completionTitle,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 19,
              ),
            ),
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
                        builder: (_) =>
                            PimbiBreakPage(longBreak: longBreak),
                      ),
                    );
                  }
                },
                child: const Text('Iniciar pausa'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _abandon() {
    ticker?.cancel();
    PimbiFocusLock.set(false);

    setState(() {
      running = false;
      deadline = null;
      seconds = total;
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Center(
        child: CircularProgressIndicator(color: pimbiRed),
      );
    }

    final clock =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - 32,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 260,
                  height: 260,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: total == 0 ? 0 : 1 - seconds / total,
                          strokeWidth: 7,
                          strokeCap: StrokeCap.round,
                          backgroundColor: const Color(0xFFFFDADA),
                          color: pimbiRed,
                        ),
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            clock,
                            style: const TextStyle(
                              fontSize: 52,
                              color: Color(0xFF222222),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            running
                                ? 'Bons estudos! 💪'
                                : 'Foque no que importa!',
                          ),
                        ],
                      ),
                      Positioned(
                        top: -40,
                        child: Image.asset(
                          'assets/images/apple-pimbi-happy-abu.png',
                          width: 65,
                          height: 65,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                ValueListenableBuilder<int>(
                  valueListenable: PimbiStore.cycleNotifier,
                  builder: (context, currentCycle, _) => Text(
                    'Ciclo $currentCycle de 4  •  Meta de hoje: 4',
                    style: const TextStyle(color: Colors.black54),
                  ),
                ),
                const SizedBox(height: 34),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _action(Icons.refresh, 'Abandonar', _abandon),
                    FloatingActionButton.large(
                      heroTag: 'pimbi_timer_$key',
                      backgroundColor: running
                          ? pimbiRed
                          : const Color(0xFF28B65B),
                      foregroundColor: Colors.white,
                      onPressed: running ? _pause : _start,
                      child: Icon(
                        running
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 42,
                      ),
                    ),
                    _action(
                      Icons.skip_next,
                      'Pular',
                      () {
                        if (running) _finish();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _action(
    IconData icon,
    String text,
    VoidCallback function,
  ) =>
      InkWell(
        onTap: function,
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              Icon(icon, color: pimbiRed, size: 26),
              Text(text, style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
      );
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
  void initState() {
    super.initState();
    _load();
  }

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
      if (!mounted) {
        t.cancel();
        return;
      }

      if (seconds <= 1) {
        t.cancel();

        setState(() {
          seconds = 0;
          running = false;
        });

        await PimbiFocusLock.alert();

        await PimbiStore.record(
          widget.longBreak ? 'Pausa longa' : 'Pausa curta',
          (totalSeconds / 60).ceil(),
        );

        PimbiFocusLock.set(false);

        if (mounted) setState(() {});
      } else {
        setState(() => seconds--);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    PimbiFocusLock.set(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

    final progress =
        totalSeconds == 0 ? 0.0 : 1 - seconds / totalSeconds;

    final completed = seconds == 0;
    final title = widget.longBreak ? 'Pausa longa' : 'Pausa curta';

    return PopScope(
      canPop: !PimbiFocusLock.locked.value,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFEFE),
        appBar: AppBar(
          automaticallyImplyLeading: !PimbiFocusLock.locked.value,
          title: Text(
            title,
            style: const TextStyle(
              color: Color(0xFF222222),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 32,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 12),
                      Text(
                        completed
                            ? 'Pausa concluída! 🎉'
                            : running
                                ? 'Aproveite esse momento!'
                                : 'Hora de respirar um pouco',
                        style: const TextStyle(
                          color: Color(0xFF222222),
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.longBreak
                            ? 'Você merece esse tempo para recarregar.'
                            : 'Afaste-se um pouquinho da tela e descanse.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 38),
                      SizedBox(
                        width: 260,
                        height: 260,
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            SizedBox.expand(
                              child: CircularProgressIndicator(
                                value: progress,
                                strokeWidth: 7,
                                strokeCap: StrokeCap.round,
                                backgroundColor:
                                    const Color(0xFFFFDADA),
                                color: pimbiRed,
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  clock,
                                  style: const TextStyle(
                                    fontSize: 52,
                                    color: Color(0xFF222222),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  running
                                      ? 'Pausa em andamento'
                                      : 'Tempo de descanso',
                                ),
                              ],
                            ),
                            Positioned(
                              top: -40,
                              child: Image.asset(
                                'assets/images/apple-pimbi-happy-abu.png',
                                width: 65,
                                height: 65,
                                errorBuilder: (_, __, ___) =>
                                    const Text(
                                  '🍎',
                                  style: TextStyle(fontSize: 42),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        widget.longBreak ? 'Pausa longa' : 'Pausa curta',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 34),
                      if (completed)
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: () {
                              PimbiFocusLock.set(false);
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: pimbiRed,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text('Voltar ao foco'),
                          ),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            SizedBox(
                              width: 76,
                              child: TextButton(
                                onPressed: running
                                    ? null
                                    : () {
                                        PimbiFocusLock.set(false);
                                        Navigator.pop(context);
                                      },
                                child: const Text(
                                  'Voltar',
                                  style: TextStyle(
                                    color: pimbiRed,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                            FloatingActionButton.large(
                              heroTag: 'pimbi_break_timer',
                              backgroundColor: running
                                  ? pimbiRed
                                  : const Color(0xFF28B65B),
                              foregroundColor: Colors.white,
                              onPressed: _toggle,
                              child: Icon(
                                running
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 42,
                              ),
                            ),
                            SizedBox(
                              width: 76,
                              child: TextButton(
                                onPressed: () {
                                  timer?.cancel();
                                  PimbiFocusLock.set(false);

                                  setState(() {
                                    seconds = 0;
                                    running = false;
                                  });
                                },
                                child: const Text(
                                  'Pular',
                                  style: TextStyle(
                                    color: pimbiRed,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
