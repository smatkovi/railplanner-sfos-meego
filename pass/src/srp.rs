//! AWS Cognito USER_SRP_AUTH (SRP-6a with Cognito's quirks), a port of
//! pycognito's aws_srp.py / amazon-cognito-identity-js AuthenticationHelper.

use base64::Engine;
use hmac::{Hmac, Mac};
use num_bigint::BigUint;
use sha2::{Digest, Sha256};

const N_HEX: &str = concat!(
    "FFFFFFFFFFFFFFFFC90FDAA22168C234C4C6628B80DC1CD1",
    "29024E088A67CC74020BBEA63B139B22514A08798E3404DD",
    "EF9519B3CD3A431B302B0A6DF25F14374FE1356D6D51C245",
    "E485B576625E7EC6F44C42E9A637ED6B0BFF5CB6F406B7ED",
    "EE386BFB5A899FA5AE9F24117C4B1FE649286651ECE45B3D",
    "C2007CB8A163BF0598DA48361C55D39A69163FA8FD24CF5F",
    "83655D23DCA3AD961C62F356208552BB9ED529077096966D",
    "670C354E4ABC9804F1746C08CA18217C32905E462E36CE3B",
    "E39E772C180E86039B2783A2EC07A28FB5C55DF06F4C52C9",
    "DE2BCBF6955817183995497CEA956AE515D2261898FA0510",
    "15728E5A8AAAC42DAD33170D04507A33A85521ABDF1CBA64",
    "ECFB850458DBEF0A8AEA71575D060C7DB3970F85A6E1E4C7",
    "ABF5AE8CDB0933D71E8C94E04A25619DCEE3D2261AD2EE6B",
    "F12FFA06D98A0864D87602733EC86A64521F2B18177B200C",
    "BBE117577A615D6C770988C0BAD946E208E24FA074E5AB31",
    "43DB5BFCE0FD108E4B82D120A93AD2CAFFFFFFFFFFFFFFFF"
);

fn n() -> BigUint { BigUint::parse_bytes(N_HEX.as_bytes(), 16).unwrap() }
fn g() -> BigUint { BigUint::from(2u32) }

fn hex_of(x: &BigUint) -> String { x.to_str_radix(16) }
fn from_hex(s: &str) -> BigUint { BigUint::parse_bytes(s.as_bytes(), 16).unwrap_or_default() }

/// pycognito pad_hex: even length, and a leading 00 if the top bit is set.
fn pad_hex(s: &str) -> String {
    if s.len() % 2 == 1 {
        format!("0{}", s)
    } else if s.starts_with(|c: char| "89ABCDEFabcdef".contains(c)) {
        format!("00{}", s)
    } else {
        s.to_string()
    }
}
fn hex_bytes(s: &str) -> Vec<u8> {
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap_or(0)).collect()
}
fn sha_hex(b: &[u8]) -> String {
    Sha256::digest(b).iter().map(|x| format!("{:02x}", x)).collect()
}
fn hex_hash(hex: &str) -> String { sha_hex(&hex_bytes(hex)) }
fn hmac256(key: &[u8], msg: &[u8]) -> Vec<u8> {
    let mut m = Hmac::<Sha256>::new_from_slice(key).unwrap();
    m.update(msg);
    m.finalize().into_bytes().to_vec()
}

pub struct Srp {
    a: BigUint,
    pub big_a: BigUint,
}

impl Srp {
    pub fn new() -> Srp {
        let mut r = [0u8; 128];
        getrandom::getrandom(&mut r).expect("no randomness");
        Srp::with_a(BigUint::from_bytes_be(&r) % n())
    }
    pub fn with_a(a: BigUint) -> Srp {
        let big_a = g().modpow(&a, &n());
        Srp { a, big_a }
    }
    pub fn a_hex(&self) -> String { hex_of(&self.big_a) }

    /// HKDF key from the server's B and salt (both hex) for user/password.
    pub fn auth_key(&self, pool_name: &str, user: &str, password: &str, b_hex: &str, salt_hex: &str) -> Result<Vec<u8>, String> {
        let nn = n();
        let b = from_hex(b_hex);
        if (&b % &nn) == BigUint::default() {
            return Err("SRP: B ist 0".into());
        }
        let k = from_hex(&hex_hash(&format!("00{}0{}", N_HEX, "2")));
        let u = from_hex(&hex_hash(&format!("{}{}", pad_hex(&hex_of(&self.big_a)), pad_hex(&hex_of(&b)))));
        if u == BigUint::default() {
            return Err("SRP: u ist 0".into());
        }
        let up_hash = sha_hex(format!("{}{}:{}", pool_name, user, password).as_bytes());
        let x = from_hex(&hex_hash(&format!("{}{}", pad_hex(salt_hex), up_hash)));
        let gx = g().modpow(&x, &nn);
        // (B - k*g^x) mod N, kept non-negative
        let kgx = (k * gx) % &nn;
        let base = ((&b % &nn) + &nn - kgx) % &nn;
        let s = base.modpow(&(&self.a + &u * &x), &nn);
        let ikm = hex_bytes(&pad_hex(&hex_of(&s)));
        let salt = hex_bytes(&pad_hex(&hex_of(&u)));
        let prk = hmac256(&salt, &ikm);
        let mut info = b"Caldera Derived Key".to_vec();
        info.push(1);
        Ok(hmac256(&prk, &info)[..16].to_vec())
    }
}

/// "Wed Dec 3 15:04:05 UTC 2026" -- day without leading zero.
pub fn timestamp(unix: u64) -> String {
    let days = (unix / 86400) as i64;
    let rem = unix % 86400;
    let wd = ["Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed"][(days % 7) as usize];
    let (y, m, d) = civil(days);
    let mon = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][(m - 1) as usize];
    format!("{} {} {} {:02}:{:02}:{:02} UTC {}", wd, mon, d, rem / 3600, rem / 60 % 60, rem % 60, y)
}
/// days since 1970-01-01 -> (year, month, day), Howard Hinnant's algorithm
pub fn civil(z: i64) -> (i64, i64, i64) {
    let z = z + 719468;
    let era = z.div_euclid(146097);
    let doe = z - era * 146097;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    (yoe + era * 400 + if m <= 2 { 1 } else { 0 }, m, d)
}

/// PASSWORD_CLAIM_SIGNATURE
pub fn signature(key: &[u8], pool_name: &str, user_id: &str, secret_block_b64: &str, ts: &str) -> Result<String, String> {
    let b64 = base64::engine::general_purpose::STANDARD;
    let block = b64.decode(secret_block_b64).map_err(|e| format!("SECRET_BLOCK: {}", e))?;
    let mut msg = pool_name.as_bytes().to_vec();
    msg.extend_from_slice(user_id.as_bytes());
    msg.extend_from_slice(&block);
    msg.extend_from_slice(ts.as_bytes());
    Ok(b64.encode(hmac256(key, &msg)))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn ts() {
        assert_eq!(timestamp(0), "Thu Jan 1 00:00:00 UTC 1970");
        assert_eq!(timestamp(1796310217), "Thu Dec 3 15:03:37 UTC 2026");
    }
    #[test]
    fn tage() {
        for t in [0i64, 20790, 20800, 21000, -1, 365 * 60] {
            let (y, m, d) = civil(t);
            assert_eq!(crate::api::tage_seit_1970_pub(y, m, d), t);
        }
    }
}
