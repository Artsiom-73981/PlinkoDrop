import 'package:flutter/material.dart';

import '../engine/croupier.dart';
import '../engine/lingo.dart';
import '../engine/models.dart';
import '../kit/audio_service.dart';
import '../kit/ui_kit.dart';
import '../minted/ph.dart';

class ArsenalScreen extends StatefulWidget {
  const ArsenalScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<ArsenalScreen> createState() => _ArsenalScreenState();
}

class _ArsenalScreenState extends State<ArsenalScreen> {
  late int _tab = widget.initialTab;
  late HubModel _hub = Bank.hub();

  Future<void> _equipOrBuyBall(BallItemModel ball) async {
    if (ball.owned) {
      final HubModel next = HubModel.read(
        Croupier.shared.send(Call.equipBall, Chit.one(ball.id)),
      );
      AudioService.shared.click();
      await Croupier.shared.persist();
      if (mounted) setState(() => _hub = next);
      return;
    }
    final Receipt r = Croupier.shared.send(Call.buyBall, Chit.one(ball.id));
    final bool ok = r.bit();
    final HubModel next = HubModel.read(r);
    if (ok) {
      AudioService.shared.bonus();
    } else {
      AudioService.shared.click();
    }
    await Croupier.shared.persist();
    if (mounted) setState(() => _hub = next);
  }

  Future<void> _upgradeLab(UpgradeItemModel up) async {
    if (up.maxed) return;
    final Receipt r = Croupier.shared.send(Call.upgradeLab, Chit.one(up.kind));
    final bool ok = r.bit();
    final HubModel next = HubModel.read(r);
    if (ok) {
      AudioService.shared.bonus();
    } else {
      AudioService.shared.click();
    }
    await Croupier.shared.persist();
    if (mounted) setState(() => _hub = next);
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets inset = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      backgroundColor: AppPalette.deepBg,
      body: NeonBackground(
        child: Padding(
          padding: EdgeInsets.only(
            top: inset.top + 10,
            bottom: inset.bottom + 12,
            left: 14,
            right: 14,
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  NeonIconSquareButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Center(
                      child: StrokedText(
                        Lingo.line(Ph.arsenalTitle),
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  CoinBalancePill(coins: _hub.purse.coins, compact: true),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PlaqueButton(
                      label: Lingo.line(Ph.arsenalTabBalls),
                      pink: _tab == 0,
                      height: 46,
                      fontSize: 14,
                      onTap: () => setState(() => _tab = 0),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PlaqueButton(
                      label: Lingo.line(Ph.arsenalTabLab),
                      pink: _tab == 1,
                      height: 46,
                      fontSize: 14,
                      onTap: () => setState(() => _tab = 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _tab == 0 ? _buildBallsList() : _buildLabList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBallsList() {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _hub.balls.length,
      itemBuilder: (BuildContext context, int i) {
        final BallItemModel b = _hub.balls[i];
        final bool equipped = _hub.equippedBall == b.id;
        final String name = Lingo.line(Ph.ballNameList[i]);
        final String desc = Lingo.line(Ph.ballDescList[i]);
        final String btnLabel = equipped
            ? Lingo.line(Ph.btnEquipped)
            : b.owned
                ? Lingo.line(Ph.btnEquip)
                : Lingo.put(Ph.btnBuy, <String>[Lingo.compact(b.cost)]);
        final bool canAct =
            !equipped && (b.owned || _hub.purse.coins >= b.cost);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppPalette.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: equipped ? AppPalette.gold : AppPalette.neonPink,
              width: equipped ? 2.4 : 1.4,
            ),
            boxShadow: <BoxShadow>[
              if (equipped)
                const BoxShadow(color: Color(0x66FFD43B), blurRadius: 12),
            ],
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 62,
                height: 62,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: <Color>[Color(0x66FF1EE6), Color(0xFF140226)],
                  ),
                  border: Border.all(color: AppPalette.neonPink, width: 1.5),
                ),
                child: Image.asset(b.asset, fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: StrokedText(
                            name,
                            size: 16,
                            color: equipped ? AppPalette.gold : Colors.white,
                            align: TextAlign.left,
                          ),
                        ),
                        if (b.bonusPct > 0) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppPalette.emerald,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              Lingo.put(
                                Ph.fmtPct,
                                <String>[b.bonusPct.toString()],
                              ),
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      desc,
                      style: const TextStyle(
                        color: AppPalette.textSoft,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PlaqueButton(
                label: btnLabel,
                pink: !b.owned || equipped,
                width: 118,
                height: 44,
                fontSize: 12,
                enabled: canAct,
                onTap: () => _equipOrBuyBall(b),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLabList() {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _hub.upgrades.length,
      itemBuilder: (BuildContext context, int i) {
        final UpgradeItemModel up = _hub.upgrades[i];
        final String name = Lingo.line(Ph.labNameList[i]);
        final int nextEffect = (i == 0
                ? 20
                : i == 1
                    ? 15
                    : i == 2
                        ? 12
                        : 10) *
            (up.level + 1).clamp(1, up.maxLevel);
        final String desc = Lingo.put(
          Ph.labDescList[i],
          <String>[nextEffect.toString()],
        );
        final String btnLabel = up.maxed
            ? Lingo.line(Ph.btnMaxed)
            : Lingo.put(Ph.btnUpgrade, <String>[Lingo.compact(up.cost)]);
        final bool canBuy = !up.maxed && _hub.purse.coins >= up.cost;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppPalette.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: up.maxed ? AppPalette.gold : AppPalette.neonPurple,
              width: 1.6,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: StrokedText(
                      name,
                      size: 16,
                      color: AppPalette.gold,
                      align: TextAlign.left,
                    ),
                  ),
                  StrokedText(
                    Lingo.put(
                      Ph.fmtOf,
                      <String>[up.level.toString(), up.maxLevel.toString()],
                    ),
                    size: 14,
                    color: AppPalette.neonCyan,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                desc,
                style: const TextStyle(
                  color: AppPalette.textSoft,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Row(
                      children: List<Widget>.generate(up.maxLevel, (int step) {
                        final bool filled = step < up.level;
                        return Expanded(
                          child: Container(
                            height: 10,
                            margin: const EdgeInsets.only(right: 5),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              color: filled
                                  ? AppPalette.neonPink
                                  : const Color(0xFF1A042E),
                              border: Border.all(
                                color: filled
                                    ? AppPalette.gold
                                    : Colors.white24,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  PlaqueButton(
                    label: btnLabel,
                    pink: true,
                    width: 136,
                    height: 42,
                    fontSize: 12,
                    enabled: canBuy,
                    onTap: () => _upgradeLab(up),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
