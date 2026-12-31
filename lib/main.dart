import 'package:flutter/material.dart';

import 'screens/add_report.dart';
import 'screens/attention.dart';
import 'screens/chat.dart';
import 'screens/insights.dart';
import 'screens/markers.dart';
import 'screens/overview.dart';
import 'screens/people.dart';
import 'screens/reports.dart';
import 'screens/settings.dart';
import 'brand.dart';
import 'lock.dart';
import 'store.dart';
import 'theme.dart';

final store = Store();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  store.load();
  runApp(const MedfolioApp());
}

class MedfolioApp extends StatelessWidget {
  const MedfolioApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'medfolio',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: store.themeMode,
          home: const LockGate(child: Shell()),
        ),
      );
}

class TabDef {
  final String label;
  final IconData icon, active;
  const TabDef(this.label, this.icon, this.active);
}

const kTabs = [
  TabDef('Overview', Icons.dashboard_outlined, Icons.dashboard),
  TabDef('Attention', Icons.warning_amber_outlined, Icons.warning_amber),
  TabDef('Markers', Icons.bar_chart_outlined, Icons.bar_chart),
  TabDef('AI insights', Icons.auto_awesome_outlined, Icons.auto_awesome),
  TabDef('Records', Icons.folder_outlined, Icons.folder),
];

/// Tab controller shared with screens so they can switch tabs.
class Nav {
  static final tab = ValueNotifier<int>(0);
  static final cat = ValueNotifier<String>('All');
  static void go(int i) => tab.value = i;
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  static Future<void> openAdd(BuildContext c) =>
      Navigator.of(c).push(MaterialPageRoute(builder: (_) => const AddReportScreen()));
  static Future<void> openChat(BuildContext c, [String? q]) =>
      Navigator.of(c).push(MaterialPageRoute(builder: (_) => ChatScreen(initial: q)));
  static Future<void> openSettings(BuildContext c) =>
      Navigator.of(c).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 1100, phone = w < 600;
    return ListenableBuilder(
      listenable: Listenable.merge([store, Nav.tab]),
      builder: (context, _) {
        final i = Nav.tab.value;
        final b = context.bw;
        final nFlag = store.flagged.length, nRep = store.reports.length;
        Widget badge(int n, Widget icon) => n == 0
            ? icon
            : Badge(label: Text('$n'), backgroundColor: b.bad, textColor: Colors.white, child: icon);
        final pages = const [OverviewScreen(), AttentionScreen(), MarkersScreen(), InsightsScreen(), ReportsScreen()];
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 64,
            titleSpacing: 20,
            title: Row(children: [
              const MedfolioLogo(size: 30),
              const SizedBox(width: 10),
              if (!phone && !(wide && w < 1400)) ...[const Text('medfolio'), const SizedBox(width: 16)],
              PersonSwitcher(compact: phone || (wide && w < 1400)),
              if (wide) ...[
                const SizedBox(width: 20),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _TopTabs(current: i, flagged: nFlag, reports: nRep),
                  ),
                ),
              ],
            ]),
            actions: [
              if (!phone)
                IconButton(
                tooltip: 'Ask AI',
                onPressed: () => openChat(context),
                icon: const Icon(Icons.auto_awesome),
              ),
              IconButton(
                tooltip: 'Settings',
                onPressed: () => openSettings(context),
                icon: const Icon(Icons.settings_outlined),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12, left: 4),
                child: wide
                    ? FilledButton.icon(
                        onPressed: () => openAdd(context), icon: const Icon(Icons.add), label: const Text('Add record'))
                    : IconButton.filled(
                        tooltip: 'Add record',
                        style: IconButton.styleFrom(backgroundColor: context.cs.onSurface),
                        onPressed: () => openAdd(context),
                        icon: Icon(Icons.add, color: context.cs.surface)),
              ),
            ],
          ),
          body: !store.loaded
              ? const Center(child: CircularProgressIndicator())
              : IndexedStack(index: i, children: pages),
          bottomNavigationBar: wide
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: b.line, width: 2))),
                  child: NavigationBar(
                    selectedIndex: i,
                    onDestinationSelected: Nav.go,
                    destinations: [
                      for (var k = 0; k < kTabs.length; k++)
                        NavigationDestination(
                          icon: badge(k == 1 ? nFlag : (k == 4 ? nRep : 0), Icon(kTabs[k].icon)),
                          selectedIcon: badge(k == 1 ? nFlag : (k == 4 ? nRep : 0), Icon(kTabs[k].active)),
                          label: kTabs[k].label,
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class _TopTabs extends StatelessWidget {
  final int current, flagged, reports;
  const _TopTabs({required this.current, required this.flagged, required this.reports});
  @override
  Widget build(BuildContext context) {
    final b = context.bw, ink = context.cs.onSurface, bg = context.cs.surface;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: b.panel,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: b.line, width: 2),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var k = 0; k < kTabs.length; k++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Material(
              color: k == current ? ink : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => Nav.go(k),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(k == current ? kTabs[k].active : kTabs[k].icon,
                        size: 18, color: k == current ? bg : b.mute),
                    const SizedBox(width: 6),
                    Text(kTabs[k].label,
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700, color: k == current ? bg : b.mute)),
                    if ((k == 1 && flagged > 0) || (k == 4 && reports > 0)) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                            color: k == current ? b.bad : b.pink, borderRadius: BorderRadius.circular(999)),
                        child: Text('${k == 1 ? flagged : reports}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: k == current ? Colors.white : b.bad)),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
