import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/croupier.dart';
import '../engine/lingo.dart';
import '../engine/models.dart';
import '../kit/audio_service.dart';
import '../kit/ui_kit.dart';
import '../minted/ph.dart';
import '../minted/prop.dart';
import 'arsenal_screen.dart';
import 'bonuses_sheets.dart';
import 'settings_screen.dart';
import 'win_overlay.dart';

class PlinkoScreen extends StatefulWidget {
  const PlinkoScreen({
    super.key,
    this.initialArena,
    this.initialOverlayTier,
    this.previewFlightProgress,
  });

  final int? initialArena;
  final int? initialOverlayTier;
  final double? previewFlightProgress;

  @override
  State<PlinkoScreen> createState() => _PlinkoScreenState();
}

final class _ActiveBallAnim {
  _ActiveBallAnim({
    required this.flight,
    required this.ballAsset,
    required this.startDelay,
  });

  final BallFlightModel flight;
  final String ballAsset;
  final double startDelay;
}

class _PlinkoScreenState extends State<PlinkoScreen>
    with TickerProviderStateMixin {
  late HubModel _hub = _initHub();
  late final AnimationController _flightCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );
  late final AnimationController _ambientCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat();

  final List<_ActiveBallAnim> _activeBalls = <_ActiveBallAnim>[];
  int _lastWin = 0;
  int _lastBestMult = 0;
  int _highlightedBucket = -1;
  bool _dropping = false;
  bool _autoDrop = false;
  DropResultModel? _celebratingDrop;

  HubModel _initHub() {
    if (widget.initialArena != null) {
      return HubModel.read(
        Croupier.shared.send(Call.selectArena, Chit.one(widget.initialArena!)),
      );
    }
    return Bank.hub();
  }

  @override
  void initState() {
    super.initState();
    if (widget.previewFlightProgress != null) {
      _setupPreviewDrop(widget.previewFlightProgress!);
    } else if (widget.initialOverlayTier != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerDrop(forcedTier: widget.initialOverlayTier!);
      });
    }
  }

  void _setupPreviewDrop(double progress) {
    final DropResultModel res = DropResultModel.read(
      widget.initialOverlayTier != null
          ? Croupier.shared.send(
              Call.forceWin,
              Chit.one(widget.initialOverlayTier!),
            )
          : Croupier.shared.send(Call.drop),
    );
    if (!res.ok) return;
    final String ballAsset = Lingo.unmask(
      Prop.artBallList[res.ballKind.clamp(0, Prop.artBallList.length - 1)],
    );
    _hub = Bank.hub();
    _lastWin = res.totalWin;
    _lastBestMult = res.bestMult;
    _highlightedBucket = res.flights.isNotEmpty ? res.flights.first.bucket : 4;
    _activeBalls
      ..clear()
      ..addAll(
        List<_ActiveBallAnim>.generate(
          res.flights.length,
          (int i) => _ActiveBallAnim(
            flight: res.flights[i],
            ballAsset: ballAsset,
            startDelay: i * 0.12,
          ),
        ),
      );
    if (widget.initialOverlayTier != null) {
      _dropping = false;
      _celebratingDrop = res;
    } else {
      _dropping = true;
      _flightCtrl.value = progress.clamp(0.15, 0.92);
    }
  }

  @override
  void dispose() {
    _autoDrop = false;
    _flightCtrl.dispose();
    _ambientCtrl.dispose();
    super.dispose();
  }

  void _refreshHub() {
    if (!mounted) return;
    setState(() => _hub = Bank.hub());
  }

  Future<void> _selectArena(int idx) async {
    if (_dropping) return;
    final HubModel next = HubModel.read(
      Croupier.shared.send(Call.selectArena, Chit.one(idx)),
    );
    await Croupier.shared.persist();
    if (mounted) {
      setState(() {
        _hub = next;
        _highlightedBucket = -1;
      });
    }
  }

  Future<void> _changeBet(int delta) async {
    if (_dropping) return;
    final int nextSeat = (_hub.betSeat + delta).clamp(0, _hub.maxSeat);
    if (nextSeat == _hub.betSeat) return;
    final HubModel next = HubModel.read(
      Croupier.shared.send(Call.setBet, Chit.one(nextSeat)),
    );
    await Croupier.shared.persist();
    if (mounted) setState(() => _hub = next);
  }

  Future<void> _setRisk(int risk) async {
    if (_dropping) return;
    final HubModel next = HubModel.read(
      Croupier.shared.send(Call.setRisk, Chit.one(risk)),
    );
    await Croupier.shared.persist();
    if (mounted) setState(() => _hub = next);
  }

  Future<void> _setBalls(int count) async {
    if (_dropping) return;
    final HubModel next = HubModel.read(
      Croupier.shared.send(Call.setBalls, Chit.one(count)),
    );
    await Croupier.shared.persist();
    if (mounted) setState(() => _hub = next);
  }

  Future<void> _triggerDrop({int forcedTier = 0}) async {
    if (_dropping) return;
    final DropResultModel res = DropResultModel.read(
      forcedTier > 0
          ? Croupier.shared.send(Call.forceWin, Chit.one(forcedTier))
          : Croupier.shared.send(Call.drop),
    );
    if (!res.ok) {
      setState(() => _autoDrop = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppPalette.darkPanel,
            content: Text(
              Lingo.line(Ph.gameNoCoins),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        );
      }
      return;
    }

    AudioService.shared.dropBall();
    final String ballAsset = Lingo.unmask(
      Prop.artBallList[res.ballKind.clamp(0, Prop.artBallList.length - 1)],
    );

    final bool turbo = _hub.hasPref(Pref.turbo);
    _flightCtrl.duration = Duration(milliseconds: turbo ? 680 : 1280);

    setState(() {
      _dropping = true;
      _highlightedBucket = -1;
      _activeBalls
        ..clear()
        ..addAll(
          List<_ActiveBallAnim>.generate(
            res.flights.length,
            (int i) => _ActiveBallAnim(
              flight: res.flights[i],
              ballAsset: ballAsset,
              startDelay: i * 0.11,
            ),
          ),
        );
    });

    _flightCtrl.reset();
    await _flightCtrl.forward();
    if (!mounted) return;

    if (res.tier >= 1) {
      AudioService.shared.bigWin();
    } else {
      AudioService.shared.win();
    }

    await Croupier.shared.persist();
    if (!mounted) return;

    final HubModel updatedHub = Bank.hub();
    setState(() {
      _dropping = false;
      _hub = updatedHub;
      _lastWin = res.totalWin;
      _lastBestMult = res.bestMult;
      if (res.flights.isNotEmpty) {
        _highlightedBucket = res.flights.last.bucket;
      }
      if (res.tier >= 1 || forcedTier > 0) {
        _celebratingDrop = res;
        _autoDrop = false;
      }
    });

    if (_autoDrop && mounted && _celebratingDrop == null) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (_autoDrop && mounted) {
        unawaited(_triggerDrop());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets inset = MediaQuery.viewPaddingOf(context);
    final bool feverActive = _hub.feverLeft > 0;

    return Scaffold(
      backgroundColor: AppPalette.deepBg,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          NeonBackground(
            child: Padding(
              padding: EdgeInsets.only(
                top: inset.top + 6,
                bottom: inset.bottom + 8,
                left: 10,
                right: 10,
              ),
              child: Column(
                children: <Widget>[
                  _buildTopBar(),
                  const SizedBox(height: 6),
                  _buildArenaSelector(),
                  const SizedBox(height: 6),
                  _buildFeverBar(feverActive),
                  const SizedBox(height: 6),
                  Expanded(child: _buildPlinkoBoard(feverActive)),
                  const SizedBox(height: 6),
                  _buildControlDeck(),
                ],
              ),
            ),
          ),
          if (_celebratingDrop != null)
            WinCelebrationOverlay(
              tier: _celebratingDrop!.tier.clamp(1, 5),
              bestMult: _celebratingDrop!.bestMult,
              totalWin: _celebratingDrop!.totalWin,
              gambleOk: _celebratingDrop!.gambleOk,
              onCollect: () => setState(() => _celebratingDrop = null),
              onGamble: () async {
                final int pot = _celebratingDrop!.totalWin;
                setState(() => _celebratingDrop = null);
                await showDialog<void>(
                  context: context,
                  builder: (_) => GambleDialog(initialPot: pot),
                );
                _refreshHub();
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: <Widget>[
        NeonIconSquareButton(
          icon: Icons.home_rounded,
          size: 40,
          onTap: () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: 6),
        LevelBadgeRing(
          level: _hub.purse.level,
          xpProgress: _hub.purse.xpProgress,
          size: 44,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: CoinBalancePill(
              coins: _hub.purse.coins,
              compact: true,
              onPlusTap: () async {
                await showDialog<void>(
                  context: context,
                  builder: (_) => const WheelDialog(),
                );
                _refreshHub();
              },
            ),
          ),
        ),
        NeonIconSquareButton(
          icon: Icons.science_rounded,
          size: 40,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ArsenalScreen()),
            );
            _refreshHub();
          },
        ),
        const SizedBox(width: 6),
        NeonIconSquareButton(
          icon: Icons.help_outline_rounded,
          size: 40,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => const RulesDialog(),
          ),
        ),
        const SizedBox(width: 6),
        NeonIconSquareButton(
          icon: Icons.settings_rounded,
          size: 40,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            );
            _refreshHub();
          },
        ),
      ],
    );
  }

  Widget _buildArenaSelector() {
    return Row(
      children: List<Widget>.generate(_hub.arenas.length, (int i) {
        final bool active = _hub.arena == i;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < _hub.arenas.length - 1 ? 6 : 0),
            child: GestureDetector(
              onTap: () => _selectArena(i),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    colors: active
                        ? const <Color>[Color(0xFFFF1EE6), Color(0xFF7B0BC0)]
                        : const <Color>[Color(0xCC22063B), Color(0xCC120221)],
                  ),
                  border: Border.all(
                    color: active ? AppPalette.gold : AppPalette.cardBorder,
                    width: active ? 2.0 : 1.2,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    StrokedText(
                      Lingo.line(Ph.arenaNameList[i]),
                      size: 12,
                      color: active ? AppPalette.gold : Colors.white,
                      strokeWidth: 2.5,
                    ),
                    Text(
                      Lingo.line(Ph.arenaBadgeList[i]),
                      style: TextStyle(
                        color: active
                            ? Colors.white
                            : AppPalette.textSoft,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildFeverBar(bool feverActive) {
    final double ratio = feverActive
        ? (_hub.feverLeft / 5.0).clamp(0.0, 1.0)
        : (_hub.feverGauge / 100.0).clamp(0.0, 1.0);
    final int feverMult =
        _hub.upgrades.length > 1 && _hub.upgrades[1].level >= 4 ? 3 : 2;
    final String label = feverActive
        ? Lingo.put(Ph.gameFeverActive, <String>[
            feverMult.toString(),
            _hub.feverLeft.toString(),
          ])
        : Lingo.put(Ph.gameFeverCharge, <String>[_hub.feverGauge.toString()]);

    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xDD17032B),
        border: Border.all(
          color: feverActive ? AppPalette.gold : AppPalette.neonPink,
          width: 1.5,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 20,
              backgroundColor: Colors.transparent,
              valueColor: AlwaysStoppedAnimation<Color>(
                feverActive
                    ? const Color(0xAAFF9900)
                    : const Color(0x88FF1EE6),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                Icons.local_fire_department_rounded,
                color: feverActive ? AppPalette.gold : AppPalette.neonPink,
                size: 16,
              ),
              const SizedBox(width: 5),
              StrokedText(
                label,
                size: 11.5,
                color: feverActive ? AppPalette.gold : Colors.white,
                strokeWidth: 2.5,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlinkoBoard(bool feverActive) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: feverActive
              ? const <Color>[Color(0xCC4B0E6E), Color(0xEE100220)]
              : const <Color>[Color(0xBB2C074E), Color(0xEE0D011B)],
        ),
        border: Border.all(
          color: feverActive ? AppPalette.gold : AppPalette.neonPink,
          width: 2.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: feverActive
                ? const Color(0x66FFD43B)
                : const Color(0x55FF1EE6),
            blurRadius: 16,
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          final int rows = _hub.rows.clamp(8, 10);
          final double topY = 26.0;
          final double bucketsHeight = 46.0;
          final double bottomPinsY = h - bucketsHeight - 24.0;
          final double rowStepY = (bottomPinsY - topY) / (rows - 1);
          final double maxSpreadX = w * 0.84;
          final double colStepX = maxSpreadX / rows;

          return AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[
              _flightCtrl,
              _ambientCtrl,
            ]),
            builder: (BuildContext context, _) {
              return Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  // Subtle glowing pyramid guide lines
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _BoardGlowPainter(
                        rows: rows,
                        topY: topY,
                        rowStepY: rowStepY,
                        colStepX: colStepX,
                        phase: _ambientCtrl.value,
                        portals: _hub.portals,
                      ),
                    ),
                  ),

                  // Cyber Bumpers between rows
                  ..._buildBumpers(
                    w: w,
                    rows: rows,
                    topY: topY,
                    rowStepY: rowStepY,
                    colStepX: colStepX,
                  ),

                  // Pyramid Pegs (using pin.webp)
                  ..._buildPegs(
                    w: w,
                    rows: rows,
                    topY: topY,
                    rowStepY: rowStepY,
                    colStepX: colStepX,
                  ),

                  // Top Drop Emitter + Equipped Ball Preview
                  Positioned(
                    top: 3,
                    left: w / 2 - 22,
                    width: 44,
                    height: 24,
                    child: Center(
                      child: Image.asset(
                        _hub.equippedBallAsset,
                        width: 22,
                        height: 22,
                      ),
                    ),
                  ),

                  // Animated Falling Plinko Balls
                  if (_dropping)
                    ..._buildFallingBalls(
                      w: w,
                      rows: rows,
                      topY: topY,
                      rowStepY: rowStepY,
                      colStepX: colStepX,
                      bottomY: h - bucketsHeight + 2,
                    ),

                  // Bottom Multiplier Buckets (9 tiles using x_0.webp .. x_7.webp)
                  Positioned(
                    left: 6,
                    right: 6,
                    bottom: 6,
                    height: bucketsHeight,
                    child: Row(
                      children: List<Widget>.generate(
                        _hub.buckets.length,
                        (int b) {
                          final BucketModel bucket = _hub.buckets[b];
                          final bool hit = _highlightedBucket == b;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 1.5,
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                transform: Matrix4.translationValues(
                                  0,
                                  hit ? -5 : 0,
                                  0,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: hit
                                      ? const <BoxShadow>[
                                          BoxShadow(
                                            color: AppPalette.gold,
                                            blurRadius: 12,
                                            spreadRadius: 2,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Image.asset(
                                  bucket.asset,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  List<Widget> _buildPegs({
    required double w,
    required int rows,
    required double topY,
    required double rowStepY,
    required double colStepX,
  }) {
    final List<Widget> list = <Widget>[];
    final String pinAsset = Lingo.unmask(Prop.artPin);
    final double pinSize = (colStepX * 0.44).clamp(13.0, 20.0);

    for (int r = 0; r < rows; r++) {
      final int pinsInRow = r + 1;
      final double y = topY + r * rowStepY;
      final double rowWidth = (pinsInRow - 1) * colStepX;
      final double startX = w / 2 - rowWidth / 2;
      for (int c = 0; c < pinsInRow; c++) {
        final double x = startX + c * colStepX;
        list.add(
          Positioned(
            left: x - pinSize / 2,
            top: y - pinSize / 2,
            width: pinSize,
            height: pinSize,
            child: Image.asset(pinAsset, fit: BoxFit.contain),
          ),
        );
      }
    }
    return list;
  }

  List<Widget> _buildBumpers({
    required double w,
    required int rows,
    required double topY,
    required double rowStepY,
    required double colStepX,
  }) {
    final List<Widget> out = <Widget>[];
    final String ringAsset = Lingo.unmask(Prop.artBadgeRing);
    final double pulse =
        1.0 + 0.08 * math.sin(_ambientCtrl.value * math.pi * 2);
    final List<Offset> positions = <Offset>[
      Offset(w / 2 - colStepX * 1.15, topY + rowStepY * 2.5),
      Offset(w / 2 + colStepX * 1.15, topY + rowStepY * 2.5),
      if (_hub.bumpers >= 3) Offset(w / 2, topY + rowStepY * 4.5),
      if (_hub.bumpers >= 4)
        Offset(w / 2 - colStepX * 2.1, topY + rowStepY * 5.5),
    ];

    for (final Offset pos in positions) {
      out.add(
        Positioned(
          left: pos.dx - 17,
          top: pos.dy - 17,
          width: 34,
          height: 34,
          child: Transform.scale(
            scale: pulse,
            child: Image.asset(ringAsset, fit: BoxFit.contain),
          ),
        ),
      );
    }
    return out;
  }

  List<Widget> _buildFallingBalls({
    required double w,
    required int rows,
    required double topY,
    required double rowStepY,
    required double colStepX,
    required double bottomY,
  }) {
    final List<Widget> widgets = <Widget>[];
    const double ballSize = 24.0;

    for (final _ActiveBallAnim anim in _activeBalls) {
      final double localT = ((_flightCtrl.value - anim.startDelay) /
              (1.0 - anim.startDelay).clamp(0.2, 1.0))
          .clamp(0.0, 1.0);
      if (localT <= 0.0) continue;

      final List<int> turns = anim.flight.turns;
      final int totalSteps = turns.length;
      final double exactStep = localT * totalSteps;
      final int stepIndex = exactStep.floor().clamp(0, totalSteps - 1);
      final double subT = exactStep - stepIndex;

      int offsetBefore = 0;
      for (int i = 0; i < stepIndex; i++) {
        offsetBefore += turns[i];
      }
      final int offsetAfter = offsetBefore + turns[stepIndex];

      final double x0 = w / 2 + offsetBefore * (colStepX * 0.5);
      final double x1 = w / 2 + offsetAfter * (colStepX * 0.5);
      final double y0 = topY + stepIndex * rowStepY;
      final double y1 = stepIndex == totalSteps - 1
          ? bottomY
          : topY + (stepIndex + 1) * rowStepY;

      final double curX = x0 + (x1 - x0) * subT;
      final double arcBounce = -math.sin(subT * math.pi) * (rowStepY * 0.28);
      final double curY = y0 + (y1 - y0) * (subT * subT) + arcBounce;

      widgets.add(
        Positioned(
          left: curX - ballSize / 2,
          top: curY - ballSize / 2,
          width: ballSize,
          height: ballSize,
          child: Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Color(0xCCFF1EE6),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Image.asset(anim.ballAsset, fit: BoxFit.contain),
          ),
        ),
      );
      if (anim.flight.bumperCoins > 0 && localT > 0.32 && localT < 0.85) {
        widgets.add(
          Positioned(
            left: (curX - 42).clamp(8.0, w - 92.0),
            top: (curY - 26).clamp(8.0, bottomY - 30.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xDD1A0330),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppPalette.gold, width: 1.2),
              ),
              child: StrokedText(
                Lingo.put(
                  Ph.gameBumperHit,
                  <String>[Lingo.compact(anim.flight.bumperCoins)],
                ),
                size: 10,
                color: AppPalette.gold,
                strokeWidth: 2,
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildControlDeck() {
    final List<int> ballOptions = <int>[1, 3, 5];
    final List<int> ballPhIds = <int>[Ph.balls1, Ph.balls3, Ph.balls5];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xE618032C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.cardBorder, width: 1.6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Row 1: Risk Selector + Multi-Ball Selector
          Row(
            children: <Widget>[
              for (int r = 0; r < 3; r++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: _MiniPillChoice(
                      label: Lingo.line(Ph.riskList[r]),
                      selected: _hub.risk == r,
                      accent: r == 0
                          ? AppPalette.emerald
                          : r == 1
                              ? AppPalette.gold
                              : AppPalette.crimson,
                      onTap: () => _setRisk(r),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              for (int b = 0; b < ballOptions.length; b++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: b == 0 ? 0 : 4,
                    ),
                    child: _MiniPillChoice(
                      label: Lingo.line(ballPhIds[b]),
                      selected: _hub.ballCount == ballOptions[b],
                      accent: AppPalette.neonCyan,
                      onTap: () => _setBalls(ballOptions[b]),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // Row 2: Bet Stepper + Last Win + Equipped Ball cycler
          Row(
            children: <Widget>[
              StepSpriteButton(
                plus: false,
                size: 38,
                enabled: _hub.betSeat > 0 && !_dropping,
                onTap: () => _changeBet(-1),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 5,
                    horizontal: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: const Color(0xFF10011E),
                    border: Border.all(color: AppPalette.neonPink),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        Lingo.put(
                          Ph.gameTotalBet,
                          <String>[Lingo.compact(_hub.totalBet)],
                        ),
                        style: const TextStyle(
                          color: AppPalette.textSoft,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      StrokedText(
                        Lingo.money(_hub.currentBet),
                        size: 15,
                        color: AppPalette.gold,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              StepSpriteButton(
                plus: true,
                size: 38,
                enabled: _hub.betSeat < _hub.maxSeat && !_dropping,
                onTap: () => _changeBet(1),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 5,
                    horizontal: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: const Color(0xFF10011E),
                    border: Border.all(color: AppPalette.gold),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        Lingo.line(Ph.gameWin),
                        style: const TextStyle(
                          color: AppPalette.textSoft,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      StrokedText(
                        _lastWin > 0
                            ? Lingo.put(
                                Ph.fmtPlus,
                                <String>[Lingo.compact(_lastWin)],
                              )
                            : Lingo.mult(_lastBestMult),
                        size: 15,
                        color: AppPalette.emerald,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Row 3: DROP BALL Hero Button + AUTO Button
          Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: PlayHeroButton(
                  label: _hub.ballCount > 1
                      ? Lingo.put(
                          Ph.gameDropMulti,
                          <String>[_hub.ballCount.toString()],
                        )
                      : Lingo.line(Ph.gameDrop),
                  height: 54,
                  enabled: !_dropping,
                  onTap: _triggerDrop,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PlaqueButton(
                  label: Lingo.line(_autoDrop ? Ph.gameStop : Ph.gameAuto),
                  pink: _autoDrop,
                  height: 54,
                  fontSize: 14,
                  onTap: () {
                    setState(() => _autoDrop = !_autoDrop);
                    if (_autoDrop && !_dropping) {
                      _triggerDrop();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniPillChoice extends StatelessWidget {
  const _MiniPillChoice({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AudioService.shared.click();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: selected ? const Color(0x55FF1EE6) : const Color(0xFF120224),
          border: Border.all(
            color: selected ? accent : Colors.white24,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Center(
          child: StrokedText(
            label,
            size: 11,
            color: selected ? accent : Colors.white70,
            strokeWidth: 2.2,
          ),
        ),
      ),
    );
  }
}

class _BoardGlowPainter extends CustomPainter {
  _BoardGlowPainter({
    required this.rows,
    required this.topY,
    required this.rowStepY,
    required this.colStepX,
    required this.phase,
    required this.portals,
  });

  final int rows;
  final double topY;
  final double rowStepY;
  final double colStepX;
  final double phase;
  final int portals;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double bottomY = topY + (rows - 1) * rowStepY;
    final double halfSpread = (rows - 1) * colStepX / 2 + 22;

    final Paint rail = Paint()
      ..color = const Color(0x44FF1EE6)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(cx - 18, topY - 8),
      Offset(cx - halfSpread, bottomY + 10),
      rail,
    );
    canvas.drawLine(
      Offset(cx + 18, topY - 8),
      Offset(cx + halfSpread, bottomY + 10),
      rail,
    );

    // Draw glowing Vortex Portals
    final Paint portalPaint = Paint()
      ..color = const Color(0x5500F0FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final double portalY = topY + rowStepY * (rows - 3.2);
    final List<double> portalXs = <double>[
      cx,
      if (portals >= 2) cx - colStepX * 1.8,
      if (portals >= 3) cx + colStepX * 1.8,
    ];
    for (final double px in portalXs) {
      final double r = 14 + 3 * math.sin(phase * math.pi * 2);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(px, portalY), width: r * 2.2, height: r),
        portalPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BoardGlowPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.rows != rows;
}
