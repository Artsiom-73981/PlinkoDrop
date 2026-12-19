import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/croupier.dart';
import '../engine/lingo.dart';
import '../engine/models.dart';
import '../kit/audio_service.dart';
import '../kit/ui_kit.dart';
import '../minted/ph.dart';
import '../minted/prop.dart';

class WinCelebrationOverlay extends StatefulWidget {
  const WinCelebrationOverlay({
    super.key,
    required this.tier,
    required this.bestMult,
    required this.totalWin,
    required this.gambleOk,
    required this.onCollect,
    required this.onGamble,
  });

  final int tier;
  final int bestMult;
  final int totalWin;
  final bool gambleOk;
  final VoidCallback onCollect;
  final VoidCallback onGamble;

  @override
  State<WinCelebrationOverlay> createState() => _WinCelebrationOverlayState();
}

class _WinCelebrationOverlayState extends State<WinCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int safeTier = widget.tier.clamp(0, Ph.winTierList.length - 1);
    final String title = Lingo.line(Ph.winTierList[safeTier]);
    final int tileIdx = safeTier >= 4
        ? 7
        : safeTier >= 3
            ? 6
            : safeTier >= 2
                ? 5
                : 3;

    return Material(
      color: const Color(0xD80A0016),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AnimatedBuilder(
            animation: _ctrl,
            builder: (BuildContext context, _) {
              return CustomPaint(
                painter: _CoinBurstPainter(progress: _ctrl.value),
              );
            },
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0xF53B0868),
                      Color(0xF5190230),
                    ],
                  ),
                  border: Border.all(color: AppPalette.gold, width: 3),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0xBBFF1EE6),
                      blurRadius: 32,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      height: 92,
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          Image.asset(
                            Lingo.unmask(Prop.artBadgeRing),
                            height: 92,
                          ),
                          Image.asset(
                            Lingo.unmask(Prop.artTileList[tileIdx]),
                            height: 54,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    StrokedText(
                      title,
                      size: 34,
                      color: AppPalette.gold,
                      strokeColor: const Color(0xFF42003D),
                      strokeWidth: 6,
                      letterSpacing: 1.5,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Image.asset(
                          Lingo.unmask(Prop.artCoin),
                          width: 34,
                          height: 34,
                        ),
                        const SizedBox(width: 8),
                        StrokedText(
                          Lingo.put(
                            Ph.fmtPlus,
                            <String>[Lingo.money(widget.totalWin)],
                          ),
                          size: 30,
                          color: AppPalette.emerald,
                          strokeWidth: 4.5,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    StrokedText(
                      Lingo.put(Ph.winSub, <String>[
                        widget.bestMult.toString(),
                        Lingo.compact(widget.totalWin),
                      ]),
                      size: 14,
                      color: AppPalette.textSoft,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: <Widget>[
                        if (widget.gambleOk) ...<Widget>[
                          Expanded(
                            child: PlaqueButton(
                              label: Lingo.line(Ph.winGamble),
                              pink: false,
                              height: 54,
                              fontSize: 15,
                              onTap: widget.onGamble,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: PlayHeroButton(
                            label: Lingo.line(Ph.winCollect),
                            height: 54,
                            onTap: widget.onCollect,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoinBurstPainter extends CustomPainter {
  _CoinBurstPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint goldPaint = Paint()..color = const Color(0xAAFFD43B);
    final Paint pinkPaint = Paint()..color = const Color(0xAAFF1EE6);
    for (int i = 0; i < 28; i++) {
      final double seed = (i * 37) % 100 / 100.0;
      final double y = ((progress + seed) % 1.0) * size.height;
      final double x =
          ((i * 73) % 100 / 100.0) * size.width +
          math.sin((progress + seed) * math.pi * 4) * 18;
      final double r = 5.0 + (i % 4) * 2.5;
      canvas.drawCircle(
        Offset(x, y),
        r,
        i.isEven ? goldPaint : pinkPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CoinBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class GambleDialog extends StatefulWidget {
  const GambleDialog({super.key, required this.initialPot});
  final int initialPot;

  @override
  State<GambleDialog> createState() => _GambleDialogState();
}

class _GambleDialogState extends State<GambleDialog> {
  late int _pot = widget.initialPot;
  int _round = 0;
  bool _more = true;
  bool? _lastWon;

  Future<void> _choose(int side) async {
    if (!_more) return;
    final GambleResultModel res = GambleResultModel.read(
      Croupier.shared.send(Call.gamble, Chit.one(side)),
    );
    if (res.won) {
      AudioService.shared.bigWin();
    } else {
      AudioService.shared.click();
    }
    await Croupier.shared.persist();
    if (!mounted) return;
    setState(() {
      _lastWon = res.won;
      _pot = res.pot;
      _round = res.round;
      _more = res.more;
    });
  }

  void _take() {
    Croupier.shared.send(Call.gambleEnd);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppPalette.darkPanel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppPalette.gold, width: 2.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            StrokedText(
              Lingo.line(Ph.gambleTitle),
              size: 22,
              color: AppPalette.gold,
            ),
            const SizedBox(height: 8),
            Text(
              Lingo.line(Ph.gambleBody),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppPalette.textSoft, fontSize: 13),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Image.asset(
                  Lingo.unmask(Prop.artCoin),
                  width: 48,
                  height: 48,
                ),
                const SizedBox(width: 10),
                StrokedText(
                  Lingo.put(Ph.gamblePot, <String>[Lingo.money(_pot)]),
                  size: 20,
                  color: AppPalette.emerald,
                ),
              ],
            ),
            const SizedBox(height: 8),
            StrokedText(
              Lingo.put(Ph.gambleRound, <String>[
                (_round + 1).clamp(1, 5).toString(),
                5.toString(),
              ]),
              size: 13,
              color: AppPalette.neonCyan,
            ),
            if (_lastWon != null) ...<Widget>[
              const SizedBox(height: 8),
              StrokedText(
                _lastWon!
                    ? Lingo.put(Ph.gambleWon, <String>[Lingo.money(_pot)])
                    : Lingo.line(Ph.gambleLost),
                size: 16,
                color: _lastWon! ? AppPalette.gold : AppPalette.crimson,
              ),
            ],
            const SizedBox(height: 16),
            if (_more)
              Row(
                children: <Widget>[
                  Expanded(
                    child: PlaqueButton(
                      label: Lingo.line(Ph.gambleLeft),
                      pink: true,
                      height: 50,
                      onTap: () => _choose(0),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PlaqueButton(
                      label: Lingo.line(Ph.gambleRight),
                      pink: false,
                      height: 50,
                      onTap: () => _choose(1),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 10),
            PlaqueButton(
              label: _pot > 0
                  ? Lingo.put(Ph.gambleTake, <String>[Lingo.compact(_pot)])
                  : Lingo.line(Ph.btnClose),
              pink: false,
              height: 46,
              onTap: _take,
            ),
          ],
        ),
      ),
    );
  }
}
