//! Persistent player state and its encrypted save format.

use crate::extras::{Pick, PICK_TILES};
use crate::ghost::Ghost;
use crate::plinko::{BALL_KINDS, UPGRADE_KINDS};
use crate::progress::{self, stat, Mission};
use crate::seal::{encase, k_store, uncase};
use crate::wire::{Slate, Spool};

const FORMAT: u8 = 0x3B;

pub mod prefs {
    pub const HAPTICS: u32 = 1 << 0;
    pub const TUTOR_DONE: u32 = 1 << 1;
    pub const SOUND: u32 = 1 << 2;
    pub const NOTICE_ASKED: u32 = 1 << 3;
    pub const TURBO: u32 = 1 << 4;
    pub const MUSIC: u32 = 1 << 5;
    pub const NOTICE_ON: u32 = 1 << 6;
    pub const ADULT: u32 = 1 << 7;
    pub const DEFAULTS: u32 = SOUND | MUSIC | HAPTICS;
}

pub struct Player {
    pub coins: Ghost,
    pub xp: u64,
    pub level: u32,
    pub bet_seat: u8,
    pub risk: u8,
    pub ball_count: u8,
    pub arena: u8,
    pub equipped_ball: u8,
    pub balls_owned: u8,
    pub upgrades: [u8; UPGRADE_KINDS],
    pub fever_gauge: u8,
    pub fever_left: u8,
    pub seed: u64,
    pub clock: i64,
    pub tz: i64,
    pub last_hourly: i64,
    pub last_wheel: i64,
    pub last_vault: i64,
    pub daily_day: i64,
    pub daily_streak: u32,
    pub mission_day: i64,
    pub missions: [Mission; 3],
    pub achieved: u32,
    pub stats: [u64; stat::COUNT],
    pub switches: u32,
    pub pick: Pick,
}

impl Player {
    pub fn fresh(seed: u64) -> Self {
        Player {
            coins: Ghost::new(progress::START_COINS, seed ^ 0x77),
            xp: 0,
            level: 1,
            bet_seat: 1,
            risk: 1,
            ball_count: 1,
            arena: 0,
            equipped_ball: 0,
            balls_owned: 1, // bitmask: ball 0 owned by default
            upgrades: [0; UPGRADE_KINDS],
            fever_gauge: 0,
            fever_left: 0,
            seed,
            clock: 0,
            tz: 0,
            last_hourly: i64::MIN / 4,
            last_wheel: i64::MIN / 4,
            last_vault: i64::MIN / 4,
            daily_day: i64::MIN / 4,
            daily_streak: 0,
            mission_day: i64::MIN / 4,
            missions: [Mission::blank(); 3],
            achieved: 0,
            stats: [0; stat::COUNT],
            switches: prefs::DEFAULTS,
            pick: Pick::idle(),
        }
    }

    pub fn coins(&self) -> u64 {
        self.coins.get()
    }

    pub fn wind(&mut self, unix: i64, tz: i64) {
        if unix > self.clock {
            self.clock = unix;
        }
        self.tz = tz.clamp(-14 * 3_600, 14 * 3_600);
    }

    pub fn today(&self) -> i64 {
        (self.clock + self.tz).div_euclid(crate::extras::DAY)
    }

    pub fn seconds_to_midnight(&self) -> i64 {
        let local = self.clock + self.tz;
        crate::extras::DAY - local.rem_euclid(crate::extras::DAY)
    }

    pub fn bump(&mut self, index: usize, amount: u64) {
        self.stats[index] = self.stats[index].saturating_add(amount);
    }

    pub fn peak(&mut self, index: usize, value: u64) {
        if value > self.stats[index] {
            self.stats[index] = value;
        }
    }

    pub fn stat_value(&self, index: usize) -> u64 {
        if index == stat::LEVEL {
            self.level as u64
        } else {
            self.stats.get(index).copied().unwrap_or(0)
        }
    }

    pub fn pack(&self) -> Vec<u8> {
        let mut pen = Slate::new();
        pen.u8(FORMAT)
            .u64(self.coins())
            .u64(self.xp)
            .u32(self.level)
            .u8(self.bet_seat)
            .u8(self.risk)
            .u8(self.ball_count)
            .u8(self.arena)
            .u8(self.equipped_ball)
            .u8(self.balls_owned);
        for u in &self.upgrades {
            pen.u8(*u);
        }
        pen.u8(self.fever_gauge)
            .u8(self.fever_left)
            .u64(self.seed)
            .i64(self.clock)
            .i64(self.tz)
            .i64(self.last_hourly)
            .i64(self.last_wheel)
            .i64(self.last_vault)
            .i64(self.daily_day)
            .u32(self.daily_streak)
            .i64(self.mission_day);
        for mission in &self.missions {
            pen.u8(mission.kind)
                .u64(mission.target)
                .u64(mission.progress)
                .u64(mission.reward)
                .bit(mission.claimed);
        }
        pen.u32(self.achieved);
        for value in &self.stats {
            pen.u64(*value);
        }
        pen.u32(self.switches);

        let pick = &self.pick;
        pen.bit(pick.active)
            .u64(pick.unit)
            .u16(pick.revealed)
            .u8(pick.picks_left)
            .u64(pick.total)
            .bit(pick.done);
        for prize in &pick.board {
            pen.u64(*prize);
        }
        encase(&pen.into_bytes(), k_store())
    }

    pub fn unpack(blob: &[u8], fallback_seed: u64) -> Option<Self> {
        let plain = uncase(blob, k_store())?;
        let mut eye = Spool::on(&plain);
        if eye.u8() != FORMAT {
            return None;
        }
        let coins = eye.u64();
        let mut player = Player::fresh(fallback_seed);
        player.coins = Ghost::new(coins, fallback_seed ^ 0x5D);
        player.xp = eye.u64();
        player.level = eye.u32().clamp(1, progress::LEVEL_CAP);
        player.bet_seat = eye.u8();
        player.risk = eye.u8().min(2);
        player.ball_count = eye.u8().clamp(1, 5);
        player.arena = eye.u8().min(2);
        player.equipped_ball = eye.u8().min((BALL_KINDS - 1) as u8);
        player.balls_owned = eye.u8() | 1;
        for u in player.upgrades.iter_mut() {
            *u = eye.u8().min(5);
        }
        player.fever_gauge = eye.u8().min(100);
        player.fever_left = eye.u8();
        player.seed = eye.u64();
        player.clock = eye.i64();
        player.tz = eye.i64();
        player.last_hourly = eye.i64();
        player.last_wheel = eye.i64();
        player.last_vault = eye.i64();
        player.daily_day = eye.i64();
        player.daily_streak = eye.u32();
        player.mission_day = eye.i64();
        for mission in player.missions.iter_mut() {
            mission.kind = eye.u8();
            mission.target = eye.u64().max(1);
            mission.progress = eye.u64();
            mission.reward = eye.u64();
            mission.claimed = eye.bit();
        }
        player.achieved = eye.u32();
        for value in player.stats.iter_mut() {
            *value = eye.u64();
        }
        player.switches = eye.u32();

        let pick = &mut player.pick;
        pick.active = eye.bit();
        pick.unit = eye.u64();
        pick.revealed = eye.u16();
        pick.picks_left = eye.u8();
        pick.total = eye.u64();
        pick.done = eye.bit();
        for seat in 0..PICK_TILES {
            pick.board[seat] = eye.u64();
        }
        Some(player)
    }
}
