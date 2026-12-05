import 'package:pimbi/components/app_notification.dart';
import 'package:pimbi/pages/app_features.dart';
import 'package:flutter/material.dart';

const _red = Color(0xFFFF2028);

class InicioPage extends StatefulWidget {
  const InicioPage({super.key});

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _section = 0;
  bool _notificationShown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_notificationShown) return;
    if (ModalRoute.of(context)?.settings.arguments == true) {
      _notificationShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showAppNotification(
            context,
            type: NotificationType.success,
            message: 'Login realizado com sucesso!',
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Pimbi', 'Estatísticas', 'Histórico', 'Configurações'];
    return DefaultTabController(
      length: 3,
      initialIndex: 0,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: const Color(0xFFFFFEFE),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: _section == 0
              ? Image.asset(
                  'assets/images/pimbi-logo-escrita.png',
                  width: 88,
                  height: 54,
                  fit: BoxFit.contain,
                )
              : Text(
                  titles[_section],
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
          leading: IconButton(
            icon: const Icon(Icons.menu, color: Colors.black),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          actions: [
            IconButton(
              tooltip: 'Estatísticas',
              icon: const Icon(Icons.bar_chart, color: Colors.black),
              onPressed: () => setState(() => _section = 1),
            ),
          ],
          bottom: _section == 0
              ? const TabBar(
                  indicatorColor: _red,
                  labelColor: _red,
                  unselectedLabelColor: Color(0xFF555555),
                  tabs: [
                    Tab(text: 'Pomodoro'),
                    Tab(text: 'Curto'),
                    Tab(text: 'Longo'),
                  ],
                )
              : null,
        ),
        drawer: Drawer(
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 24),
                Image.asset(
                  'assets/images/pimbi-logo-escrita.png',
                  width: 130,
                ),
                const SizedBox(height: 20),
                _drawerItem(Icons.timer_outlined, 'Início', 0),
                _drawerItem(Icons.bar_chart, 'Estatísticas', 1),
                _drawerItem(Icons.history, 'Histórico', 2),
                _drawerItem(Icons.settings_outlined, 'Configurações', 3),
                const Spacer(),
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'Foque. Trabalhe. Conquiste.',
                    style: TextStyle(color: Colors.black45),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: _section == 0
            ? const TabBarView(
                children: [
                  PimbiTimerPage(mode: 'Pomodoro'),
                  PimbiTimerPage(mode: 'Curto'),
                  PimbiTimerPage(mode: 'Longo'),
                ],
              )
            : _section == 1
                ? const PimbiStatsPage()
                : _section == 2
                    ? const PimbiHistoryPage()
                    : const PimbiSettingsPage(),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _section,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: _red,
          unselectedItemColor: const Color(0xFF777777),
          selectedFontSize: 11,
          unselectedFontSize: 11,
          onTap: (index) => setState(() => _section = index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Início',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart),
              label: 'Estatísticas',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history),
              label: 'Histórico',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              label: 'Configurações',
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerItem(IconData icon, String title, int index) => ListTile(
        leading: Icon(
          icon,
          color: _section == index ? _red : Colors.black54,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: _section == index ? _red : Colors.black87,
          ),
        ),
        onTap: () {
          Navigator.pop(context);
          setState(() => _section = index);
        },
      );
}
