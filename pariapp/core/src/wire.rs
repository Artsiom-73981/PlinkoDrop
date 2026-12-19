//! Big-endian packet writer and reader used on both sides of the bridge.

pub struct Slate {
    pub bytes: Vec<u8>,
}

impl Slate {
    pub fn new() -> Self {
        Slate { bytes: Vec::with_capacity(512) }
    }

    pub fn u8(&mut self, v: u8) -> &mut Self {
        self.bytes.push(v);
        self
    }

    pub fn i8(&mut self, v: i8) -> &mut Self {
        self.bytes.push(v as u8);
        self
    }

    pub fn bit(&mut self, v: bool) -> &mut Self {
        self.u8(if v { 0xB1 } else { 0x4E })
    }

    pub fn u16(&mut self, v: u16) -> &mut Self {
        self.bytes.extend_from_slice(&v.to_be_bytes());
        self
    }

    pub fn u32(&mut self, v: u32) -> &mut Self {
        self.bytes.extend_from_slice(&v.to_be_bytes());
        self
    }

    pub fn u64(&mut self, v: u64) -> &mut Self {
        self.bytes.extend_from_slice(&v.to_be_bytes());
        self
    }

    pub fn i64(&mut self, v: i64) -> &mut Self {
        self.bytes.extend_from_slice(&v.to_be_bytes());
        self
    }

    pub fn len16(&mut self, n: usize) -> &mut Self {
        self.u16(n.min(u16::MAX as usize) as u16)
    }

    pub fn blob(&mut self, v: &[u8]) -> &mut Self {
        let n = v.len().min(u16::MAX as usize);
        self.len16(n);
        self.bytes.extend_from_slice(&v[..n]);
        self
    }

    pub fn into_bytes(self) -> Vec<u8> {
        self.bytes
    }
}

pub struct Spool<'a> {
    src: &'a [u8],
    at: usize,
}

impl<'a> Spool<'a> {
    pub fn on(src: &'a [u8]) -> Self {
        Spool { src, at: 0 }
    }

    fn grab<const N: usize>(&mut self) -> [u8; N] {
        let mut out = [0u8; N];
        if self.at + N <= self.src.len() {
            out.copy_from_slice(&self.src[self.at..self.at + N]);
        }
        self.at = (self.at + N).min(self.src.len());
        out
    }

    pub fn u8(&mut self) -> u8 {
        self.grab::<1>()[0]
    }

    pub fn bit(&mut self) -> bool {
        self.u8() & 0x80 != 0
    }

    pub fn u16(&mut self) -> u16 {
        u16::from_be_bytes(self.grab())
    }

    pub fn u32(&mut self) -> u32 {
        u32::from_be_bytes(self.grab())
    }

    pub fn i32(&mut self) -> i32 {
        i32::from_be_bytes(self.grab())
    }

    pub fn i64(&mut self) -> i64 {
        i64::from_be_bytes(self.grab())
    }

    pub fn u64(&mut self) -> u64 {
        u64::from_be_bytes(self.grab())
    }

    pub fn blob(&mut self) -> &'a [u8] {
        let n = self.u16() as usize;
        let start = self.at.min(self.src.len());
        let stop = (start + n).min(self.src.len());
        self.at = stop;
        &self.src[start..stop]
    }
}
