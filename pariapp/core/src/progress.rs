//! Levels, bet ladder, daily missions and achievements for Plinko Drop.

use crate::shoe::{knot, Shoe};

pub const BETS: [u64; 10] = [100, 250, 500, 1_000, 2_500, 5_000, 10_000, 25_000, 50_000, 100_000];
pub const LEVEL_CAP: u32 = 100;
pub const START_COINS: u64 = 50_000;

pub fn xp_need(level: u32) -> u64 {
    let n = level.saturating_sub(1) as u64;
    100 + 75 * n + 15 * n * n
}

pub fn xp_for_drop(total_bet: u64, balls: u8) -> u64 {
    (total_bet / 15).max(10) + balls as u64 * 8
}

pub fn level_reward(level: u32) -> u64 {
    2_500 * level as u64
}

pub fn max_bet_seat(level: u32) -> usize {
    (4 + level as usize / 2).min(BETS.len() - 1)
}

// --- stats ------------------------------------------------------------------

pub mod stat {
    pub const DROPS: usize = 0;
    pub const BALLS_DROPPED: usize = 1;
    pub const BET_TOTAL: usize = 2;
    pub const WON_TOTAL: usize = 3;
    pub const BIGGEST: usize = 4;
    pub const BIG_WINS: usize = 5;
    pub const FEVER_TRIGGERS: usize = 6;
    pub const BUMPER_HITS: usize = 7;
    pub const PORTAL_HITS: usize = 8;
    pub const WHEEL: usize = 9;
    pub const PICKS: usize = 10;
    pub const GAMBLE_WINS: usize = 11;
    pub const DAILY: usize = 12;
    pub const HOURLY: usize = 13;
    pub const MISSIONS: usize = 14;
    pub const DROPS_A: usize = 15;
    pub const DROPS_B: usize = 16;
    pub const DROPS_C: usize = 17;
    pub const BEST_MULT: usize = 18;
    pub const UPGRADES_BOUGHT: usize = 19;
    pub const COUNT: usize = 20;
    pub const LEVEL: usize = 99;
}

// --- missions ---------------------------------------------------------------

pub mod quest {
    pub const DROP_BALLS: u8 = 0;
    pub const WIN_COINS: u8 = 1;
    pub const BIG_WIN: u8 = 2;
    pub const PLAY_ARENA_0: u8 = 3;
    pub const PLAY_ARENA_1: u8 = 4;
    pub const PLAY_ARENA_2: u8 = 5;
    pub const FEVER: u8 = 6;
    pub const WHEEL: u8 = 7;
    pub const BUMPERS: u8 = 8;
    pub const BET_COINS: u8 = 9;
    pub const MULTI_DROP: u8 = 10;
    pub const GAMBLE: u8 = 11;
    pub const KINDS: u8 = 12;
}

#[derive(Clone, Copy)]
pub struct Mission {
    pub kind: u8,
    pub target: u64,
    pub progress: u64,
    pub reward: u64,
    pub claimed: bool,
}

impl Mission {
    pub fn blank() -> Self {
        Mission {
            kind: 0,
            target: 1,
            progress: 0,
            reward: 0,
            claimed: false,
        }
    }

    pub fn ready(&self) -> bool {
        !self.claimed && self.progress >= self.target
    }
}

pub fn roll_missions(day: i64, seed: u64, level: u32) -> [Mission; 3] {
    let mut rng = Shoe::cut(knot(&[day as u64, seed, 0x51]));
    let mut kinds: Vec<u8> = (0..quest::KINDS).collect();
    rng.riffle(&mut kinds);
    let top_bet = BETS[max_bet_seat(level).min(4)];
    let scale = 10 + level as u64;
    core::array::from_fn(|seat| {
        let kind = kinds[seat % kinds.len()];
        let (target, reward) = match kind {
            quest::DROP_BALLS => (15 + 5 * rng.under(4) as u64, 350 * scale),
            quest::WIN_COINS => (top_bet * (15 + 5 * rng.under(4) as u64), 500 * scale),
            quest::BIG_WIN => (1 + rng.under(2) as u64, 650 * scale),
            quest::PLAY_ARENA_0 | quest::PLAY_ARENA_1 | quest::PLAY_ARENA_2 => (10 + 5 * rng.under(3) as u64, 420 * scale),
            quest::FEVER => (1, 750 * scale),
            quest::WHEEL => (1, 300 * scale),
            quest::BUMPERS => (10 + 5 * rng.under(3) as u64, 450 * scale),
            quest::BET_COINS => (top_bet * (25 + 10 * rng.under(3) as u64), 480 * scale),
            quest::MULTI_DROP => (5, 550 * scale),
            _ => (1 + rng.under(2) as u64, 450 * scale),
        };
        Mission {
            kind,
            target,
            progress: 0,
            reward,
            claimed: false,
        }
    })
}

// --- achievements -----------------------------------------------------------

pub const ACHIEVEMENTS: [(usize, u64, u64); 18] = [
    (stat::BALLS_DROPPED, 25, 5_000),
    (stat::BALLS_DROPPED, 250, 25_000),
    (stat::BALLS_DROPPED, 1_000, 100_000),
    (stat::WON_TOTAL, 50_000, 10_000),
    (stat::WON_TOTAL, 500_000, 50_000),
    (stat::WON_TOTAL, 5_000_000, 250_000),
    (stat::BIG_WINS, 1, 5_000),
    (stat::BIG_WINS, 10, 30_000),
    (stat::BIG_WINS, 50, 150_000),
    (stat::FEVER_TRIGGERS, 1, 10_000),
    (stat::FEVER_TRIGGERS, 10, 75_000),
    (stat::BUMPER_HITS, 25, 15_000),
    (stat::PORTAL_HITS, 10, 25_000),
    (stat::LEVEL, 5, 15_000),
    (stat::LEVEL, 10, 50_000),
    (stat::BEST_MULT, 100, 40_000),
    (stat::WHEEL, 5, 20_000),
    (stat::UPGRADES_BOUGHT, 3, 25_000),
];
