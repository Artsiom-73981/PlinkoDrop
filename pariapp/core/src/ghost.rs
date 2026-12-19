//! A number that is never stored as itself: it is split into an offset pair
//! that changes on every write, with a checksum that catches tampering.

use super::shoe::mix;

#[derive(Clone)]
pub struct Ghost {
    pad: u64,
    cell: u64,
    check: u32,
}

impl Ghost {
    pub fn new(value: u64, salt: u64) -> Self {
        let mut g = Ghost { pad: mix(salt | 0x10), cell: 0, check: 0 };
        g.put(value);
        g
    }

    fn checksum(pad: u64, value: u64) -> u32 {
        (mix(value ^ pad.rotate_left(31)) >> 17) as u32
    }

    pub fn peek(&self) -> Option<u64> {
        let value = self.cell.wrapping_sub(self.pad).rotate_right(19);
        (Self::checksum(self.pad, value) == self.check).then_some(value)
    }

    pub fn get(&self) -> u64 {
        self.peek().unwrap_or(0)
    }

    pub fn put(&mut self, value: u64) {
        self.pad = mix(self.pad.wrapping_add(0x9E6C_63D0_676A_9A99));
        self.cell = value.rotate_left(19).wrapping_add(self.pad);
        self.check = Self::checksum(self.pad, value);
    }

    pub fn add(&mut self, amount: u64) {
        let now = self.get();
        self.put(now.saturating_add(amount));
    }

    pub fn take(&mut self, amount: u64) -> bool {
        let now = self.get();
        if now < amount {
            return false;
        }
        self.put(now - amount);
        true
    }
}
