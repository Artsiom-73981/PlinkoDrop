import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/croupier.dart';
import '../engine/lingo.dart';
import '../engine/models.dart';
import '../kit/audio_service.dart';
import '../kit/ui_kit.dart';
import '../minted/ph.dart';
import '../minted/prop.dart';

class WheelDialog extends StatefulWidget {
  const WheelDialog({super.key});

  @override
  State<WheelDialog> createState() => _WheelDialogState();
}

class _WheelDialogState extends State<WheelDialog>
    with SingleTickerProviderStateMixin {
  late WheelViewModel _view = WheelViewModel.read(
    Croupier.shared.send(Call.wheelView),
  );
  late final AnimationController _spinCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  double _targetAngle = 0;
  int _lastPrize = 0;
  bool _spinning = false;

  @override
  void dispose() {
    _spinCtrl.dispose();
    super.dispose();
  }

  Future<void> _spin() async {
    if (_spinning || _view.waitSeconds > 0) return;
    final WheelSpinResult res = WheelSpinResult.read(
      Croupier.shared.send(Call.wheelSpin),
    );
    if (!res.ok) {
      setState(() => _view = res.view);
      return;
    }
    AudioService.shared.dropBall();
    final int count = res.view.slices.isEmpty ? 8 : res.view.slices.length;
    final double sliceArc = (2 * math.pi) / count;
    final double targetSliceAngle =
        -(res.slice * sliceArc) - sliceArc * 0.5 + math.pi * 10;
    setState(() {
      _spinning = true;
      _lastPrize = 0;
      _targetAngle = targetSliceAngle;
    });
    _spinCtrl.reset();
    await _spinCtrl.forward();
    AudioService.shared.bigWin();
    await Croupier.shared.persist();
    if (!mounted) return;
    setState(() {
      _spinning = false;
      _lastPrize = res.prize;
      _view = res.view;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool ready = _view.waitSeconds == 0 && !_spinning;
    return Dialog(
      backgroundColor: AppPalette.darkPanel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppPalette.neonPink, width: 2.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                const SizedBox(width: 38),
                Expanded(
                  child: Center(
                    child: StrokedText(
                      Lingo.line(Ph.wheelTitle),
                      size: 21,
                      color: AppPalette.gold,
                    ),
                  ),
                ),
                NeonIconSquareButton(
                  icon: Icons.close_rounded,
                  size: 36,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              Lingo.line(Ph.wheelHint),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppPalette.textSoft, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: 250,
              height: 250,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  AnimatedBuilder(
                    animation: _spinCtrl,
                    builder: (BuildContext context, _) {
                      final double t = Curves.easeOutQuart.transform(
                        _spinCtrl.value,
                      );
                      return Transform.rotate(
                        angle: _targetAngle * t,
                        child: CustomPaint(
                          size: const Size(236, 236),
                          painter: _WheelPainter(slices: _view.slices),
                        ),
                      );
                    },
                  ),
                  Container(
                    width: 56,
                    height: 56,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppPalette.darkPanel,
                      border: Border.all(color: AppPalette.gold, width: 2.5),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(color: Color(0xAAFF1EE6), blurRadius: 12),
                      ],
                    ),
                    child: Image.asset(Lingo.unmask(Prop.artCoin)),
                  ),
                  const Positioned(
                    top: 0,
                    child: Icon(
                      Icons.arrow_drop_down_rounded,
                      color: AppPalette.gold,
                      size: 44,
                    ),
                  ),
                ],
              ),
            ),
            if (_lastPrize > 0) ...<Widget>[
              const SizedBox(height: 10),
              StrokedText(
                Lingo.put(Ph.wheelWon, <String>[Lingo.money(_lastPrize)]),
                size: 18,
                color: AppPalette.emerald,
              ),
            ],
            const SizedBox(height: 14),
            PlayHeroButton(
              label: ready
                  ? Lingo.line(Ph.wheelSpin)
                  : Lingo.put(
                      Ph.wheelWait,
                      <String>[Lingo.timer(_view.waitSeconds)],
                    ),
              enabled: ready,
              height: 54,
              onTap: _spin,
            ),
          ],
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({required this.slices});
  final List<int> slices;

  static const List<Color> _colors = <Color>[
    Color(0xFF9C12FF),
    Color(0xFFFF1EE6),
    Color(0xFF0099FF),
    Color(0xFFE0129B),
    Color(0xFF6B09B8),
    Color(0xFFFF6D00),
    Color(0xFF00C853),
    Color(0xFFD500F9),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2 - 4;
    final int count = slices.isEmpty ? 8 : slices.length;
    final double sweep = (2 * math.pi) / count;

    for (int i = 0; i < count; i++) {
      final double start = -math.pi / 2 + i * sweep;
      final Paint fill = Paint()
        ..color = _colors[i % _colors.length]
        ..style = PaintingStyle.fill;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        true,
        fill,
      );

      final Paint border = Paint()
        ..color = AppPalette.gold
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        true,
        border,
      );

      final double mid = start + sweep / 2;
      final Offset labelPos = Offset(
        center.dx + math.cos(mid) * (radius * 0.65),
        center.dy + math.sin(mid) * (radius * 0.65),
      );
      final String label = Lingo.compact(slices[i]);
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            shadows: <Shadow>[Shadow(color: Colors.black, blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(labelPos.dx, labelPos.dy);
      canvas.rotate(mid + math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) => false;
}

class VaultDialog extends StatefulWidget {
  const VaultDialog({super.key});

  @override
  State<VaultDialog> createState() => _VaultDialogState();
}

class _VaultDialogState extends State<VaultDialog> {
  late PickViewModel _view = _loadInitial();

  PickViewModel _loadInitial() {
    final PickViewModel cur = PickViewModel.read(
      Croupier.shared.send(Call.pickView),
    );
    if (cur.active) return cur;
    final Receipt r = Croupier.shared.send(Call.vaultOpen);
    final bool _ = r.bit();
    return PickViewModel.read(r);
  }

  Future<void> _pickTile(int idx) async {
    if (!_view.active || _view.done) return;
    final PickStepResult res = PickStepResult.read(
      Croupier.shared.send(Call.pickChoose, Chit.one(idx)),
    );
    if (res.opened) {
      AudioService.shared.coin();
    }
    if (res.view.finished) {
      AudioService.shared.bigWin();
    }
    await Croupier.shared.persist();
    if (mounted) setState(() => _view = res.view);
  }

  @override
  Widget build(BuildContext context) {
    final HubModel hub = Bank.hub();
    return Dialog(
      backgroundColor: AppPalette.darkPanel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppPalette.neonPink, width: 2.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                const SizedBox(width: 36),
                Expanded(
                  child: Center(
                    child: StrokedText(
                      Lingo.line(Ph.pickTitle),
                      size: 21,
                      color: AppPalette.gold,
                    ),
                  ),
                ),
                NeonIconSquareButton(
                  icon: Icons.close_rounded,
                  size: 36,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              Lingo.line(Ph.pickHint),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppPalette.textSoft, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            if (!_view.active && !_view.finished)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: StrokedText(
                  Lingo.put(
                    Ph.pickWait,
                    <String>[Lingo.timer(hub.vaultLeft)],
                  ),
                  size: 16,
                  color: AppPalette.neonCyan,
                ),
              )
            else ...<Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  StrokedText(
                    Lingo.put(
                      Ph.pickLeft,
                      <String>[_view.picksLeft.toString()],
                    ),
                    size: 14,
                    color: AppPalette.neonCyan,
                  ),
                  StrokedText(
                    Lingo.put(
                      Ph.pickTotal,
                      <String>[Lingo.money(_view.total)],
                    ),
                    size: 14,
                    color: AppPalette.gold,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _view.tiles.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.15,
                ),
                itemBuilder: (BuildContext context, int i) {
                  final PickTileModel t = _view.tiles[i];
                  return GestureDetector(
                    onTap: () => _pickTile(i),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(
                          colors: t.open
                              ? const <Color>[
                                  Color(0xFFFF1EE6),
                                  Color(0xFF6B09B8),
                                ]
                              : const <Color>[
                                  Color(0xFF330A57),
                                  Color(0xFF1A042E),
                                ],
                        ),
                        border: Border.all(
                          color: t.open ? AppPalette.gold : AppPalette.neonPink,
                          width: 1.8,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Image.asset(
                            Lingo.unmask(
                              t.open ? Prop.artCoin : Prop.artBadgeRing,
                            ),
                            width: 34,
                            height: 34,
                          ),
                          const SizedBox(height: 4),
                          if (t.open || _view.finished)
                            StrokedText(
                              Lingo.compact(t.prize),
                              size: 13,
                              color: t.open ? AppPalette.gold : Colors.white54,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (_view.finished) ...<Widget>[
                const SizedBox(height: 12),
                StrokedText(
                  Lingo.put(Ph.pickWon, <String>[Lingo.money(_view.total)]),
                  size: 17,
                  color: AppPalette.emerald,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class DailyStreakDialog extends StatefulWidget {
  const DailyStreakDialog({super.key});

  @override
  State<DailyStreakDialog> createState() => _DailyStreakDialogState();
}

class _DailyStreakDialogState extends State<DailyStreakDialog> {
  late DailyViewModel _view = DailyViewModel.read(
    Croupier.shared.send(Call.dailyView),
  );
  int _claimedPrize = 0;

  Future<void> _claim() async {
    if (!_view.ready) return;
    final DailyClaimResult res = DailyClaimResult.read(
      Croupier.shared.send(Call.dailyClaim),
    );
    if (res.ok) {
      AudioService.shared.bigWin();
    }
    await Croupier.shared.persist();
    if (mounted) {
      setState(() {
        _claimedPrize = res.prize;
        _view = res.view;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppPalette.darkPanel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppPalette.neonPink, width: 2.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                const SizedBox(width: 36),
                Expanded(
                  child: Center(
                    child: StrokedText(
                      Lingo.line(Ph.streakTitle),
                      size: 20,
                      color: AppPalette.gold,
                    ),
                  ),
                ),
                NeonIconSquareButton(
                  icon: Icons.close_rounded,
                  size: 36,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              Lingo.line(Ph.streakHint),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppPalette.textSoft, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: List<Widget>.generate(_view.prizes.length, (int i) {
                final bool done = i < _view.claimedCount;
                final bool current = i == _view.claimedCount && _view.ready;
                return Container(
                  width: i == 6 ? 210 : 96,
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 8,
                  ),
                  decoration: BoxDecoration(
                    color: current
                        ? const Color(0x55FF1EE6)
                        : AppPalette.cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: current
                          ? AppPalette.gold
                          : done
                              ? AppPalette.emerald
                              : AppPalette.cardBorder,
                      width: current ? 2.2 : 1.4,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      StrokedText(
                        Lingo.put(Ph.streakDay, <String>[(i + 1).toString()]),
                        size: 12,
                        color: done ? AppPalette.emerald : Colors.white,
                      ),
                      const SizedBox(height: 4),
                      Image.asset(
                        Lingo.unmask(Prop.artCoin),
                        width: 26,
                        height: 26,
                      ),
                      const SizedBox(height: 4),
                      StrokedText(
                        Lingo.compact(_view.prizes[i]),
                        size: 14,
                        color: AppPalette.gold,
                      ),
                    ],
                  ),
                );
              }),
            ),
            if (_claimedPrize > 0) ...<Widget>[
              const SizedBox(height: 10),
              StrokedText(
                Lingo.put(
                  Ph.streakWon,
                  <String>[Lingo.money(_claimedPrize)],
                ),
                size: 16,
                color: AppPalette.emerald,
              ),
            ],
            const SizedBox(height: 14),
            PlayHeroButton(
              label: _view.ready
                  ? Lingo.line(Ph.btnClaim)
                  : Lingo.put(
                      Ph.streakWait,
                      <String>[Lingo.timer(_view.waitSeconds)],
                    ),
              enabled: _view.ready,
              height: 52,
              onTap: _claim,
            ),
          ],
        ),
      ),
    );
  }
}

class RulesDialog extends StatelessWidget {
  const RulesDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppPalette.darkPanel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppPalette.neonPink, width: 2.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                const SizedBox(width: 36),
                Expanded(
                  child: Center(
                    child: StrokedText(
                      Lingo.line(Ph.rulesTitle),
                      size: 19,
                      color: AppPalette.gold,
                    ),
                  ),
                ),
                NeonIconSquareButton(
                  icon: Icons.close_rounded,
                  size: 36,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 380,
              child: ListView(
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: Prop.artTileList
                        .map(
                          (int p) => Image.asset(
                            Lingo.unmask(p),
                            width: 62,
                            height: 44,
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  for (int i = 0; i < Ph.rulesSecList.length; i++) ...<Widget>[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppPalette.cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppPalette.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          StrokedText(
                            Lingo.line(Ph.rulesSecList[i]),
                            size: 15,
                            color: AppPalette.gold,
                            align: TextAlign.left,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            Lingo.line(Ph.rulesBodyList[i]),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NoticePromptDialog extends StatelessWidget {
  const NoticePromptDialog({super.key});

  Future<void> _respond(BuildContext context, bool allow) async {
    final Chit a1 = Chit()
      ..u32(Pref.noticeAsked)
      ..bit(true);
    Croupier.shared.send(Call.toggle, a1);
    final Chit a2 = Chit()
      ..u32(Pref.noticeOn)
      ..bit(allow);
    Croupier.shared.send(Call.toggle, a2);
    await Croupier.shared.persist();
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 520,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                Lingo.unmask(Prop.artNoticeV),
                fit: BoxFit.cover,
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 18,
                child: Column(
                  children: <Widget>[
                    PlaqueButton(
                      label: Lingo.line(Ph.noticeAllow),
                      pink: true,
                      height: 54,
                      onTap: () => _respond(context, true),
                    ),
                    const SizedBox(height: 8),
                    PlaqueButton(
                      label: Lingo.line(Ph.noticeLater),
                      pink: false,
                      height: 46,
                      onTap: () => _respond(context, false),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
