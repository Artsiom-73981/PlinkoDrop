import 'package:flutter/material.dart';

import '../engine/croupier.dart';
import '../engine/lingo.dart';
import '../engine/models.dart';
import '../kit/audio_service.dart';
import '../kit/ui_kit.dart';
import '../minted/ph.dart';

class TrophiesScreen extends StatefulWidget {
  const TrophiesScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<TrophiesScreen> createState() => _TrophiesScreenState();
}

class _TrophiesScreenState extends State<TrophiesScreen> {
  late int _tab = widget.initialTab;
  late MissionsViewModel _missions = MissionsViewModel.read(
    Croupier.shared.send(Call.missions),
  );
  late AchievementsViewModel _achievements = AchievementsViewModel.read(
    Croupier.shared.send(Call.achievements),
  );
  late StatsViewModel _stats = StatsViewModel.read(
    Croupier.shared.send(Call.stats),
  );

  int get _coins => _tab == 0
      ? _missions.purse.coins
      : _tab == 1
          ? _achievements.purse.coins
          : _stats.purse.coins;

  Future<void> _claimMission(int seat) async {
    final Receipt r = Croupier.shared.send(
      Call.missionClaim,
      Chit.one(seat),
    );
    final bool ok = r.bit();
    final int _ = r.u64();
    final MissionsViewModel next = MissionsViewModel.read(r);
    if (ok) {
      AudioService.shared.coin();
    }
    await Croupier.shared.persist();
    if (mounted) setState(() => _missions = next);
  }

  Future<void> _claimAchievement(int index) async {
    final Receipt r = Croupier.shared.send(
      Call.achClaim,
      Chit.one(index),
    );
    final bool ok = r.bit();
    final int _ = r.u64();
    final AchievementsViewModel next = AchievementsViewModel.read(r);
    if (ok) {
      AudioService.shared.bigWin();
    }
    await Croupier.shared.persist();
    if (mounted) setState(() => _achievements = next);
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
                        Lingo.line(Ph.trophiesTitle),
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  CoinBalancePill(coins: _coins, compact: true),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PlaqueButton(
                      label: Lingo.line(Ph.tabMissions),
                      pink: _tab == 0,
                      height: 44,
                      fontSize: 13,
                      onTap: () => setState(() => _tab = 0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PlaqueButton(
                      label: Lingo.line(Ph.tabAchievements),
                      pink: _tab == 1,
                      height: 44,
                      fontSize: 13,
                      onTap: () => setState(() => _tab = 1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PlaqueButton(
                      label: Lingo.line(Ph.tabStats),
                      pink: _tab == 2,
                      height: 44,
                      fontSize: 13,
                      onTap: () => setState(() => _tab = 2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _tab == 0
                    ? _buildMissions()
                    : _tab == 1
                        ? _buildAchievements()
                        : _buildStats(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMissions() {
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppPalette.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppPalette.cardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(
                Icons.schedule_rounded,
                color: AppPalette.neonCyan,
                size: 18,
              ),
              const SizedBox(width: 8),
              StrokedText(
                Lingo.put(
                  Ph.missionsRefresh,
                  <String>[Lingo.timer(_missions.refreshSeconds)],
                ),
                size: 13,
                color: AppPalette.neonCyan,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: _missions.missions.length,
            itemBuilder: (BuildContext context, int i) {
              final MissionItemModel m = _missions.missions[i];
              final int phId = Ph.missionList[
                  m.kind.clamp(0, Ph.missionList.length - 1)];
              final String title = Lingo.put(
                phId,
                <String>[Lingo.money(m.target)],
              );
              final double ratio =
                  m.target > 0 ? (m.progress / m.target).clamp(0.0, 1.0) : 0.0;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppPalette.cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: m.ready ? AppPalette.gold : AppPalette.neonPink,
                    width: m.ready ? 2.2 : 1.4,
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
                            title,
                            size: 15,
                            align: TextAlign.left,
                            color: Colors.white,
                          ),
                        ),
                        StrokedText(
                          Lingo.put(
                            Ph.fmtCoins,
                            <String>[Lingo.compact(m.reward)],
                          ),
                          size: 14,
                          color: AppPalette.gold,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 10,
                                  backgroundColor: const Color(0xFF140224),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    m.ready
                                        ? AppPalette.emerald
                                        : AppPalette.neonPink,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                Lingo.put(Ph.fmtOf, <String>[
                                  Lingo.compact(m.progress),
                                  Lingo.compact(m.target),
                                ]),
                                style: const TextStyle(
                                  color: AppPalette.textSoft,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        PlaqueButton(
                          label: Lingo.line(
                            m.claimed ? Ph.btnClaimed : Ph.btnClaim,
                          ),
                          pink: m.ready,
                          width: 106,
                          height: 40,
                          fontSize: 12,
                          enabled: m.ready,
                          onTap: () => _claimMission(i),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAchievements() {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _achievements.items.length,
      itemBuilder: (BuildContext context, int i) {
        final AchievementItemModel a = _achievements.items[i];
        final String title = Lingo.line(
          Ph.achTitleList[i.clamp(0, Ph.achTitleList.length - 1)],
        );
        final String desc = Lingo.line(
          Ph.achDescList[i.clamp(0, Ph.achDescList.length - 1)],
        );
        final double ratio =
            a.need > 0 ? (a.have / a.need).clamp(0.0, 1.0) : 0.0;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AppPalette.cardBg,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: a.ready
                  ? AppPalette.gold
                  : a.claimed
                      ? AppPalette.emerald
                      : AppPalette.cardBorder,
              width: a.ready ? 2.2 : 1.4,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: a.claimed
                      ? const Color(0x3300E676)
                      : const Color(0x33FF1EE6),
                  border: Border.all(
                    color: a.claimed ? AppPalette.emerald : AppPalette.gold,
                  ),
                ),
                child: Icon(
                  Icons.emoji_events_rounded,
                  color: a.claimed ? AppPalette.emerald : AppPalette.gold,
                  size: 24,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Flexible(
                          child: StrokedText(
                            title,
                            size: 15,
                            color: Colors.white,
                            align: TextAlign.left,
                          ),
                        ),
                        StrokedText(
                          Lingo.put(
                            Ph.fmtPlus,
                            <String>[Lingo.compact(a.reward)],
                          ),
                          size: 13,
                          color: AppPalette.gold,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      desc,
                      style: const TextStyle(
                        color: AppPalette.textSoft,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 7,
                        backgroundColor: const Color(0xFF140224),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          a.claimed
                              ? AppPalette.emerald
                              : AppPalette.neonPink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              PlaqueButton(
                label: Lingo.line(a.claimed ? Ph.btnClaimed : Ph.btnClaim),
                pink: a.ready,
                width: 96,
                height: 38,
                fontSize: 11.5,
                enabled: a.ready,
                onTap: () => _claimAchievement(i),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStats() {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _stats.values.length,
      itemBuilder: (BuildContext context, int i) {
        final String label = Lingo.line(
          Ph.statList[i.clamp(0, Ph.statList.length - 1)],
        );
        final int val = _stats.values[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppPalette.cardBg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppPalette.cardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              StrokedText(
                Lingo.money(val),
                size: 15,
                color: AppPalette.gold,
              ),
            ],
          ),
        );
      },
    );
  }
}
