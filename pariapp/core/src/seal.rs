//! Encryption for the save file, the phrase book and the bridge traffic.

use super::shoe::{mix, stamp};

const STEP: u64 = 0xA076_1D64_78BD_642F;

fn pad_word(key: u64, block: u64) -> u64 {
    mix(key.rotate_left(21) ^ block.wrapping_mul(STEP) ^ 0x8BB8_4B93_962E_ACC9)
}

/// Layout: tag (8, big-endian) | length (4, big-endian) | body.
/// Bytes are added to the pad and chained through the previous ciphertext byte.
pub fn encase(plain: &[u8], key: u64) -> Vec<u8> {
    let mut out = Vec::with_capacity(plain.len() + 12);
    out.extend_from_slice(&[0u8; 8]);
    out.extend_from_slice(&(plain.len() as u32).to_be_bytes());
    let mut link: u8 = (key >> 52) as u8 ^ 0xA5;
    let mut word = 0u64;
    for (i, p) in plain.iter().enumerate() {
        if i % 8 == 0 {
            word = pad_word(key, (i / 8) as u64);
        }
        let k = (word >> (56 - (i % 8) * 8)) as u8;
        let c = p.wrapping_add(k) ^ link;
        link = c.rotate_right(2).wrapping_add(0x5B);
        out.push(c);
    }
    let tag = stamp(&out[8..], key ^ STEP);
    out[..8].copy_from_slice(&tag.to_be_bytes());
    out
}

pub fn uncase(sealed: &[u8], key: u64) -> Option<Vec<u8>> {
    if sealed.len() < 12 {
        return None;
    }
    let mut tag = [0u8; 8];
    tag.copy_from_slice(&sealed[..8]);
    if stamp(&sealed[8..], key ^ STEP) != u64::from_be_bytes(tag) {
        return None;
    }
    let span = u32::from_be_bytes([sealed[8], sealed[9], sealed[10], sealed[11]]) as usize;
    let body = &sealed[12..];
    if body.len() != span {
        return None;
    }
    let mut link: u8 = (key >> 52) as u8 ^ 0xA5;
    let mut word = 0u64;
    let mut plain = Vec::with_capacity(span);
    for (i, c) in body.iter().enumerate() {
        if i % 8 == 0 {
            word = pad_word(key, (i / 8) as u64);
        }
        let k = (word >> (56 - (i % 8) * 8)) as u8;
        plain.push((c ^ link).wrapping_sub(k));
        link = c.rotate_right(2).wrapping_add(0x5B);
    }
    Some(plain)
}

/// Bridge directions; each side keeps its own sequence number per direction.
pub const DIR_UP: u64 = 0x13C6_A5F0_2B9D_4E87;
pub const DIR_DOWN: u64 = 0x6E01_D97B_C482_3FA5;

/// XOR stream for one bridge message. The Dart side mirrors it exactly.
pub fn stir(bytes: &mut [u8], key: u64, seq: u64, dir: u64) {
    let base = key.rotate_left(13) ^ seq.wrapping_mul(STEP) ^ dir;
    let mut word = 0u64;
    for (i, b) in bytes.iter_mut().enumerate() {
        if i % 8 == 0 {
            word = mix(base.wrapping_add((i as u64 / 8 + 1).wrapping_mul(0xD1B5_4A32_D192_ED03)));
        }
        *b ^= (word >> ((i % 8) * 8)) as u8;
    }
}

fn fold(shards: &[u32], spice: u64) -> u64 {
    shards.iter().enumerate().fold(spice, |acc, (i, s)| {
        mix(acc ^ ((*s as u64) << ((i % 2) * 32)) ^ (i as u64).wrapping_mul(STEP))
    })
}

/// Save-file key, rebuilt from scattered shards at run time.
pub fn k_store() -> u64 {
    fold(&[0x4D91_C04B, 0x17AD_52F6, 0xA83C_1D29, 0x74F0_8EA3, 0x2C57_B9D0], 0x8F4A_2C19_E0B3_5D86)
}

/// Phrase-book key.
pub fn k_text() -> u64 {
    fold(&[0xD2E7_6A01, 0x6B19_F3D4, 0xA02D_478E, 0x3AF6_0C5B], 0x2D8C_F57A_43E2_96B0)
}

/// Per-session bridge key, derived from the seed the app passes in.
pub fn k_link(seed: u64) -> u64 {
    mix(seed ^ 0x58E1_3F9A_C627_D04B).rotate_left(23) ^ stamp(&seed.to_be_bytes(), 0x0B7E_51D3_A8C4_692F)
}
