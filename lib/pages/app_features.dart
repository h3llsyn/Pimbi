
import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pimbi/services/supabase_service.dart';
import 'package:pimbi/pages/perfil.dart';

const pimbiRed = Color(0xFFFF2028);

// ======================================================
// ARMAZENAMENTO
// ======================================================

class PimbiStore {
  static final ValueNotifier<int> cycleNotifier = ValueNotifier<int>(1);

  static Future<List<Map<String, dynamic>>> history() async {
    if (PimbiSupabase.isSignedIn) {
      try {
        return await PimbiSupabase.history();
      } catch (_) {
        // Keep the app usable offline using the local cache.
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final historyKey = PimbiSupabase.user == null
        ? 'pimbi_history'
        : 'pimbi_history_${PimbiSupabase.user!.id}';
    try {
      final decoded = jsonDecode(prefs.getString(historyKey) ?? '[]') as List;
      return decoded.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  static Future<void> record(String type, int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    final items = await _localHistory();
    final entry = {
      'type': type,
      'minutes': minutes,
      'date': DateTime.now().toIso8601String(),
    };
    items.insert(0, entry);
    final historyKey = PimbiSupabase.user == null
        ? 'pimbi_history'
        : 'pimbi_history_${PimbiSupabase.user!.id}';
    await prefs.setString(historyKey, jsonEncode(items.take(300).toList()));

    if (PimbiSupabase.isSignedIn) {
      try {
        await PimbiSupabase.recordSession(type, minutes);
      } catch (_) {
        // The local copy remains available if the connection is interrupted.
      }
    }
  }

  static Future<List<Map<String, dynamic>>> _localHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyKey = PimbiSupabase.user == null
        ? 'pimbi_history'
        : 'pimbi_history_${PimbiSupabase.user!.id}';
    try {
      final decoded = jsonDecode(prefs.getString(historyKey) ?? '[]') as List;
      return decoded.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  static Future<int> getTime(String key, int fallback) async {
    final prefs = await SharedPreferences.getInstance();
    if (PimbiSupabase.isSignedIn) {
      try {
        final cloudValue = await PimbiSupabase.getTimerMinutes(key);
        if (cloudValue != null) {
          await prefs.setInt('pimbi_$key', cloudValue);
          return cloudValue;
        }
      } catch (_) {
        // Use the last locally saved value while offline.
      }
    }
    return prefs.getInt('pimbi_$key') ?? fallback;
  }

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static Future<int> getCycle() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = PimbiSupabase.user?.id ?? 'guest';
    final dateKey = 'pimbi_cycle_date_$userId';
    final cycleKey = 'pimbi_cycle_$userId';
    final today = _todayKey();
    if (prefs.getString(dateKey) != today) {
      await prefs.setString(dateKey, today);
      await prefs.setInt(cycleKey, 1);
      cycleNotifier.value = 1;
      return 1;
    }
    final value = (prefs.getInt(cycleKey) ?? 1).clamp(1, 4);
    cycleNotifier.value = value;
    return value;
  }

  static Future<void> setCycle(int value) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = PimbiSupabase.user?.id ?? 'guest';
    final nextValue = value.clamp(1, 4);
    await prefs.setInt('pimbi_cycle_$userId', nextValue);
    await prefs.setString('pimbi_cycle_date_$userId', _todayKey());
    cycleNotifier.value = nextValue;
  }

  static Future<bool> getSoundsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('pimbi_sounds') ?? true;
  }

  static Future<void> setSoundsEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pimbi_sounds', value);
  }

  static AudioPlayer? _finishPlayer;

  /// Toca o som de fim de timer (assets/audio/pimbi_pomodoro_complete.wav).
  static Future<void> playFinishSound() async {
    try {
      await _finishPlayer?.dispose();
      final player = AudioPlayer();
      _finishPlayer = player;
      player.onPlayerComplete.listen((_) {
        player.dispose();
        if (identical(_finishPlayer, player)) _finishPlayer = null;
      });
      await player.play(AssetSource('audio/pimbi_pomodoro_complete.wav'));
    } catch (_) {
      // Falha de áudio não deve quebrar o fluxo do timer.
    }
  }

  static Future<void> notifyTimerFinished() async {
    await HapticFeedback.vibrate();
    if (await getSoundsEnabled()) {
      await playFinishSound();
    }
  }

  static Future<void> setTime(String key, int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('pimbi_$key', value);
    if (PimbiSupabase.isSignedIn) {
      try {
        await PimbiSupabase.setTimerMinutes(key, value);
      } catch (_) {
        // The local value is retained and can be used offline.
      }
    }
  }
}

// ======================================================
// TIMER POMODORO
// ======================================================

class PimbiTimerPage extends StatefulWidget {
  final String mode;

  const PimbiTimerPage({
    super.key,
    required this.mode,
  });

  @override
  State<PimbiTimerPage> createState() => _PimbiTimerPageState();
}

class _PimbiTimerPageState extends State<PimbiTimerPage>
    with WidgetsBindingObserver {
  Timer? ticker;

  int seconds = 1500;
  int total = 1500;
  int cycle = 1;

  bool running = false;
  bool ready = false;

  DateTime? deadline;

  String get key {
    if (widget.mode == 'Curto') return 'short';
    if (widget.mode == 'Longo') return 'long';
    return 'pomodoro';
  }

  String get label {
    if (key == 'short') return 'Foco curto';
    if (key == 'long') return 'Foco longo';
    return 'Pomodoro';
  }

  int get fallback {
    if (key == 'short') return 5;
    if (key == 'long') return 15;
    return 25;
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      PimbiStore.getTime(key, fallback),
      PimbiStore.getCycle(),
    ]);
    final minutes = results[0];
    final savedCycle = results[1];

    if (!mounted) return;

    setState(() {
      total = minutes * 60;
      seconds = total;
      cycle = savedCycle;
      ready = true;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && running) {
      _tick();
    }
  }

  void _tick() {
    if (deadline == null || !running) return;

    final left = deadline!.difference(DateTime.now()).inSeconds;

    if (left <= 0) {
      _finish();
    } else if (mounted) {
      setState(() {
        seconds = left;
      });
    }
  }

  void _start() {
    if (seconds <= 0) return;

    setState(() {
      running = true;
      deadline = DateTime.now().add(
        Duration(seconds: seconds),
      );
    });

    ticker?.cancel();

    ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _tick(),
    );
  }

  void _pause() {
    if (!running) return;

    final currentDeadline = deadline;

    ticker?.cancel();

    if (currentDeadline != null) {
      final left = currentDeadline
          .difference(DateTime.now())
          .inSeconds;

      seconds = left.clamp(0, total);
    }

    setState(() {
      running = false;
      deadline = null;
    });
  }

  Future<void> _finish({bool notify = true}) async {
    if (!running) return;

    ticker?.cancel();
    if (notify) await PimbiStore.notifyTimerFinished();

    final focus = key == 'pomodoro';
    final longBreak = cycle >= 4;

    final elapsed = total - seconds;

    setState(() {
      running = false;
      deadline = null;
      seconds = 0;
    });

    await PimbiStore.record(
      label,
      (elapsed / 60).ceil(),
    );

    if (!mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/apple-pimbi-bracinhos.png',
                height: 100,
                errorBuilder: (_, __, ___) {
                  return const Text(
                    '🍎',
                    style: TextStyle(fontSize: 60),
                  );
                },
              ),

              const SizedBox(height: 10),

              Text(
                focus
                    ? 'Pomodoro concluído! 🎉'
                    : 'Pausa finalizada!',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 19,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                focus
                    ? 'Hora de fazer uma pausa.'
                    : 'Pronto para voltar ao foco?',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 18),

              Text(
                'Tempo registrado: ${(elapsed / 60).ceil()} min',
              ),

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

                    if (focus) {
                      if (cycle >= 4) {
                        cycle = 1;
                      } else {
                        cycle++;
                      }
                      PimbiStore.setCycle(cycle);

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PimbiBreakPage(
                            longBreak: longBreak,
                          ),
                        ),
                      );
                    } else {
                      setState(() {
                        seconds = total;
                      });
                    }
                  },
                  child: Text(
                    focus
                        ? 'Iniciar pausa'
                        : 'Voltar ao foco',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _abandon() {
    ticker?.cancel();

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
        child: CircularProgressIndicator(
          color: pimbiRed,
        ),
      );
    }

    final mins = (seconds ~/ 60)
        .toString()
        .padLeft(2, '0');

    final secs = (seconds % 60)
        .toString()
        .padLeft(2, '0');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 20),

          SizedBox(
            width: 260,
            height: 260,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: total == 0
                        ? 0
                        : 1 - seconds / total,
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
                      '$mins:$secs',
                      style: const TextStyle(
                        fontSize: 52,
                        color: Color(0xFF222222),
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      running
                          ? 'Bons estudos! 💪'
                          : key == 'pomodoro'
                              ? 'Foque no que importa!'
                              : 'Relaxe um pouco!',
                    ),
                  ],
                ),

                Positioned(
                  top: -22,
                  child: Image.asset(
                    'assets/images/apple-pimbi-happy-abu.png',
                    width: 58,
                    height: 58,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          Text(
            'Ciclo $cycle de 4  •  Meta de hoje: 4',
            style: const TextStyle(
              color: Colors.black54,
            ),
          ),

          const SizedBox(height: 34),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _action(
                Icons.refresh,
                'Abandonar',
                _abandon,
              ),

              SizedBox(
                width: 62,
                height: 62,
                child: FloatingActionButton(
                  heroTag: 'pimbi_timer_$key',
                  backgroundColor: running
                      ? pimbiRed
                      : const Color(0xFF70C98B),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  onPressed: running ? _pause : _start,
                  child: Icon(
                    running
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 30,
                  ),
                ),
              ),

              _action(
                Icons.skip_next,
                'Pular',
                () {
                  if (running) {
                    _finish(notify: false);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(
    IconData icon,
    String text,
    VoidCallback function,
  ) {
    return InkWell(
      onTap: function,
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            Icon(
              icon,
              color: pimbiRed,
              size: 26,
            ),
            Text(
              text,
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================
// TELA DE PAUSA
// ======================================================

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
    final minutes = await PimbiStore.getTime(widget.longBreak ? 'long' : 'short', widget.longBreak ? 15 : 5);
    if (!mounted) return;
    setState(() { totalSeconds = minutes * 60; seconds = totalSeconds; });
  }

  void _toggle() {
    if (seconds == 0) return;
    if (running) { timer?.cancel(); setState(() => running = false); return; }
    setState(() => running = true);
    timer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) { t.cancel(); return; }
      if (seconds <= 1) {
        t.cancel();
        setState(() { seconds = 0; running = false; });
        await PimbiStore.notifyTimerFinished();
        await PimbiStore.record(widget.longBreak ? 'Pausa longa' : 'Pausa curta', (totalSeconds / 60).ceil());
      } else { setState(() => seconds--); }
    });
  }

  @override
  void dispose() { timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final clock = '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    final progress = totalSeconds == 0 ? 0.0 : 1 - seconds / totalSeconds;
    final title = widget.longBreak ? 'Pausa longa' : 'Pausa curta';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white, foregroundColor: const Color(0xFF252525), elevation: 0),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        child: Column(children: [
          const Spacer(),
          Container(width: 76, height: 76,
            decoration: const BoxDecoration(color: Color(0xFFFFF0EF), shape: BoxShape.circle),
            child: Center(child: Text(widget.longBreak ? '🌿' : '☕', style: const TextStyle(fontSize: 36)))),
          const SizedBox(height: 18),
          Text(seconds == 0 ? 'Pausa concluída!' : 'Respire um pouquinho',
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: Color(0xFF292929))),
          const SizedBox(height: 8),
          Text(widget.longBreak ? 'Você merece esse momento para recarregar.' : 'Afaste-se um pouco da tela e descanse.',
            textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, fontSize: 14)),
          const SizedBox(height: 34),
          SizedBox(width: 250, height: 250, child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CircularProgressIndicator(value: progress, strokeWidth: 9,
              strokeCap: StrokeCap.round, color: pimbiRed, backgroundColor: const Color(0xFFFFE4E4))),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(clock, style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w600, color: Color(0xFF252525))),
              const SizedBox(height: 4),
              Text(running ? 'Aproveite a pausa' : 'Tempo de descanso', style: const TextStyle(color: Colors.black45, fontSize: 13)),
            ]),
            Positioned(top: 0, child: Image.asset('assets/images/apple-pimbi-happy-abu.png', width: 48, height: 48,
              errorBuilder: (_, __, ___) => const SizedBox.shrink())),
          ])),
          const Spacer(),
          SizedBox(
            width: 190,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: seconds == 0 ? () => Navigator.pop(context) : _toggle,
              icon: Icon(
                seconds == 0
                    ? Icons.check_rounded
                    : running
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                size: 20,
              ),
              label: Text(
                seconds == 0
                    ? 'Concluído'
                    : running
                        ? 'Pausar'
                        : 'Iniciar pausa',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: pimbiRed,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(onPressed: () => Navigator.pop(context),
            child: const Text('Voltar para o foco', style: TextStyle(color: pimbiRed, fontWeight: FontWeight.w600))),
        ]),
      )),
    );
  }
}

// ESTATÍSTICAS
// ======================================================

class PimbiStatsPage extends StatefulWidget {
  const PimbiStatsPage({super.key});

  @override
  State<PimbiStatsPage> createState() => _PimbiStatsPageState();
}

class _PimbiStatsPageState extends State<PimbiStatsPage> {
  List<Map<String, dynamic>> items = [];
  String period = 'Dia';

  DateTime? _sessionDate(Map<String, dynamic> item) {
    final raw = item['date']?.toString();
    if (raw == null || raw.isEmpty) return null;
    final parsed = DateTime.tryParse(raw);
    return parsed?.toLocal();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final history = await PimbiStore.history();
    if (mounted) setState(() => items = history);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final monthStart = DateTime(now.year, now.month, 1);
    final nextPeriodStart = period == 'Dia'
        ? today.add(const Duration(days: 1))
        : period == 'Semana'
            ? weekStart.add(const Duration(days: 7))
            : DateTime(now.year, now.month + 1, 1);
    final periodStart = period == 'Dia'
        ? today
        : period == 'Semana'
            ? weekStart
            : monthStart;

    final data = items.where((item) {
      final date = _sessionDate(item);
      return date != null &&
          !date.isBefore(periodStart) &&
          date.isBefore(nextPeriodStart);
    }).toList();

    final focusSessions = data
        .where((item) => const ['Pomodoro', 'Foco curto', 'Foco longo']
            .contains(item['type']?.toString()))
        .toList();
    final focused = focusSessions.fold<int>(
      0,
      (total, item) => total + ((item['minutes'] as num?)?.toInt() ?? 0),
    );
    final cycles = focusSessions.length;

    const labels = ['00h', '04h', '08h', '12h', '16h', '20h'];
    final counts = List<int>.generate(6, (index) {
      return focusSessions.where((item) {
        final date = _sessionDate(item);
        if (date == null) return false;
        return date.hour >= index * 4 && date.hour < (index + 1) * 4;
      }).length;
    });
    final maxCount = counts.fold<int>(0, (maxValue, value) =>
        value > maxValue ? value : maxValue);

    return RefreshIndicator(
      color: pimbiRed,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Dia', label: Text('Dia')),
              ButtonSegment(value: 'Semana', label: Text('Semana')),
              ButtonSegment(value: 'Mês', label: Text('Mês')),
            ],
            selected: {period},
            onSelectionChanged: (value) {
              if (value.isEmpty) return;
              setState(() => period = value.first);
            },
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              period == 'Dia'
                  ? 'Hoje · ${_formatDate(today)}'
                  : period == 'Semana'
                      ? '${_formatDate(weekStart)} – ${_formatDate(weekStart.add(const Duration(days: 6)))}'
                      : '${_monthName(now.month)} de ${now.year}',
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Visão geral', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Row(
            children: [
              _metric('Ciclos', cycles.toString()),
              const SizedBox(width: 8),
              _metric('Foco total', '$focused min'),
              const SizedBox(width: 8),
              _metric('Sessões', data.length.toString()),
            ],
          ),
          const SizedBox(height: 30),
          const Text('Foco por horário', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text(
            'Horário local · apenas sessões de Pomodoro',
            style: TextStyle(color: Colors.black54, fontSize: 11),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(6, (index) {
                final count = counts[index];
                final height = maxCount == 0
                    ? 5.0
                    : (count / maxCount * 120).clamp(5.0, 120.0).toDouble();
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(count.toString(), style: const TextStyle(fontSize: 10)),
                    const SizedBox(height: 4),
                    Container(
                      width: 25,
                      height: height,
                      decoration: BoxDecoration(
                        color: pimbiRed,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(labels[index], style: const TextStyle(fontSize: 10)),
                  ],
                );
              }),
            ),
          ),
          if (data.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Center(
                child: Text(
                  'Nenhuma sessão neste período ainda.',
                  style: TextStyle(color: Colors.black54),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

  String _monthName(int month) => const [
    'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
    'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
  ][month - 1];

  Widget _metric(String title, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFEEEEEE)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(title, style: const TextStyle(fontSize: 10)),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================
// HISTÓRICO
// ======================================================

class PimbiHistoryPage extends StatefulWidget {
  const PimbiHistoryPage({super.key});

  @override
  State<PimbiHistoryPage> createState() =>
      _PimbiHistoryPageState();
}

class _PimbiHistoryPageState extends State<PimbiHistoryPage> {
  List<Map<String, dynamic>> items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final history = await PimbiStore.history();

    if (mounted) {
      setState(() {
        items = history;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: pimbiRed,
      onRefresh: _load,
      child: items.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 140),

                Icon(
                  Icons.history,
                  size: 55,
                  color: Colors.black26,
                ),

                SizedBox(height: 12),

                Center(
                  child: Text(
                    'Suas sessões aparecerão aqui',
                  ),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(18),
              children: items.map((item) {
                final date = DateTime.tryParse(item['date'].toString())?.toLocal() ?? DateTime.now();

                final now = DateTime.now();

                final today = date.year == now.year &&
                    date.month == now.month &&
                    date.day == now.day;

                final time =
                    '${date.hour.toString().padLeft(2, '0')}:'
                    '${date.minute.toString().padLeft(2, '0')}';

                final formattedDate =
                    '${date.day.toString().padLeft(2, '0')}/'
                    '${date.month.toString().padLeft(2, '0')}';

                return Card(
                  elevation: 0,
                  child: ListTile(
                    leading: Text(
                      item['type'] == 'Pomodoro'
                          ? '🍎'
                          : '☕',
                      style: const TextStyle(fontSize: 24),
                    ),

                    title: Text(
                      item['type'].toString(),
                    ),

                    subtitle: Text(
                      '${item['minutes']} min',
                    ),

                    trailing: Text(
                      today ? 'Hoje · $time' : formattedDate,
                    ),
                  ),
                );
              }).toList(),
            ),
    );
  }
}

// ======================================================
// CONFIGURAÇÕES
// ======================================================

class PimbiSettingsPage extends StatefulWidget {
  const PimbiSettingsPage({super.key});

  @override
  State<PimbiSettingsPage> createState() =>
      _PimbiSettingsPageState();
}

class _PimbiSettingsPageState extends State<PimbiSettingsPage> {
  int pomodoro = 25;
  int short = 5;
  int long = 15;

  bool sounds = true;
  bool reminders = true;
  String displayName = 'Olá!';
  String? avatarUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await PimbiStore.getTime('pomodoro', 25);
    final b = await PimbiStore.getTime('short', 5);
    final c = await PimbiStore.getTime('long', 15);
    final soundEnabled = await PimbiStore.getSoundsEnabled();
    Map<String, dynamic>? profile;
    try { profile = await PimbiSupabase.getProfile(); } catch (_) {}
    if (!mounted) return;
    setState(() {
      pomodoro = a; short = b; long = c; sounds = soundEnabled;
      final savedName = profile?['display_name']?.toString().trim() ?? '';
      final authName = PimbiSupabase.user?.userMetadata?['full_name']?.toString().trim() ?? '';
      final emailName = PimbiSupabase.user?.email?.split('@').first.trim() ?? '';
      displayName = savedName.isNotEmpty
          ? savedName
          : authName.isNotEmpty
              ? authName
              : emailName.isNotEmpty
                  ? emailName
                  : 'Olá';
      avatarUrl = profile?['avatar_signed_url']?.toString();
    });
  }

  Widget _duration(
    String label,
    int value,
    ValueChanged<int> change,
    String key,
  ) {
    return ListTile(
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: value > 1
                ? () {
                    final newValue = value - 1;

                    change(newValue);
                    PimbiStore.setTime(key, newValue);
                  }
                : null,
            icon: const Icon(
              Icons.remove_circle_outline,
              color: pimbiRed,
            ),
          ),

          Text('$value min'),

          IconButton(
            onPressed: value < 120
                ? () {
                    final newValue = value + 1;

                    change(newValue);
                    PimbiStore.setTime(key, newValue);
                  }
                : null,
            icon: const Icon(
              Icons.add_circle_outline,
              color: pimbiRed,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Card(
          color: const Color(0xFFFFF3F2),
          elevation: 0,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            leading: CircleAvatar(
              radius: 27,
              backgroundColor: Colors.white,
              child: avatarUrl == null || avatarUrl!.isEmpty
                  ? const Text('🍎', style: TextStyle(fontSize: 25))
                  : ClipOval(
                      child: Image.network(
                        avatarUrl!,
                        width: 54,
                        height: 54,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.person,
                          color: pimbiRed,
                          size: 30,
                        ),
                      ),
                    ),
            ),
            title: Text('Olá, $displayName!', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(PimbiSupabase.user?.email ?? 'Continue focando!'),
            trailing: const Icon(Icons.chevron_right, color: pimbiRed),
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const PerfilPage()));
              await _load();
            },
          ),
        ),

        const SizedBox(height: 20),

        const Text(
          'Tempos',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),

        Card(
          elevation: 0,
          child: Column(
            children: [
              _duration(
                'Pomodoro',
                pomodoro,
                (value) => setState(() {
                  pomodoro = value;
                }),
                'pomodoro',
              ),

              const Divider(height: 1),

              _duration(
                'Pausa curta',
                short,
                (value) => setState(() {
                  short = value;
                }),
                'short',
              ),

              const Divider(height: 1),

              _duration(
                'Pausa longa',
                long,
                (value) => setState(() {
                  long = value;
                }),
                'long',
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        const Text(
          'Notificações',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),

        Card(
          elevation: 0,
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Sons'),
                secondary: const Icon(
                  Icons.notifications_none,
                ),
                activeColor: pimbiRed,
                value: sounds,
                onChanged: (value) {
                  setState(() { sounds = value; });
                  PimbiStore.setSoundsEnabled(value);
                },
              ),

              SwitchListTile(
                title: const Text('Lembretes'),
                secondary: const Icon(Icons.alarm),
                activeColor: pimbiRed,
                value: reminders,
                onChanged: (value) {
                  setState(() {
                    reminders = value;
                  });
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        const Text(
          'Conta e aplicativo',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),

        Card(
          elevation: 0,
          color: const Color(0xFFFFF8F7),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFF5E8E6)),
          ),
          child: Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE8E6),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.info_outline_rounded, color: pimbiRed),
                ),
                title: const Text(
                  'Sobre o Pimbi',
                  style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF333333)),
                ),
                subtitle: const Text(
                  'Conheça o aplicativo e sua versão',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.black38),
                onTap: () {
                  showAboutDialog(
                    context: context,
                    applicationName: 'Pimbi',
                    applicationVersion: '1.0.0',
                    applicationLegalese: 'Foque. Trabalhe. Conquiste. 🍎',
                  );
                },
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 1, color: Color(0xFFF0E3E1)),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE8E6),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.logout_rounded, color: pimbiRed),
                ),
                title: const Text(
                  'Sair da conta',
                  style: TextStyle(fontWeight: FontWeight.w600, color: pimbiRed),
                ),
                subtitle: const Text(
                  'Encerrar sua sessão neste dispositivo',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.black38),
                onTap: () async {
                  final shouldSignOut = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      title: const Text('Sair da conta?'),
                      content: const Text('Você precisará entrar novamente para acessar seu perfil.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('Cancelar', style: TextStyle(color: Colors.black54)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('Sair', style: TextStyle(color: pimbiRed, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  );
                  if (shouldSignOut != true) return;
                  await PimbiSupabase.signOut();
                  if (!context.mounted) return;
                  Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
