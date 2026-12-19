import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine/croupier.dart';
import 'engine/lingo.dart';
import 'kit/audio_service.dart';
import 'kit/ui_kit.dart';
import 'minted/prop.dart';
import 'screens/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const PlinkoDropApp());
}

class PlinkoDropApp extends StatefulWidget {
  const PlinkoDropApp({super.key, this.home});
  final Widget? home;

  @override
  State<PlinkoDropApp> createState() => _PlinkoDropAppState();
}

class _PlinkoDropAppState extends State<PlinkoDropApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        AudioService.shared.resumeMusic();
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        Croupier.shared.persist(force: true);
        AudioService.shared.pauseMusic();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Lingo.unmask(Prop.txtLoading),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppPalette.deepBg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppPalette.neonPink,
          brightness: Brightness.dark,
        ),
      ),
      home: widget.home ?? const LoadingScreen(),
    );
  }
}
