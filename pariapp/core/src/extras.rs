//! Side games and timed gifts: Lucky Wheel, Treasure Vault Pick, Daily Streak and Hourly Purse.

use crate::shoe::Shoe;

pub const HOUR: i64 = 3_600;
pub const DAY: i64 = 86_400;

pub const HOURLY_GAP: i64 = HOUR;
pub const WHEEL_GAP: i64 = 2 * HOUR;
pub const VAULT_GAP: i64 = 4 * HOUR;

pub fn hourly_prize(level: u32) -> u64 {
    1_500 + 350 * level as u64
}

// --- wheel ------------------------------------------------------------------

pub const WHEEL_SLICES: usize = 8;
pub const WHEEL_MULTS: [u64; WHEEL_SLICES] = [2, 5, 10, 15, 20, 25, 50, 100];
const WHEEL_WEIGHTS: [u32; WHEEL_SLICES] = [220, 180, 140, 110, 85, 60, 25, 8];

pub fn wheel_unit(level: u32) -> u64 {
    600 + 150 * level as u64
}

pub fn wheel_roll(rng: &mut Shoe) -> usize {
    rng.tilt(&WHEEL_WEIGHTS)
}

// --- treasure vault pick ----------------------------------------------------

pub const PICK_TILES: usize = 9;
const VAULT_PRIZES: [u64; 9] = [2, 5, 10, 15, 20, 25, 50, 100, 15];

pub fn vault_unit(level: u32) -> u64 {
    500 + 150 * level as u64
}

#[derive(Clone)]
pub struct Pick {
    pub active: bool,
    pub unit: u64,
    pub board: [u64; PICK_TILES],
    pub revealed: u16,
    pub picks_left: u8,
    pub total: u64,
    pub done: bool,
}

impl Pick {
    pub fn idle() -> Self {
        Pick {
            active: false,
            unit: 0,
            board: [0; PICK_TILES],
            revealed: 0,
            picks_left: 0,
            total: 0,
            done: false,
        }
    }

    pub fn open(unit: u64, rng: &mut Shoe) -> Self {
        let mut pick = Pick::idle();
        pick.active = true;
        pick.unit = unit;
        for (seat, mult) in VAULT_PRIZES.iter().enumerate() {
            pick.board[seat] = mult * unit;
        }
        pick.picks_left = 3;
        rng.riffle(&mut pick.board);
        pick
    }

    pub fn choose(&mut self, tile: usize) -> Option<u64> {
        if !self.active || self.done || tile >= PICK_TILES || self.revealed & (1 << tile) != 0 {
            return None;
        }
        self.revealed |= 1 << tile;
        let prize = self.board[tile];
        self.total += prize;
        self.picks_left = self.picks_left.saturating_sub(1);
        if self.picks_left == 0 || self.revealed.count_ones() as usize == PICK_TILES {
            self.done = true;
        }
        Some(prize)
    }
}

// --- daily streak -----------------------------------------------------------

pub const DAILY_BASE: [u64; 7] = [2_500, 4_000, 6_000, 9_000, 12_500, 18_000, 35_000];

pub fn daily_prize(seat: usize, level: u32) -> u64 {
    DAILY_BASE[seat % 7] * (10 + level as u64) / 10
}

// --- gamble -----------------------------------------------------------------

pub const GAMBLE_ROUNDS: u8 = 5;
pub const GAMBLE_CAP: u64 = 50_000_000;

// --- refill -----------------------------------------------------------------

pub const REFILL: u64 = 15_000;
