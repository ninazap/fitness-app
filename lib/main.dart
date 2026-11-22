import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'ui/home_shell.dart';
import 'ui/onboarding.dart';
import 'ui/theme.dart';

void main() {
  runApp(const TvoyTrenerApp());
}

class TvoyTrenerApp extends StatefulWidget {
  const TvoyTrenerApp({super.key});

  @override
  State<TvoyTrenerApp> createState() => _TvoyTrenerAppState();
}

class _TvoyTrenerAppState extends State<TvoyTrenerApp> with WidgetsBindingObserver {
  late final AppState _state;
  late final Future<void> _init;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state = AppState();
    _init = _state.init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _state.flush();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: _state,
      child: MaterialApp(
        title: 'Твой тренер',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: FutureBuilder<void>(
          future: _init,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const _Splash();
            }
            return Consumer<AppState>(
              builder: (context, app, _) {
                if (!app.onboarded) return const OnboardingScreen();
                return const HomeShell();
              },
            );
          },
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.fitness_center, size: 56, color: AppColors.primary),
            SizedBox(height: 16),
            Text('Твой тренер', style: h1),
            SizedBox(height: 8),
            Text('Загрузка данных…', style: secondary),
          ],
        ),
      ),
    );
  }
}
