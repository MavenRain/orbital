use crate::error::Error;

/// TLE line number (1 or 2).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LineNumber(u8);

impl LineNumber {
    /// Create a line number.  Valid values are 1 and 2.
    #[must_use]
    pub fn new(n: u8) -> Result<Self, Error> {
        match n {
            1 | 2 => Ok(Self(n)),
            _ => Err(Error::InvalidLineFormat {
                line_number: Self(n),
                reason: "line number must be 1 or 2",
            }),
        }
    }

    #[must_use]
    pub fn value(self) -> u8 {
        self.0
    }
}
