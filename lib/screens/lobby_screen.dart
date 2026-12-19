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
import 'plinko_screen.dart';
import 'settings_screen.dart';
import 'trophies_screen.dart';
import 'web_page_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  late HubModel _hub = Bank.hub();

  void _reload() {
    if (!mounted) return;
    setState(() => _hub = Bank.hub());
  }

  Future<void> _openArena(int arenaId) async {
    Croupier.shared.send(Call.selectArena, Chit.one(arenaId));
    await Croupier.shared.persist();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlinkoScreen(initialArena: arenaId),
      ),
    );
    _reload();
  }

  Future<void> _claimHourly() async {
    if (_hub.hourlyLeft > 0) {
      await showDialog<void>(
        context: context,
        builder: (_) => const DailyStreakDialog(),
      );
      _reload();
      return;
    }
    final Receipt r = Croupier.shared.send(Call.hourlyClaim);
    final bool ok = r.bit();
    final int _ = r.u64();
    final HubModel next = HubModel.read(r);
    if (ok) {
      AudioService.shared.coin();
    }
    await Croupier.shared.persist();
    if (mounted) setState(() => _hub = next);
  }

  Future<void> _claimRefill() async {
    final Receipt r = Croupier.shared.send(Call.refill);
    final bool ok = r.bit();
    final int _ = r.u64();
    final HubModel next = HubModel.read(r);
    if (ok) {
      AudioService.shared.coin();
    }
    await Croupier.shared.persist();
    if (mounted) setState(() => _hub = next);
  }

  Future<void> _toggleSound() async {
    final bool nextOn = !_hub.hasPref(Pref.sound);
    final Chit args = Chit()
      ..u32(Pref.sound)
      ..bit(nextOn);
    final HubModel updated = HubModel.read(
      Croupier.shared.send(Call.toggle, args),
    );
    AudioService.shared.follow(updated.switches);
    await Croupier.shared.persist();
    if (mounted) setState(() => _hub = updated);
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets inset = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      backgroundColor: AppPalette.deepBg,
      body: NeonBackground(
        child: Padding(
          padding: EdgeInsets.only(
            top: inset.top + 8,
            bottom: inset.bottom + 8,
            left: 14,
            right: 14,
          ),
          child: Column(
            children: <Widget>[
              _buildTopHeader(),
              const SizedBox(height: 8),
              _buildHeroBanner(),
              if (_hub.canRefill) ...<Widget>[
                const SizedBox(height: 6),
                PlaqueButton(
                  label: Lingo.put(
                    Ph.lobbyRefill,
                    <String>[Lingo.compact(15000)],
                  ),
                  pink: true,
                  height: 42,
                  fontSize: 13,
                  onTap: _claimRefill,
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: StrokedText(
                  Lingo.line(Ph.lobbyArenas),
                  size: 14,
                  color: AppPalette.gold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(child: _buildArenaCards()),
              const SizedBox(height: 8),
              _buildBonusDock(),
              const SizedBox(height: 6),
              _buildFooterBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Row(
      children: <Widget>[
        LevelBadgeRing(
          level: _hub.purse.level,
          xpProgress: _hub.purse.xpProgress,
          size: 46,
        ),
        const SizedBox(width: 8),
        CoinBalancePill(
          coins: _hub.purse.coins,
          onPlusTap: _claimHourly,
        ),
        const Spacer(),
        SoundSpriteButton(
          soundOn: _hub.hasPref(Pref.sound),
          size: 42,
          onTap: _toggleSound,
        ),
        const SizedBox(width: 6),
        NeonIconSquareButton(
          icon: Icons.menu_book_rounded,
          size: 42,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => const RulesDialog(),
          ),
        ),
        const SizedBox(width: 6),
        NeonIconSquareButton(
          icon: Icons.settings_rounded,
          size: 42,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            );
            _reload();
          },
        ),
      ],
    );
  }

  Widget _buildHeroBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: <Color>[Color(0xCC35085E), Color(0xCC17022B)],
        ),
        border: Border.all(color: AppPalette.neonPink, width: 1.8),
      ),
      child: Row(
        children: <Widget>[
          Image.asset(
            Lingo.unmask(Prop.artLogo),
            height: 76,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: const Color(0x66000000),
                    border: Border.all(color: AppPalette.gold),
                  ),
                  child: StrokedText(
                    Lingo.put(
                      Ph.lobbyTotalDrops,
                      <String>[Lingo.money(_hub.totalBallsDropped)],
                    ),
                    size: 11.5,
                    color: AppPalette.gold,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    for (int i = 0; i < Prop.artBallList.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Image.asset(
                          Lingo.unmask(Prop.artBallList[i]),
                          width: _hub.equippedBall == i ? 26 : 20,
                          height: _hub.equippedBall == i ? 26 : 20,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArenaCards() {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _hub.arenas.length,
      itemBuilder: (BuildContext context, int i) {
        final bool selected = _hub.arena == i;
        final String ballArt = Lingo.unmask(
          Prop.artBallList[(i + _hub.equippedBall) % Prop.artBallList.length],
        );
        final String tileArt = Lingo.unmask(
          Prop.artTileList[(i * 2 + 3).clamp(0, Prop.artTileList.length - 1)],
        );

        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: selected
                  ? const <Color>[Color(0xEE450B78), Color(0xEE1F043B)]
                  : const <Color>[Color(0xCC240640), Color(0xCC120222)],
            ),
            border: Border.all(
              color: selected ? AppPalette.gold : AppPalette.neonPink,
              width: selected ? 2.2 : 1.4,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(color: Color(0x44FF1EE6), blurRadius: 10),
            ],
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Image.asset(Lingo.unmask(Prop.artBadgeRing), width: 56),
                    Image.asset(ballArt, width: 32, height: 32),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Image.asset(tileArt, width: 28, height: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: StrokedText(
                              Lingo.line(Ph.arenaNameList[i]),
                              size: 16,
                              color: Colors.white,
                              align: TextAlign.left,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.gold,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            Lingo.line(Ph.arenaBadgeList[i]),
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Lingo.line(Ph.arenaSubList[i]),
                      style: const TextStyle(
                        color: AppPalette.textSoft,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PlayHeroButton(
                label: Lingo.line(Ph.btnPlay),
                width: 108,
                height: 46,
                onTap: () => _openArena(i),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBonusDock() {
    final int questsReady = _hub.missionsReady + _hub.achievementsReady;
    return Row(
      children: <Widget>[
        Expanded(
          child: _DockTile(
            icon: Icons.calendar_today_rounded,
            label: Lingo.line(Ph.tileDaily),
            ready: _hub.dailyReady,
            onTap: () async {
              await showDialog<void>(
                context: context,
                builder: (_) => const DailyStreakDialog(),
              );
              _reload();
            },
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _DockTile(
            icon: Icons.attractions_rounded,
            label: Lingo.line(Ph.tileWheel),
            ready: _hub.wheelLeft == 0,
            onTap: () async {
              await showDialog<void>(
                context: context,
                builder: (_) => const WheelDialog(),
              );
              _reload();
            },
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _DockTile(
            icon: Icons.lock_open_rounded,
            label: Lingo.line(Ph.tileVault),
            ready: _hub.vaultLeft == 0 || _hub.pickActive,
            onTap: () async {
              await showDialog<void>(
                context: context,
                builder: (_) => const VaultDialog(),
              );
              _reload();
            },
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _DockTile(
            icon: Icons.science_rounded,
            label: Lingo.line(Ph.tileArsenal),
            ready: false,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ArsenalScreen()),
              );
              _reload();
            },
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _DockTile(
            icon: Icons.emoji_events_rounded,
            label: Lingo.line(Ph.tileTrophies),
            ready: questsReady > 0,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const TrophiesScreen()),
              );
              _reload();
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFooterBar() {
    return Row(
      children: <Widget>[
        Expanded(
          child: PlaqueButton(
            label: Lingo.line(Ph.settingsPrivacy),
            pink: false,
            height: 38,
            fontSize: 12,
            onTap: () => openPrivacyWebView(context),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: PlaqueButton(
            label: Lingo.line(Ph.settingsSupport),
            pink: false,
            height: 38,
            fontSize: 12,
            onTap: () => openSupportWebView(context),
          ),
        ),
      ],
    );
  }
}

class _DockTile extends StatelessWidget {
  const _DockTile({
    required this.icon,
    required this.label,
    required this.ready,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool ready;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AudioService.shared.click();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: ready
                ? const <Color>[Color(0xFFFF1EE6), Color(0xFF7708B8)]
                : const <Color>[Color(0xDD280747), Color(0xDD140226)],
          ),
          border: Border.all(
            color: ready ? AppPalette.gold : AppPalette.cardBorder,
            width: ready ? 1.8 : 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              color: ready ? AppPalette.gold : Colors.white,
              size: 22,
            ),
            const SizedBox(height: 3),
            StrokedText(
              label,
              size: 10.5,
              color: Colors.white,
              strokeWidth: 2.2,
            ),
          ],
        ),
      ),
    );
  }
}
