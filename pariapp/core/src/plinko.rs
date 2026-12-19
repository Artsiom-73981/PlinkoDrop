//! Plinko+ physics paths, arenas, risk ladders, ball skins, lab upgrades and fever overdrive.

use crate::shoe::Shoe;

pub const ARENA_COUNT: usize = 3;
pub const RISK_COUNT: usize = 3;
pub const BUCKET_COUNT: usize = 9;
pub const BALL_KINDS: usize = 5;
pub const UPGRADE_KINDS: usize = 4;
pub const MAX_UPGRADE_LEVEL: u8 = 5;

/// The 8 multiplier tile sprites in `plinko_x_buttons.webp`:
/// 0 -> 2x, 1 -> 5x, 2 -> 10x, 3 -> 15x, 4 -> 20x, 5 -> 25x, 6 -> 50x, 7 -> 100x
pub const TILE_MULTS: [u64; 8] = [2, 5, 10, 15, 20, 25, 50, 100];

pub struct ArenaSpec {
    pub id: u8,
    pub rows: u8,
    pub unlock_level: u32,
    pub bonus_pct: u32,
    pub bumpers: u8,
    pub portals: u8,
    /// Tile indices (0..8) for [risk][bucket]
    pub tiles: [[u8; BUCKET_COUNT]; RISK_COUNT],
}

pub const ARENAS: [ArenaSpec; ARENA_COUNT] = [
    ArenaSpec {
        id: 0,
        rows: 8,
        unlock_level: 1,
        bonus_pct: 0,
        bumpers: 2,
        portals: 1,
        tiles: [
            [4, 2, 1, 0, 1, 0, 1, 2, 4],
            [6, 4, 2, 1, 0, 1, 2, 4, 6],
            [7, 5, 3, 1, 0, 1, 3, 5, 7],
        ],
    },
    ArenaSpec {
        id: 1,
        rows: 9,
        unlock_level: 1,
        bonus_pct: 25,
        bumpers: 3,
        portals: 2,
        tiles: [
            [5, 3, 2, 1, 0, 1, 2, 3, 5],
            [7, 5, 3, 1, 0, 1, 3, 5, 7],
            [7, 6, 4, 1, 0, 1, 4, 6, 7],
        ],
    },
    ArenaSpec {
        id: 2,
        rows: 10,
        unlock_level: 1,
        bonus_pct: 50,
        bumpers: 4,
        portals: 3,
        tiles: [
            [6, 4, 3, 1, 2, 1, 3, 4, 6],
            [7, 6, 4, 2, 0, 2, 4, 6, 7],
            [7, 7, 5, 2, 0, 2, 5, 7, 7],
        ],
    },
];

pub struct BallSpec {
    pub id: u8,
    pub cost: u64,
    pub bonus_pct: u32,
    pub edge_bias: u32,
    pub fever_charge: u8,
}

pub const BALLS: [BallSpec; BALL_KINDS] = [
    BallSpec { id: 0, cost: 0, bonus_pct: 0, edge_bias: 0, fever_charge: 18 },
    BallSpec { id: 1, cost: 8_000, bonus_pct: 12, edge_bias: 15, fever_charge: 22 },
    BallSpec { id: 2, cost: 20_000, bonus_pct: 25, edge_bias: 30, fever_charge: 28 },
    BallSpec { id: 3, cost: 50_000, bonus_pct: 40, edge_bias: 45, fever_charge: 32 },
    BallSpec { id: 4, cost: 120_000, bonus_pct: 60, edge_bias: 65, fever_charge: 40 },
];

pub fn upgrade_cost(kind: usize, current_level: u8) -> u64 {
    let base: u64 = match kind {
        0 => 3_000, // Bumper Value Boost
        1 => 4_500, // Fever Overdrive Power
        2 => 5_000, // Edge Magnet
        _ => 4_000, // Multi-Ball Combo Boost
    };
    base * (current_level as u64 + 1) * (current_level as u64 + 1)
}

pub fn upgrade_effect_pct(kind: usize, level: u8) -> u32 {
    let step: u32 = match kind {
        0 => 20, // +20% bumper coin reward per level
        1 => 15, // +15% fever payout boost per level
        2 => 12, // +12 permille edge bias per level
        _ => 10, // +10% multi-ball combo bonus per level
    };
    step * level as u32
}

pub struct BallFlight {
    /// Steps for each row: -1 = left, +1 = right
    pub turns: Vec<i8>,
    pub bucket: u8,
    pub tile: u8,
    pub base_mult: u64,
    pub portal_mult: u8,
    pub bumper_hits: u8,
    pub bumper_coins: u64,
    pub payout: u64,
}

pub struct DropOutcome {
    pub arena: u8,
    pub risk: u8,
    pub ball_kind: u8,
    pub bet_per_ball: u64,
    pub ball_count: u8,
    pub fever_active: bool,
    pub fever_mult: u8,
    pub flights: Vec<BallFlight>,
    pub combo_bonus: u64,
    pub total_win: u64,
    pub best_mult: u64,
    pub vault_triggered: bool,
}

pub fn simulate_drop(
    arena_idx: usize,
    risk_idx: usize,
    ball_idx: usize,
    ball_count: u8,
    bet_per_ball: u64,
    fever_active: bool,
    upgrades: &[u8; UPGRADE_KINDS],
    rng: &mut Shoe,
) -> DropOutcome {
    let arena = &ARENAS[arena_idx.min(ARENA_COUNT - 1)];
    let risk = risk_idx.min(RISK_COUNT - 1);
    let ball = &BALLS[ball_idx.min(BALL_KINDS - 1)];
    let rows = arena.rows as usize;
    let fever_mult: u8 = if fever_active {
        if upgrades[1] >= 4 { 3 } else { 2 }
    } else {
        1
    };

    let edge_bonus = ball.edge_bias + upgrade_effect_pct(2, upgrades[2]);
    let bumper_pct = 100 + upgrade_effect_pct(0, upgrades[0]);
    let fever_pct = if fever_active { 100 + upgrade_effect_pct(1, upgrades[1]) } else { 100 };
    let total_pct = 100 + arena.bonus_pct + ball.bonus_pct;

    let mut flights = Vec::with_capacity(ball_count as usize);
    let mut total_win = 0u64;
    let mut best_mult = 0u64;
    let mut vault_triggered = false;

    for _ in 0..ball_count {
        let mut turns = Vec::with_capacity(rows);
        let mut pos: i32 = 0; // relative offset from center in half-steps
        for r in 0..rows {
            // Slight outward magnet when edge_bonus > 0 and away from center
            let go_right = if pos > 0 && rng.odds(500 + edge_bonus.min(180)) {
                true
            } else if pos < 0 && rng.odds(500 + edge_bonus.min(180)) {
                false
            } else {
                rng.odds(500)
            };
            let dir = if go_right { 1i8 } else { -1i8 };
            turns.push(dir);
            pos += dir as i32;
            // Keep within 9 buckets (max abs offset = 8 in half-steps)
            if r >= 7 && pos.abs() > 7 {
                pos = pos.clamp(-7, 7);
            }
        }

        // Map final pos to bucket 0..BUCKET_COUNT-1
        // For 8 rows, (pos + 8) / 2 is in 0..=8.
        let raw_bucket = ((pos + rows as i32) / 2).clamp(0, (BUCKET_COUNT - 1) as i32) as usize;
        let tile = arena.tiles[risk][raw_bucket];
        let base_mult = TILE_MULTS[tile as usize];

        let mut bumper_hits = 0u8;
        for _ in 0..arena.bumpers {
            if rng.odds(380) {
                bumper_hits += 1;
            }
        }
        let bumper_unit = (bet_per_ball / 2).max(25) * bumper_pct as u64 / 100;
        let bumper_coins = bumper_hits as u64 * bumper_unit;

        let portal_mult: u8 = if rng.odds(160 + arena.portals as u32 * 70) {
            if arena.portals >= 3 && rng.odds(300) { 3 } else { 2 }
        } else {
            1
        };

        let eff_mult = base_mult * portal_mult as u64 * fever_mult as u64;
        if eff_mult > best_mult {
            best_mult = eff_mult;
        }

        // Base bet is divided by 10 so 2x = 0.2x..2x or scaled generously for exciting wins:
        // Wait: in social Plinko, let's make 2x pay 2 * (bet / 5) or full multiplier / 4 so players get frequent Big Wins and Epic Wins!
        // Even better: let's have payout = bet_per_ball * eff_mult / 5 + bumper_coins, and when tile >= 3 (15x, 20x, 25x, 50x, 100x) it's a huge win!
        let core_pay = (bet_per_ball * eff_mult / 4)
            .saturating_mul(total_pct as u64)
            / 100
            * fever_pct as u64
            / 100;
        let payout = core_pay.saturating_add(bumper_coins).max(bet_per_ball / 2);

        if tile >= 6 && rng.odds(250) {
            vault_triggered = true;
        }

        total_win = total_win.saturating_add(payout);
        flights.push(BallFlight {
            turns,
            bucket: raw_bucket as u8,
            tile,
            base_mult,
            portal_mult,
            bumper_hits,
            bumper_coins,
            payout,
        });
    }

    let combo_bonus = if ball_count > 1 {
        let combo_pct = 8 * (ball_count as u32 - 1) + upgrade_effect_pct(3, upgrades[3]);
        total_win * combo_pct as u64 / 100
    } else {
        0
    };
    total_win = total_win.saturating_add(combo_bonus);

    DropOutcome {
        arena: arena.id,
        risk: risk as u8,
        ball_kind: ball.id,
        bet_per_ball,
        ball_count,
        fever_active,
        fever_mult,
        flights,
        combo_bonus,
        total_win,
        best_mult,
        vault_triggered,
    }
}
