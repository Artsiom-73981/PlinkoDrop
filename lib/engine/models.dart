import '../minted/prop.dart';
import 'croupier.dart';
import 'lingo.dart';

final class PurseModel {
  const PurseModel({
    required this.coins,
    required this.level,
    required this.xp,
    required this.xpNeed,
  });

  factory PurseModel.read(Receipt r) {
    return PurseModel(
      coins: r.u64(),
      level: r.u32(),
      xp: r.u64(),
      xpNeed: r.u64(),
    );
  }

  final int coins;
  final int level;
  final int xp;
  final int xpNeed;

  double get xpProgress => xpNeed > 0 ? (xp / xpNeed).clamp(0.0, 1.0) : 0.0;
}

final class BucketModel {
  const BucketModel({required this.tile, required this.mult});
  final int tile;
  final int mult;

  String get asset => Lingo.unmask(
        Prop.artTileList[tile.clamp(0, Prop.artTileList.length - 1)],
      );
}

final class ArenaCardModel {
  const ArenaCardModel({
    required this.id,
    required this.rows,
    required this.unlockLevel,
    required this.bonusPct,
    required this.bumpers,
    required this.portals,
    required this.unlocked,
  });

  final int id;
  final int rows;
  final int unlockLevel;
  final int bonusPct;
  final int bumpers;
  final int portals;
  final bool unlocked;
}

final class BallItemModel {
  const BallItemModel({
    required this.id,
    required this.cost,
    required this.bonusPct,
    required this.feverCharge,
    required this.owned,
  });

  final int id;
  final int cost;
  final int bonusPct;
  final int feverCharge;
  final bool owned;

  String get asset => Lingo.unmask(
        Prop.artBallList[id.clamp(0, Prop.artBallList.length - 1)],
      );
}

final class UpgradeItemModel {
  const UpgradeItemModel({
    required this.kind,
    required this.level,
    required this.maxLevel,
    required this.cost,
    required this.effectPct,
  });

  final int kind;
  final int level;
  final int maxLevel;
  final int cost;
  final int effectPct;

  bool get maxed => level >= maxLevel;
}

final class HubModel {
  HubModel.read(Receipt r)
      : purse = PurseModel.read(r),
        betSeat = r.u8(),
        maxSeat = r.u8(),
        bets = List<int>.generate(r.len16(), (_) => r.u64()),
        risk = r.u8(),
        ballCount = r.u8(),
        arena = r.u8(),
        equippedBall = r.u8(),
        ballsOwnedMask = r.u8(),
        feverGauge = r.u8(),
        feverLeft = r.u8(),
        rows = r.u8(),
        arenaBonusPct = r.u32(),
        bumpers = r.u8(),
        portals = r.u8(),
        buckets = List<BucketModel>.generate(
          r.len16(),
          (_) => BucketModel(tile: r.u8(), mult: r.u64()),
        ),
        arenas = List<ArenaCardModel>.generate(
          r.len16(),
          (int idx) => ArenaCardModel(
            id: idx,
            rows: r.u8(),
            unlockLevel: r.u32(),
            bonusPct: r.u32(),
            bumpers: r.u8(),
            portals: r.u8(),
            unlocked: r.bit(),
          ),
        ),
        balls = List<BallItemModel>.generate(
          r.len16(),
          (int idx) => BallItemModel(
            id: idx,
            cost: r.u64(),
            bonusPct: r.u32(),
            feverCharge: r.u8(),
            owned: r.bit(),
          ),
        ),
        upgrades = List<UpgradeItemModel>.generate(
          r.len16(),
          (int idx) => UpgradeItemModel(
            kind: idx,
            level: r.u8(),
            maxLevel: r.u8(),
            cost: r.u64(),
            effectPct: r.u32(),
          ),
        ),
        switches = r.u32(),
        hourlyLeft = r.u32(),
        hourlyPrize = r.u64(),
        wheelLeft = r.u32(),
        vaultLeft = r.u32(),
        dailyReady = r.bit(),
        midnightLeft = r.u32(),
        missionsReady = r.u8(),
        achievementsReady = r.u8(),
        canRefill = r.bit(),
        pickActive = r.bit(),
        totalBallsDropped = r.u64(),
        biggestWin = r.u64();

  final PurseModel purse;
  final int betSeat;
  final int maxSeat;
  final List<int> bets;
  final int risk;
  final int ballCount;
  final int arena;
  final int equippedBall;
  final int ballsOwnedMask;
  final int feverGauge;
  final int feverLeft;
  final int rows;
  final int arenaBonusPct;
  final int bumpers;
  final int portals;
  final List<BucketModel> buckets;
  final List<ArenaCardModel> arenas;
  final List<BallItemModel> balls;
  final List<UpgradeItemModel> upgrades;
  final int switches;
  final int hourlyLeft;
  final int hourlyPrize;
  final int wheelLeft;
  final int vaultLeft;
  final bool dailyReady;
  final int midnightLeft;
  final int missionsReady;
  final int achievementsReady;
  final bool canRefill;
  final bool pickActive;
  final int totalBallsDropped;
  final int biggestWin;

  int get currentBet =>
      bets.isEmpty ? 100 : bets[betSeat.clamp(0, bets.length - 1)];
  int get totalBet => currentBet * ballCount;
  bool hasPref(int bit) => (switches & bit) != 0;
  String get equippedBallAsset => Lingo.unmask(
        Prop.artBallList[equippedBall.clamp(0, Prop.artBallList.length - 1)],
      );
}

final class BallFlightModel {
  const BallFlightModel({
    required this.turns,
    required this.bucket,
    required this.tile,
    required this.baseMult,
    required this.portalMult,
    required this.bumperHits,
    required this.bumperCoins,
    required this.payout,
  });

  factory BallFlightModel.read(Receipt r) {
    final int turnCount = r.len16();
    final List<int> turns = List<int>.generate(turnCount, (_) => r.i8());
    return BallFlightModel(
      turns: turns,
      bucket: r.u8(),
      tile: r.u8(),
      baseMult: r.u64(),
      portalMult: r.u8(),
      bumperHits: r.u8(),
      bumperCoins: r.u64(),
      payout: r.u64(),
    );
  }

  final List<int> turns;
  final int bucket;
  final int tile;
  final int baseMult;
  final int portalMult;
  final int bumperHits;
  final int bumperCoins;
  final int payout;
}

final class DropResultModel {
  DropResultModel._({
    required this.ok,
    required this.refusal,
    required this.arena,
    required this.risk,
    required this.ballKind,
    required this.betPerBall,
    required this.ballCount,
    required this.feverActive,
    required this.feverMult,
    required this.feverGauge,
    required this.feverLeft,
    required this.flights,
    required this.comboBonus,
    required this.totalWin,
    required this.bestMult,
    required this.vaultTriggered,
    required this.gambleOk,
    required this.tier,
    required this.levelUps,
    required this.levelBonus,
    required this.maxSeat,
    required this.missionsReady,
    required this.purse,
  });

  factory DropResultModel.read(Receipt r) {
    final bool ok = r.bit();
    final int refusal = r.u8();
    if (!ok) {
      return DropResultModel._(
        ok: false,
        refusal: refusal,
        arena: 0,
        risk: 0,
        ballKind: 0,
        betPerBall: 0,
        ballCount: 1,
        feverActive: false,
        feverMult: 1,
        feverGauge: 0,
        feverLeft: 0,
        flights: const <BallFlightModel>[],
        comboBonus: 0,
        totalWin: 0,
        bestMult: 0,
        vaultTriggered: false,
        gambleOk: false,
        tier: 0,
        levelUps: 0,
        levelBonus: 0,
        maxSeat: 0,
        missionsReady: 0,
        purse: PurseModel.read(r),
      );
    }
    final int arena = r.u8();
    final int risk = r.u8();
    final int ballKind = r.u8();
    final int betPerBall = r.u64();
    final int ballCount = r.u8();
    final bool feverActive = r.bit();
    final int feverMult = r.u8();
    final int feverGauge = r.u8();
    final int feverLeft = r.u8();
    final int flightCount = r.len16();
    final List<BallFlightModel> flights = List<BallFlightModel>.generate(
      flightCount,
      (_) => BallFlightModel.read(r),
    );
    final int comboBonus = r.u64();
    final int totalWin = r.u64();
    final int bestMult = r.u64();
    final bool vaultTriggered = r.bit();
    final bool gambleOk = r.bit();
    final int tier = r.u8();
    final int levelUps = r.u32();
    final int levelBonus = r.u64();
    final int maxSeat = r.u8();
    final int missionsReady = r.u8();
    final PurseModel purse = PurseModel.read(r);
    return DropResultModel._(
      ok: true,
      refusal: refusal,
      arena: arena,
      risk: risk,
      ballKind: ballKind,
      betPerBall: betPerBall,
      ballCount: ballCount,
      feverActive: feverActive,
      feverMult: feverMult,
      feverGauge: feverGauge,
      feverLeft: feverLeft,
      flights: flights,
      comboBonus: comboBonus,
      totalWin: totalWin,
      bestMult: bestMult,
      vaultTriggered: vaultTriggered,
      gambleOk: gambleOk,
      tier: tier,
      levelUps: levelUps,
      levelBonus: levelBonus,
      maxSeat: maxSeat,
      missionsReady: missionsReady,
      purse: purse,
    );
  }

  final bool ok;
  final int refusal;
  final int arena;
  final int risk;
  final int ballKind;
  final int betPerBall;
  final int ballCount;
  final bool feverActive;
  final int feverMult;
  final int feverGauge;
  final int feverLeft;
  final List<BallFlightModel> flights;
  final int comboBonus;
  final int totalWin;
  final int bestMult;
  final bool vaultTriggered;
  final bool gambleOk;
  final int tier;
  final int levelUps;
  final int levelBonus;
  final int maxSeat;
  final int missionsReady;
  final PurseModel purse;
}

final class GambleResultModel {
  GambleResultModel.read(Receipt r)
      : ok = r.bit(),
        face = r.u8(),
        won = r.bit(),
        pot = r.u64(),
        round = r.u8(),
        more = r.bit(),
        purse = PurseModel.read(r);

  final bool ok;
  final int face;
  final bool won;
  final int pot;
  final int round;
  final bool more;
  final PurseModel purse;
}

final class WheelViewModel {
  WheelViewModel.read(Receipt r)
      : waitSeconds = r.u32(),
        slices = List<int>.generate(r.len16(), (_) => r.u64()),
        purse = PurseModel.read(r);

  final int waitSeconds;
  final List<int> slices;
  final PurseModel purse;
}

final class WheelSpinResult {
  WheelSpinResult.read(Receipt r)
      : ok = r.bit(),
        slice = r.u8(),
        prize = r.u64(),
        view = WheelViewModel.read(r);

  final bool ok;
  final int slice;
  final int prize;
  final WheelViewModel view;
}

final class PickTileModel {
  const PickTileModel({required this.open, required this.prize});
  final bool open;
  final int prize;
}

final class PickViewModel {
  PickViewModel.read(Receipt r)
      : active = r.bit(),
        unit = r.u64(),
        tiles = List<PickTileModel>.generate(
          r.len16(),
          (_) => PickTileModel(open: r.bit(), prize: r.u64()),
        ),
        picksLeft = r.u8(),
        total = r.u64(),
        done = r.bit(),
        finished = r.bit(),
        purse = PurseModel.read(r);

  final bool active;
  final int unit;
  final List<PickTileModel> tiles;
  final int picksLeft;
  final int total;
  final bool done;
  final bool finished;
  final PurseModel purse;
}

final class PickStepResult {
  PickStepResult.read(Receipt r)
      : opened = r.bit(),
        prize = r.u64(),
        view = PickViewModel.read(r);

  final bool opened;
  final int prize;
  final PickViewModel view;
}

final class DailyViewModel {
  DailyViewModel.read(Receipt r)
      : ready = r.bit(),
        claimedCount = r.u8(),
        waitSeconds = r.u32(),
        prizes = List<int>.generate(r.len16(), (_) => r.u64()),
        purse = PurseModel.read(r);

  final bool ready;
  final int claimedCount;
  final int waitSeconds;
  final List<int> prizes;
  final PurseModel purse;
}

final class DailyClaimResult {
  DailyClaimResult.read(Receipt r)
      : ok = r.bit(),
        prize = r.u64(),
        view = DailyViewModel.read(r);

  final bool ok;
  final int prize;
  final DailyViewModel view;
}

final class MissionItemModel {
  const MissionItemModel({
    required this.kind,
    required this.target,
    required this.progress,
    required this.reward,
    required this.claimed,
    required this.ready,
  });

  final int kind;
  final int target;
  final int progress;
  final int reward;
  final bool claimed;
  final bool ready;
}

final class MissionsViewModel {
  MissionsViewModel.read(Receipt r)
      : refreshSeconds = r.u32(),
        missions = List<MissionItemModel>.generate(
          r.len16(),
          (_) => MissionItemModel(
            kind: r.u8(),
            target: r.u64(),
            progress: r.u64(),
            reward: r.u64(),
            claimed: r.bit(),
            ready: r.bit(),
          ),
        ),
        purse = PurseModel.read(r);

  final int refreshSeconds;
  final List<MissionItemModel> missions;
  final PurseModel purse;
}

final class AchievementItemModel {
  const AchievementItemModel({
    required this.index,
    required this.whichStat,
    required this.need,
    required this.have,
    required this.reward,
    required this.claimed,
    required this.ready,
  });

  final int index;
  final int whichStat;
  final int need;
  final int have;
  final int reward;
  final bool claimed;
  final bool ready;
}

final class AchievementsViewModel {
  AchievementsViewModel.read(Receipt r)
      : items = List<AchievementItemModel>.generate(
          r.len16(),
          (int idx) => AchievementItemModel(
            index: idx,
            whichStat: r.u8(),
            need: r.u64(),
            have: r.u64(),
            reward: r.u64(),
            claimed: r.bit(),
            ready: r.bit(),
          ),
        ),
        purse = PurseModel.read(r);

  final List<AchievementItemModel> items;
  final PurseModel purse;
}

final class StatsViewModel {
  StatsViewModel.read(Receipt r)
      : values = List<int>.generate(r.len16(), (_) => r.u64()),
        achievedCount = r.u32(),
        achievementsTotal = r.u32(),
        purse = PurseModel.read(r);

  final List<int> values;
  final int achievedCount;
  final int achievementsTotal;
  final PurseModel purse;
}

abstract final class Bank {
  static HubModel hub() => HubModel.read(Croupier.shared.send(Call.hub));
}
