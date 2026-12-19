//! pariapp: game engine of Plinko Drop.
//!
//! All Plinko+ physics paths, multipliers, wins, ball skins, lab upgrades,
//! bonus timers, wallet, save encryption and string constants live here.

pub mod extras;
pub mod ghost;
pub mod phrasebook;
pub mod phrasebook_data;
pub mod player;
pub mod plinko;
pub mod progress;
pub mod seal;
pub mod shoe;
pub mod wire;

use extras::*;
use phrasebook::Phrasebook;
use player::{prefs, Player};
use plinko::*;
use progress::{quest, stat, ACHIEVEMENTS, BETS};
use shoe::{knot, Shoe};
use wire::{Slate, Spool};

/// Effective multiplier thresholds that trigger Big, Mega, Super, Epic, Legendary win overlays.
const WIN_LADDER: [u64; 5] = [15, 25, 50, 100, 200];

pub mod op {
    pub const HELLO: u32 = 0x68e4;
    pub const HUB: u32 = 0x2ba9;
    pub const SET_BET: u32 = 0xb222;
    pub const SET_RISK: u32 = 0x3c14;
    pub const SET_BALLS: u32 = 0x4d28;
    pub const SELECT_ARENA: u32 = 0x5e39;
    pub const DROP: u32 = 0x719f;
    pub const FORCE_WIN: u32 = 0x71a0;
    pub const EQUIP_BALL: u32 = 0x9a11;
    pub const BUY_BALL: u32 = 0x9a12;
    pub const UPGRADE_LAB: u32 = 0x9a13;
    pub const GAMBLE: u32 = 0x7eb0;
    pub const GAMBLE_END: u32 = 0x8225;
    pub const PICK_VIEW: u32 = 0x63bc;
    pub const PICK_CHOOSE: u32 = 0x5ce1;
    pub const VAULT_OPEN: u32 = 0x4f3a;
    pub const WHEEL_VIEW: u32 = 0x3617;
    pub const WHEEL_SPIN: u32 = 0x5408;
    pub const DAILY_VIEW: u32 = 0x03b3;
    pub const DAILY_CLAIM: u32 = 0x8b94;
    pub const HOURLY_CLAIM: u32 = 0x7f19;
    pub const MISSIONS: u32 = 0x9152;
    pub const MISSION_CLAIM: u32 = 0x638f;
    pub const ACHIEVEMENTS: u32 = 0x5660;
    pub const ACH_CLAIM: u32 = 0x4e95;
    pub const STATS: u32 = 0x1e3e;
    pub const SWITCH: u32 = 0xa1ab;
    pub const WIPE: u32 = 0xe06c;
    pub const SAVE: u32 = 0x9251;
    pub const TEXT: u32 = 0x886a;
    pub const TEXT_COUNT: u32 = 0x0a07;
    pub const REFILL: u32 = 0x85b8;
    pub const ARENA_INFO: u32 = 0x964d;
}

pub mod refusal {
    pub const NONE: u8 = 0;
    pub const LOCKED: u8 = 1;
    pub const COINS: u8 = 2;
    pub const BUSY: u8 = 3;
}

pub struct Table {
    player: Player,
    book: Phrasebook,
    rng: Shoe,
    key: u64,
    inbound: u64,
    outbound: u64,
    gamble_pot: u64,
    gamble_rounds: u8,
    level_ups: u32,
    level_bonus: u64,
    dirty: bool,
}

fn until(last: i64, gap: i64, now: i64) -> u32 {
    let left = last.saturating_add(gap) - now;
    left.clamp(0, u32::MAX as i64) as u32
}

impl Table {
    fn rise(blob: &[u8], seed: u64) -> Self {
        let player = Player::unpack(blob, seed).unwrap_or_else(|| Player::fresh(seed));
        Table {
            player,
            book: Phrasebook::open(),
            rng: Shoe::cut(knot(&[seed, 0x504C_4E4B])),
            key: seal::k_link(seed),
            inbound: 0,
            outbound: 0,
            gamble_pot: 0,
            gamble_rounds: 0,
            level_ups: 0,
            level_bonus: 0,
            dirty: false,
        }
    }

    fn level(&self) -> u32 {
        self.player.level
    }

    fn max_seat(&self) -> usize {
        progress::max_bet_seat(self.player.level)
    }

    fn bet(&self) -> u64 {
        BETS[(self.player.bet_seat as usize).min(self.max_seat())]
    }

    fn credit(&mut self, amount: u64) {
        if amount == 0 {
            return;
        }
        self.player.coins.add(amount);
        self.player.bump(stat::WON_TOTAL, amount);
        self.player.peak(stat::BIGGEST, amount);
        self.note(quest::WIN_COINS, amount);
        self.dirty = true;
    }

    fn gift(&mut self, amount: u64) {
        self.player.coins.add(amount);
        self.dirty = true;
    }

    fn note(&mut self, kind: u8, amount: u64) {
        for mission in self.player.missions.iter_mut() {
            if mission.kind == kind && !mission.claimed {
                mission.progress = (mission.progress + amount).min(mission.target);
            }
        }
    }

    fn gain_xp(&mut self, amount: u64) {
        let player = &mut self.player;
        if player.level >= progress::LEVEL_CAP {
            return;
        }
        player.xp += amount;
        while player.level < progress::LEVEL_CAP && player.xp >= progress::xp_need(player.level) {
            player.xp -= progress::xp_need(player.level);
            player.level += 1;
            let reward = progress::level_reward(player.level);
            player.coins.add(reward);
            self.level_ups += 1;
            self.level_bonus += reward;
        }
    }

    fn refresh_day(&mut self) {
        let today = self.player.today();
        if today != self.player.mission_day {
            self.player.mission_day = today;
            self.player.missions = progress::roll_missions(today, self.player.seed, self.player.level);
            self.dirty = true;
        }
    }

    fn missions_ready(&self) -> u8 {
        self.player.missions.iter().filter(|m| m.ready()).count() as u8
    }

    fn achievements_ready(&self) -> u8 {
        ACHIEVEMENTS
            .iter()
            .enumerate()
            .filter(|(index, (which, need, _))| {
                self.player.achieved & (1 << index) == 0 && self.player.stat_value(*which) >= *need
            })
            .count() as u8
    }

    fn serve(&mut self, code: u32, body: &[u8]) -> Vec<u8> {
        let mut eye = Spool::on(body);
        let tz = eye.i32() as i64;
        let unix = eye.i64();
        self.player.wind(unix, tz);
        self.refresh_day();
        if code != op::GAMBLE {
            self.gamble_pot = 0;
            self.gamble_rounds = 0;
        }

        let mut pen = Slate::new();
        pen.u16(code as u16).u8(0x40);

        match code {
            op::HELLO | op::HUB => self.emit_hub(&mut pen),
            op::SET_BET => {
                let seat = eye.u8() as usize;
                if seat <= self.max_seat() {
                    self.player.bet_seat = seat as u8;
                    self.dirty = true;
                }
                self.emit_hub(&mut pen);
            }
            op::SET_RISK => {
                let risk = eye.u8().min(2);
                self.player.risk = risk;
                self.dirty = true;
                self.emit_hub(&mut pen);
            }
            op::SET_BALLS => {
                let count = match eye.u8() {
                    3 => 3,
                    5 => 5,
                    _ => 1,
                };
                self.player.ball_count = count;
                self.dirty = true;
                self.emit_hub(&mut pen);
            }
            op::SELECT_ARENA => {
                let arena = eye.u8().min((ARENA_COUNT - 1) as u8);
                if self.level() >= ARENAS[arena as usize].unlock_level {
                    self.player.arena = arena;
                    self.dirty = true;
                }
                self.emit_hub(&mut pen);
            }
            op::EQUIP_BALL => {
                let ball = eye.u8().min((BALL_KINDS - 1) as u8);
                if self.player.balls_owned & (1 << ball) != 0 {
                    self.player.equipped_ball = ball;
                    self.dirty = true;
                }
                self.emit_hub(&mut pen);
            }
            op::BUY_BALL => {
                let ball = eye.u8().min((BALL_KINDS - 1) as u8) as usize;
                let owned = self.player.balls_owned & (1 << ball) != 0;
                let cost = BALLS[ball].cost;
                let ok = !owned && self.player.coins.take(cost);
                if ok {
                    self.player.balls_owned |= 1 << ball;
                    self.player.equipped_ball = ball as u8;
                    self.player.bump(stat::UPGRADES_BOUGHT, 1);
                    self.dirty = true;
                }
                pen.bit(ok);
                self.emit_hub(&mut pen);
            }
            op::UPGRADE_LAB => {
                let kind = (eye.u8() as usize).min(UPGRADE_KINDS - 1);
                let cur = self.player.upgrades[kind];
                let cost = upgrade_cost(kind, cur);
                let ok = cur < MAX_UPGRADE_LEVEL && self.player.coins.take(cost);
                if ok {
                    self.player.upgrades[kind] = cur + 1;
                    self.player.bump(stat::UPGRADES_BOUGHT, 1);
                    self.dirty = true;
                }
                pen.bit(ok);
                self.emit_hub(&mut pen);
            }
            op::DROP => {
                self.drop_balls(&mut pen, 0);
            }
            op::FORCE_WIN => {
                let tier = eye.u8().clamp(1, 5);
                self.drop_balls(&mut pen, tier);
            }
            op::GAMBLE => {
                let choice = eye.u8() & 1;
                self.gamble(choice, &mut pen);
            }
            op::GAMBLE_END => self.emit_purse(&mut pen),
            op::PICK_VIEW => self.emit_pick(&mut pen, false),
            op::PICK_CHOOSE => {
                let tile = eye.u8() as usize;
                let mut prize = 0;
                let mut opened = false;
                if let Some(found) = self.player.pick.choose(tile) {
                    prize = found;
                    opened = true;
                    self.dirty = true;
                }
                let finished = self.player.pick.active && self.player.pick.done;
                if finished {
                    let total = self.player.pick.total;
                    self.credit(total);
                }
                pen.bit(opened).u64(prize);
                self.emit_pick(&mut pen, finished);
                if finished {
                    self.player.pick = Pick::idle();
                }
            }
            op::VAULT_OPEN => {
                let now = self.player.clock;
                let ready = until(self.player.last_vault, VAULT_GAP, now) == 0;
                let ok = ready && !self.player.pick.active;
                if ok {
                    self.player.last_vault = now;
                    self.player.pick = Pick::open(vault_unit(self.level()), &mut self.rng);
                    self.player.bump(stat::PICKS, 1);
                    self.dirty = true;
                }
                pen.bit(ok);
                self.emit_pick(&mut pen, false);
            }
            op::WHEEL_VIEW => self.emit_wheel(&mut pen),
            op::WHEEL_SPIN => {
                let now = self.player.clock;
                let ok = until(self.player.last_wheel, WHEEL_GAP, now) == 0;
                let mut slice = 0usize;
                let mut prize = 0u64;
                if ok {
                    slice = wheel_roll(&mut self.rng);
                    prize = WHEEL_MULTS[slice] * wheel_unit(self.level());
                    self.player.last_wheel = now;
                    self.gift(prize);
                    self.player.bump(stat::WHEEL, 1);
                    self.note(quest::WHEEL, 1);
                }
                pen.bit(ok).u8(slice as u8).u64(prize);
                self.emit_wheel(&mut pen);
            }
            op::DAILY_VIEW => self.emit_daily(&mut pen),
            op::DAILY_CLAIM => {
                let today = self.player.today();
                let ok = self.player.daily_day != today;
                let mut prize = 0;
                if ok {
                    if self.player.daily_day == today - 1 {
                        self.player.daily_streak += 1;
                    } else {
                        self.player.daily_streak = 1;
                    }
                    self.player.daily_day = today;
                    let seat = (self.player.daily_streak as usize - 1) % 7;
                    prize = daily_prize(seat, self.level());
                    self.gift(prize);
                    self.player.bump(stat::DAILY, 1);
                }
                pen.bit(ok).u64(prize);
                self.emit_daily(&mut pen);
            }
            op::HOURLY_CLAIM => {
                let now = self.player.clock;
                let ok = until(self.player.last_hourly, HOURLY_GAP, now) == 0;
                let mut prize = 0;
                if ok {
                    prize = hourly_prize(self.level());
                    self.player.last_hourly = now;
                    self.gift(prize);
                    self.player.bump(stat::HOURLY, 1);
                }
                pen.bit(ok).u64(prize);
                self.emit_hub(&mut pen);
            }
            op::MISSIONS => self.emit_missions(&mut pen),
            op::MISSION_CLAIM => {
                let seat = (eye.u8() as usize).min(2);
                let mission = self.player.missions[seat];
                let ok = mission.ready();
                if ok {
                    self.player.missions[seat].claimed = true;
                    self.gift(mission.reward);
                    self.player.bump(stat::MISSIONS, 1);
                }
                pen.bit(ok).u64(if ok { mission.reward } else { 0 });
                self.emit_missions(&mut pen);
            }
            op::ACHIEVEMENTS => self.emit_achievements(&mut pen),
            op::ACH_CLAIM => {
                let index = eye.u8() as usize;
                let mut reward = 0;
                if let Some((which, need, prize)) = ACHIEVEMENTS.get(index).copied() {
                    let open = self.player.achieved & (1 << index) == 0;
                    if open && self.player.stat_value(which) >= need {
                        self.player.achieved |= 1 << index;
                        reward = prize;
                        self.gift(prize);
                    }
                }
                pen.bit(reward > 0).u64(reward);
                self.emit_achievements(&mut pen);
            }
            op::STATS => {
                pen.len16(stat::COUNT);
                for value in self.player.stats {
                    pen.u64(value);
                }
                pen.u32(self.player.achieved.count_ones())
                    .u32(ACHIEVEMENTS.len() as u32);
                self.emit_purse(&mut pen);
            }
            op::SWITCH => {
                let bit = eye.u32();
                let on = eye.bit();
                if on {
                    self.player.switches |= bit;
                } else {
                    self.player.switches &= !bit;
                }
                self.dirty = true;
                self.emit_hub(&mut pen);
            }
            op::WIPE => {
                let keep = self.player.switches
                    & (prefs::ADULT
                        | prefs::NOTICE_ASKED
                        | prefs::NOTICE_ON
                        | prefs::SOUND
                        | prefs::MUSIC
                        | prefs::HAPTICS
                        | prefs::TURBO);
                let (clock, tz) = (self.player.clock, self.player.tz);
                let seed = self.rng.deal();
                self.player = Player::fresh(seed);
                self.player.switches = keep;
                self.player.wind(clock, tz);
                self.refresh_day();
                self.dirty = true;
                self.emit_hub(&mut pen);
            }
            op::SAVE => {
                let blob = self.player.pack();
                pen.blob(&blob);
                self.dirty = false;
            }
            op::TEXT => {
                let id = eye.u16();
                pen.blob(self.book.entry(id));
            }
            op::TEXT_COUNT => {
                pen.u32(self.book.len() as u32);
            }
            op::REFILL => {
                let ok = self.player.coins() < BETS[2];
                if ok {
                    self.gift(REFILL);
                }
                pen.bit(ok).u64(if ok { REFILL } else { 0 });
                self.emit_hub(&mut pen);
            }
            op::ARENA_INFO => {
                let arena_idx = (eye.u8() as usize).min(ARENA_COUNT - 1);
                self.emit_arena_info(arena_idx, &mut pen);
            }
            _ => {}
        }

        let mut frame = pen.into_bytes();
        if frame.len() > 2 {
            frame[2] |= self.dirty as u8;
        }
        frame
    }

    fn drop_balls(&mut self, pen: &mut Slate, forced_tier: u8) {
        let arena_idx = (self.player.arena as usize).min(ARENA_COUNT - 1);
        let risk_idx = (self.player.risk as usize).min(RISK_COUNT - 1);
        let ball_idx = (self.player.equipped_ball as usize).min(BALL_KINDS - 1);
        let ball_count = self.player.ball_count.clamp(1, 5);
        let bet_per_ball = self.bet();
        let total_bet = bet_per_ball.saturating_mul(ball_count as u64);

        if !self.player.coins.take(total_bet) {
            pen.bit(false).u8(refusal::COINS);
            self.emit_purse(pen);
            return;
        }
        self.dirty = true;

        let fever_active = self.player.fever_left > 0 || forced_tier >= 4;
        let mut outcome = simulate_drop(
            arena_idx,
            risk_idx,
            ball_idx,
            ball_count,
            bet_per_ball,
            fever_active,
            &self.player.upgrades,
            &mut self.rng,
        );
        if forced_tier > 0 && !outcome.flights.is_empty() {
            let target_mult = WIN_LADDER[(forced_tier as usize - 1).min(4)];
            let rows = ARENAS[arena_idx].rows as usize;
            let f = &mut outcome.flights[0];
            f.turns = vec![1i8; rows];
            f.bucket = (BUCKET_COUNT - 1) as u8;
            f.tile = if forced_tier >= 4 { 7 } else { 6 };
            f.base_mult = TILE_MULTS[f.tile as usize];
            f.portal_mult = if forced_tier >= 4 { 2 } else { 1 };
            f.bumper_hits = 2;
            f.bumper_coins = bet_per_ball;
            f.payout = bet_per_ball * target_mult / 2 + f.bumper_coins;
            outcome.best_mult = target_mult;
            outcome.total_win = outcome.flights.iter().map(|x| x.payout).sum::<u64>() + outcome.combo_bonus;
        }

        if fever_active {
            self.player.fever_left = self.player.fever_left.saturating_sub(1);
            if self.player.fever_left == 0 {
                self.player.fever_gauge = 0;
            }
        } else {
            let add_gauge = BALLS[ball_idx].fever_charge.saturating_mul(ball_count.min(2));
            self.player.fever_gauge = (self.player.fever_gauge + add_gauge).min(100);
            if self.player.fever_gauge >= 100 {
                self.player.fever_left = 5;
                self.player.bump(stat::FEVER_TRIGGERS, 1);
                self.note(quest::FEVER, 1);
            }
        }

        self.player.bump(stat::DROPS, 1);
        self.player.bump(stat::BALLS_DROPPED, ball_count as u64);
        self.player.bump(stat::BET_TOTAL, total_bet);
        self.player.bump(stat::DROPS_A + arena_idx, 1);
        self.player.peak(stat::BEST_MULT, outcome.best_mult);

        let mut total_bumpers = 0u64;
        let mut total_portals = 0u64;
        for f in &outcome.flights {
            total_bumpers += f.bumper_hits as u64;
            if f.portal_mult > 1 {
                total_portals += 1;
            }
        }
        self.player.bump(stat::BUMPER_HITS, total_bumpers);
        self.player.bump(stat::PORTAL_HITS, total_portals);

        self.note(quest::DROP_BALLS, ball_count as u64);
        self.note(quest::PLAY_ARENA_0 + arena_idx as u8, 1);
        self.note(quest::BET_COINS, total_bet);
        self.note(quest::BUMPERS, total_bumpers);
        if ball_count > 1 {
            self.note(quest::MULTI_DROP, 1);
        }

        let tier = WIN_LADDER.iter().filter(|step| outcome.best_mult >= **step).count() as u8;
        if tier > 0 {
            self.player.bump(stat::BIG_WINS, 1);
            self.note(quest::BIG_WIN, 1);
        }

        self.credit(outcome.total_win);
        self.gain_xp(progress::xp_for_drop(total_bet, ball_count));

        if outcome.vault_triggered && !self.player.pick.active {
            self.player.pick = Pick::open(bet_per_ball.max(500), &mut self.rng);
            self.player.bump(stat::PICKS, 1);
        }

        let gamble_ok = outcome.total_win > 0;
        if gamble_ok {
            self.gamble_pot = outcome.total_win;
            self.gamble_rounds = 0;
        }

        pen.bit(true).u8(refusal::NONE);
        pen.u8(outcome.arena)
            .u8(outcome.risk)
            .u8(outcome.ball_kind)
            .u64(outcome.bet_per_ball)
            .u8(outcome.ball_count)
            .bit(outcome.fever_active)
            .u8(outcome.fever_mult)
            .u8(self.player.fever_gauge)
            .u8(self.player.fever_left)
            .len16(outcome.flights.len());
        for f in &outcome.flights {
            pen.len16(f.turns.len());
            for t in &f.turns {
                pen.i8(*t);
            }
            pen.u8(f.bucket)
                .u8(f.tile)
                .u64(f.base_mult)
                .u8(f.portal_mult)
                .u8(f.bumper_hits)
                .u64(f.bumper_coins)
                .u64(f.payout);
        }
        pen.u64(outcome.combo_bonus)
            .u64(outcome.total_win)
            .u64(outcome.best_mult)
            .bit(outcome.vault_triggered)
            .bit(gamble_ok)
            .u8(tier)
            .u32(self.level_ups)
            .u64(self.level_bonus)
            .u8(self.max_seat() as u8)
            .u8(self.missions_ready());

        self.level_ups = 0;
        self.level_bonus = 0;
        self.emit_purse(pen);
    }

    fn gamble(&mut self, choice: u8, pen: &mut Slate) {
        let pot = self.gamble_pot;
        if pot == 0 || self.gamble_rounds >= GAMBLE_ROUNDS {
            pen.bit(false).u8(0).bit(false).u64(0).u8(0).bit(false);
            self.emit_purse(pen);
            return;
        }
        let face = self.rng.under(2) as u8;
        let won = face == choice;
        if won {
            self.player.coins.add(pot);
            self.player.bump(stat::WON_TOTAL, pot);
            self.player.peak(stat::BIGGEST, pot * 2);
            self.player.bump(stat::GAMBLE_WINS, 1);
            self.note(quest::GAMBLE, 1);
            self.gamble_pot = pot * 2;
            self.gamble_rounds += 1;
        } else {
            if !self.player.coins.take(pot) {
                let all = self.player.coins();
                self.player.coins.take(all);
            }
            self.gamble_pot = 0;
        }
        self.dirty = true;
        let more = won && self.gamble_rounds < GAMBLE_ROUNDS && self.gamble_pot * 2 <= GAMBLE_CAP;
        pen.bit(true)
            .u8(face)
            .bit(won)
            .u64(self.gamble_pot)
            .u8(self.gamble_rounds)
            .bit(more);
        if !more {
            self.gamble_pot = 0;
        }
        self.emit_purse(pen);
    }

    fn emit_purse(&self, pen: &mut Slate) {
        let player = &self.player;
        pen.u64(player.coins())
            .u32(player.level)
            .u64(player.xp)
            .u64(progress::xp_need(player.level));
    }

    fn emit_hub(&self, pen: &mut Slate) {
        let player = &self.player;
        let now = player.clock;
        let today = player.today();
        self.emit_purse(pen);
        pen.u8((player.bet_seat as usize).min(self.max_seat()) as u8)
            .u8(self.max_seat() as u8)
            .len16(BETS.len());
        for bet in BETS {
            pen.u64(bet);
        }
        pen.u8(player.risk)
            .u8(player.ball_count)
            .u8(player.arena)
            .u8(player.equipped_ball)
            .u8(player.balls_owned)
            .u8(player.fever_gauge)
            .u8(player.fever_left);

        // Current arena board definition
        let arena_spec = &ARENAS[(player.arena as usize).min(ARENA_COUNT - 1)];
        let risk_idx = (player.risk as usize).min(RISK_COUNT - 1);
        pen.u8(arena_spec.rows)
            .u32(arena_spec.bonus_pct)
            .u8(arena_spec.bumpers)
            .u8(arena_spec.portals)
            .len16(BUCKET_COUNT);
        for b in 0..BUCKET_COUNT {
            let tile = arena_spec.tiles[risk_idx][b];
            pen.u8(tile).u64(TILE_MULTS[tile as usize]);
        }

        // All arenas
        pen.len16(ARENA_COUNT);
        for a in &ARENAS {
            pen.u8(a.rows)
                .u32(a.unlock_level)
                .u32(a.bonus_pct)
                .u8(a.bumpers)
                .u8(a.portals)
                .bit(player.level >= a.unlock_level);
        }

        // All 5 balls
        pen.len16(BALL_KINDS);
        for b in &BALLS {
            let owned = player.balls_owned & (1 << b.id) != 0;
            pen.u64(b.cost)
                .u32(b.bonus_pct)
                .u8(b.fever_charge)
                .bit(owned);
        }

        // All 4 lab upgrades
        pen.len16(UPGRADE_KINDS);
        for k in 0..UPGRADE_KINDS {
            let lvl = player.upgrades[k];
            pen.u8(lvl)
                .u8(MAX_UPGRADE_LEVEL)
                .u64(upgrade_cost(k, lvl))
                .u32(upgrade_effect_pct(k, lvl));
        }

        pen.u32(player.switches)
            .u32(until(player.last_hourly, HOURLY_GAP, now))
            .u64(hourly_prize(player.level))
            .u32(until(player.last_wheel, WHEEL_GAP, now))
            .u32(until(player.last_vault, VAULT_GAP, now))
            .bit(player.daily_day != today)
            .u32(player.seconds_to_midnight() as u32)
            .u8(self.missions_ready())
            .u8(self.achievements_ready())
            .bit(player.coins() < BETS[2])
            .bit(player.pick.active)
            .u64(player.stats[stat::BALLS_DROPPED])
            .u64(player.stats[stat::BIGGEST]);
    }

    fn emit_pick(&self, pen: &mut Slate, finished: bool) {
        let pick = &self.player.pick;
        pen.bit(pick.active).u64(pick.unit).len16(PICK_TILES);
        for tile in 0..PICK_TILES {
            let open = pick.revealed & (1 << tile) != 0;
            pen.bit(open);
            pen.u64(if open || finished { pick.board[tile] } else { 0 });
        }
        pen.u8(pick.picks_left)
            .u64(pick.total)
            .bit(pick.done)
            .bit(finished);
        self.emit_purse(pen);
    }

    fn emit_wheel(&self, pen: &mut Slate) {
        let player = &self.player;
        let unit = wheel_unit(player.level);
        pen.u32(until(player.last_wheel, WHEEL_GAP, player.clock))
            .len16(WHEEL_SLICES);
        for mult in WHEEL_MULTS {
            pen.u64(mult * unit);
        }
        self.emit_purse(pen);
    }

    fn emit_daily(&self, pen: &mut Slate) {
        let player = &self.player;
        let today = player.today();
        let ready = player.daily_day != today;
        let alive = player.daily_day >= today - 1;
        let done_in_cycle = if alive { player.daily_streak as usize % 7 } else { 0 };
        let claimed = if !ready && done_in_cycle == 0 && player.daily_streak > 0 {
            7
        } else {
            done_in_cycle
        };
        pen.bit(ready)
            .u8(claimed as u8)
            .u32(player.seconds_to_midnight() as u32)
            .len16(7);
        for seat in 0..7 {
            pen.u64(daily_prize(seat, player.level));
        }
        self.emit_purse(pen);
    }

    fn emit_missions(&self, pen: &mut Slate) {
        let player = &self.player;
        pen.u32(player.seconds_to_midnight() as u32).len16(3);
        for mission in &player.missions {
            pen.u8(mission.kind)
                .u64(mission.target)
                .u64(mission.progress.min(mission.target))
                .u64(mission.reward)
                .bit(mission.claimed)
                .bit(mission.ready());
        }
        self.emit_purse(pen);
    }

    fn emit_achievements(&self, pen: &mut Slate) {
        let player = &self.player;
        pen.len16(ACHIEVEMENTS.len());
        for (index, (which, need, reward)) in ACHIEVEMENTS.iter().enumerate() {
            let claimed = player.achieved & (1 << index) != 0;
            let have = player.stat_value(*which);
            pen.u8(*which as u8)
                .u64(*need)
                .u64(have.min(*need))
                .u64(*reward)
                .bit(claimed)
                .bit(!claimed && have >= *need);
        }
        self.emit_purse(pen);
    }

    fn emit_arena_info(&self, arena_idx: usize, pen: &mut Slate) {
        let spec = &ARENAS[arena_idx];
        pen.u8(spec.id)
            .u8(spec.rows)
            .u32(spec.unlock_level)
            .u32(spec.bonus_pct)
            .u8(spec.bumpers)
            .u8(spec.portals)
            .len16(RISK_COUNT);
        for r in 0..RISK_COUNT {
            pen.len16(BUCKET_COUNT);
            for b in 0..BUCKET_COUNT {
                let tile = spec.tiles[r][b];
                pen.u8(tile).u64(TILE_MULTS[tile as usize]);
            }
        }
        self.emit_purse(pen);
    }
}

fn borrowed<'a>(ptr: *const u8, len: usize) -> &'a [u8] {
    if ptr.is_null() || len == 0 {
        &[]
    } else {
        unsafe { core::slice::from_raw_parts(ptr, len) }
    }
}

#[no_mangle]
pub extern "C" fn px_rise(save: *const u8, save_len: usize, seed: u64, key_out: *mut u64) -> *mut Table {
    let table = Box::new(Table::rise(borrowed(save, save_len), seed));
    if let Some(slot) = unsafe { key_out.as_mut() } {
        *slot = table.key;
    }
    Box::into_raw(table)
}

#[no_mangle]
pub extern "C" fn px_deal(
    table: *mut Table,
    code: u32,
    data: *const u8,
    data_len: usize,
    reply_len: *mut usize,
) -> *mut u8 {
    let (Some(table), Some(reply_len)) = (unsafe { table.as_mut() }, unsafe { reply_len.as_mut() }) else {
        return core::ptr::null_mut();
    };
    let mut request = borrowed(data, data_len).to_vec();
    seal::stir(&mut request, table.key, table.inbound, seal::DIR_UP);
    table.inbound = table.inbound.wrapping_add(1);
    let mut reply = table.serve(code, &request);
    seal::stir(&mut reply, table.key, table.outbound, seal::DIR_DOWN);
    table.outbound = table.outbound.wrapping_add(1);
    reply.shrink_to_fit();
    let mut reply = core::mem::ManuallyDrop::new(reply);
    *reply_len = reply.len();
    reply.as_mut_ptr()
}

#[no_mangle]
pub extern "C" fn px_alloc(len: usize) -> *mut u8 {
    let mut buf = vec![0u8; len.max(1)];
    buf.shrink_to_fit();
    let mut buf = core::mem::ManuallyDrop::new(buf);
    buf.as_mut_ptr()
}

#[no_mangle]
pub extern "C" fn px_shed(reply: *mut u8, reply_len: usize) {
    if !reply.is_null() {
        let cap = reply_len.max(1);
        unsafe { drop(Vec::from_raw_parts(reply, cap, cap)) };
    }
}

#[no_mangle]
pub extern "C" fn px_rest(table: *mut Table) {
    if !table.is_null() {
        unsafe { drop(Box::from_raw(table)) };
    }
}
