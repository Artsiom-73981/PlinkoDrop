import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/croupier.dart';
import '../engine/lingo.dart';
import '../engine/models.dart';
import '../kit/audio_service.dart';
import '../kit/ui_kit.dart';
import '../minted/ph.dart';
import '../minted/prop.dart';
import 'lobby_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, this.holdAtProgress});

  final double? holdAtProgress;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  late final AnimationController _stripes = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();
  late final AnimationController _dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  bool _started = false;
  String _loadingWord = Lingo.unmask(Prop.txtLoading);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_boot());
  }

  @override
  void dispose() {
    _progress.dispose();
    _stripes.dispose();
    _dots.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final Stopwatch clock = Stopwatch()..start();

    unawaited(
      _progress.animateTo(
        0.22,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      ),
    );

    await _precacheSplashArt();
    if (!mounted) return;

    await Croupier.shared.boot();
    Lingo.preload();
    final String engineWord = Lingo.line(Ph.introLoading);
    if (engineWord.isNotEmpty && mounted) {
      setState(() => _loadingWord = engineWord);
    }

    await _progress.animateTo(
      0.54,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOut,
    );
    if (!mounted) return;

    await AudioService.shared.prepare();
    final HubModel hub = HubModel.read(Croupier.shared.send(Call.hello));
    AudioService.shared.follow(hub.switches);
    await Croupier.shared.persist(force: true);
    if (!mounted) return;

    await _progress.animateTo(
      0.82,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOut,
    );
    if (!mounted) return;

    await _precacheGameArt();
    if (!mounted) return;

    if (widget.holdAtProgress != null) {
      await _progress.animateTo(
        widget.holdAtProgress!.clamp(0.0, 1.0),
        duration: const Duration(milliseconds: 300),
      );
      return;
    }

    await _progress.animateTo(
      0.95,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOut,
    );

    const Duration minimum = Duration(milliseconds: 2200);
    final Duration remaining = minimum - clock.elapsed;
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }
    if (!mounted) return;

    await _progress.animateTo(
      1.0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;

    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => const LobbyScreen(),
        transitionsBuilder: (_, Animation<double> anim, _, Widget child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Future<void> _precacheSplashArt() async {
    await Future.wait<void>(<Future<void>>[
      precacheImage(AssetImage(Lingo.unmask(Prop.artLoadV)), context),
      precacheImage(AssetImage(Lingo.unmask(Prop.artLoadH)), context),
    ]);
  }

  Future<void> _precacheGameArt() async {
    final List<int> props = <int>[
      Prop.artLogo,
      Prop.artBg,
      Prop.artFrame,
      Prop.artPin,
      Prop.artCoin,
      Prop.artBtnPlay,
      Prop.artBtnSound,
      Prop.artBtnMute,
      Prop.artBtnPlus,
      Prop.artBtnMinus,
      Prop.artBadgeRing,
      Prop.artPlaquePink,
      Prop.artPlaquePurple,
      ...Prop.artBallList,
      ...Prop.artTileList,
    ];
    for (final int p in props) {
      if (!mounted) return;
      await precacheImage(AssetImage(Lingo.unmask(p)), context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.deepBg,
      body: OrientationBuilder(
        builder: (BuildContext context, Orientation orientation) {
          final bool portrait = orientation == Orientation.portrait;
          final Size size = MediaQuery.sizeOf(context);
          final double barWidth = portrait
              ? (size.width * 0.80).clamp(220.0, 420.0)
              : (size.width * 0.54).clamp(260.0, 520.0);
          final double bottomInset = portrait
              ? size.height * 0.09
              : size.height * 0.08;

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                Lingo.unmask(portrait ? Prop.artLoadV : Prop.artLoadH),
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: size.height * 0.36,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.transparent,
                        Color(0xB8090014),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: bottomInset,
                child: Center(
                  child: SizedBox(
                    width: barWidth,
                    child: AnimatedBuilder(
                      animation: Listenable.merge(<Listenable>[
                        _progress,
                        _stripes,
                        _dots,
                      ]),
                      builder: (BuildContext context, _) {
                        final int pct = (_progress.value * 100).round();
                        final String pctText =
                            pct.toString() + Lingo.unmask(Prop.txtPct);
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                LoadingDotsHeader(
                                  word: _loadingWord,
                                  animValue: _dots.value,
                                  fontSize: portrait ? 22 : 19,
                                ),
                                StrokedText(
                                  pctText,
                                  size: portrait ? 21 : 18,
                                  color: AppPalette.gold,
                                  strokeWidth: 3.5,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            NeonProgressBar(
                              progress: _progress.value,
                              phase: _stripes.value * 66,
                              height: portrait ? 24 : 20,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
