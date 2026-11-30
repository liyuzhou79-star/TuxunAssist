//! TuxunAssist security core.
//!
//! Responsibilities:
//! - 6-digit pairing codes with 5-minute expiry and single-use semantics
//! - attempt limiting: lock after 5 wrong tries
//! - X25519 key agreement, hashed to a 32-byte session key
//! - ChaCha20-Poly1305 authenticated encryption for control messages
//! - HMAC-SHA256 message tags (signing) for control messages
//!
//! Binding choice (documented in docs/DEV_NOTES.md): plain C ABI exported
//! functions loaded from Dart via dart:ffi. No code generation step, which
//! keeps CI simple and reliable.

use chacha20poly1305::aead::{Aead, KeyInit};
use chacha20poly1305::{ChaCha20Poly1305, Key, Nonce};
use rand_core::{OsRng, RngCore};
use sha2::{Digest, Sha256};
use x25519_dalek::{PublicKey, StaticSecret};

pub const CODE_TTL_SECONDS: i64 = 300;
pub const MAX_ATTEMPTS: u32 = 5;

fn random_code() -> String {
    let mut buf = [0u8; 4];
    OsRng.fill_bytes(&mut buf);
    let n = u32::from_le_bytes(buf) % 900_000 + 100_000;
    format!("{n:06}")
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum VerifyResult {
    Ok,
    WrongCode,
    Expired,
    Locked,
    AlreadyUsed,
}

/// A pairing session held by the assisted side. The code can be verified
/// exactly once; after that, or after expiry/lockout, it is dead.
#[derive(Debug, Clone)]
pub struct PairingSession {
    code: String,
    expires_at_unix: i64,
    used: bool,
    attempts: u32,
    locked: bool,
}

impl PairingSession {
    pub fn new(now_unix: i64) -> Self {
        Self::with_code(&random_code(), now_unix)
    }

    pub fn with_code(code: &str, now_unix: i64) -> Self {
        PairingSession {
            code: code.to_string(),
            expires_at_unix: now_unix + CODE_TTL_SECONDS,
            used: false,
            attempts: 0,
            locked: false,
        }
    }

    pub fn code(&self) -> &str {
        &self.code
    }

    pub fn expires_at_unix(&self) -> i64 {
        self.expires_at_unix
    }

    pub fn attempts(&self) -> u32 {
        self.attempts
    }

    pub fn verify(&mut self, input: &str, now_unix: i64) -> VerifyResult {
        if self.locked {
            return VerifyResult::Locked;
        }
        if now_unix > self.expires_at_unix {
            return VerifyResult::Expired;
        }
        if self.used {
            return VerifyResult::AlreadyUsed;
        }
        if input == self.code {
            self.used = true;
            VerifyResult::Ok
        } else {
            self.attempts += 1;
            if self.attempts >= MAX_ATTEMPTS {
                self.locked = true;
                VerifyResult::Locked
            } else {
                VerifyResult::WrongCode
            }
        }
    }
}

/// Generate a fresh random 32-byte secret key (raw bytes for X25519).
pub fn generate_secret() -> [u8; 32] {
    StaticSecret::random_from_rng(OsRng).to_bytes()
}

pub fn public_from_secret(secret_bytes: &[u8; 32]) -> [u8; 32] {
    PublicKey::from(&StaticSecret::from(*secret_bytes)).to_bytes()
}

/// X25519 agreement, hashed with SHA-256 so the result is a uniform
/// 32-byte symmetric session key.
pub fn derive_session_key(my_secret: &[u8; 32], peer_public: &[u8; 32]) -> [u8; 32] {
    let secret = StaticSecret::from(*my_secret);
    let peer = PublicKey::from(*peer_public);
    let shared = secret.diffie_hellman(&peer);
    let digest = Sha256::digest(shared.as_bytes());
    let mut out = [0u8; 32];
    out.copy_from_slice(&digest);
    out
}

pub fn encrypt_message(key: &[u8; 32], nonce: &[u8; 12], plaintext: &[u8]) -> Option<Vec<u8>> {
    let cipher = ChaCha20Poly1305::new(Key::from_slice(key));
    cipher.encrypt(Nonce::from_slice(nonce), plaintext).ok()
}

pub fn decrypt_message(key: &[u8; 32], nonce: &[u8; 12], ciphertext: &[u8]) -> Option<Vec<u8>> {
    let cipher = ChaCha20Poly1305::new(Key::from_slice(key));
    cipher.decrypt(Nonce::from_slice(nonce), ciphertext).ok()
}

fn hmac_sha256(key: &[u8], msg: &[u8]) -> [u8; 32] {
    let mut key_block = [0u8; 64];
    if key.len() > 64 {
        let hashed = Sha256::digest(key);
        key_block[..32].copy_from_slice(&hashed);
    } else {
        key_block[..key.len()].copy_from_slice(key);
    }
    let mut ipad = [0x36u8; 64];
    let mut opad = [0x5cu8; 64];
    for i in 0..64 {
        ipad[i] ^= key_block[i];
        opad[i] ^= key_block[i];
    }
    let mut inner = Sha256::new();
    inner.update(ipad);
    inner.update(msg);
    let inner_hash = inner.finalize();
    let mut outer = Sha256::new();
    outer.update(opad);
    outer.update(inner_hash);
    let mut out = [0u8; 32];
    out.copy_from_slice(&outer.finalize());
    out
}

/// Sign a control message (HMAC-SHA256 tag under the session key).
pub fn sign_message(key: &[u8; 32], msg: &[u8]) -> [u8; 32] {
    hmac_sha256(key, msg)
}

pub fn verify_message_tag(key: &[u8; 32], msg: &[u8], tag: &[u8; 32]) -> bool {
    let expected = sign_message(key, msg);
    let mut diff = 0u8;
    for i in 0..32 {
        diff |= expected[i] ^ tag[i];
    }
    diff == 0
}

// ---------- C ABI for dart:ffi ----------

fn write_bytes(out: *mut u8, out_cap: usize, data: &[u8]) -> i32 {
    if out.is_null() || out_cap < data.len() {
        return -1;
    }
    unsafe {
        std::ptr::copy_nonoverlapping(data.as_ptr(), out, data.len());
    }
    data.len() as i32
}

/// Generate a pairing code. Writes 6 ASCII digits to `out` and returns the
/// expiry unix timestamp (now + 300), or -1 on failure.
#[no_mangle]
pub extern "C" fn tux_generate_code(now_unix: i64, out: *mut u8, out_cap: usize) -> i64 {
    let session = PairingSession::new(now_unix);
    if write_bytes(out, out_cap, session.code().as_bytes()) < 0 {
        return -1;
    }
    session.expires_at_unix()
}

/// Test key agreement: creates two fresh keypairs, derives the session key
/// both ways and writes the first 16 bytes as lowercase hex (32 chars) to
/// `out`. Returns chars written, or -1 on failure. Used by the spike UI to
/// prove the Flutter -> Rust path end to end.
#[no_mangle]
pub extern "C" fn tux_test_fingerprint(out: *mut u8, out_cap: usize) -> i32 {
    let a_secret = generate_secret();
    let b_secret = generate_secret();
    let a_public = public_from_secret(&a_secret);
    let b_public = public_from_secret(&b_secret);
    let k1 = derive_session_key(&a_secret, &b_public);
    let k2 = derive_session_key(&b_secret, &a_public);
    if k1 != k2 {
        return -1;
    }
    let hex: String = k1[..16].iter().map(|b| format!("{b:02x}")).collect();
    write_bytes(out, out_cap, hex.as_bytes())
}

/// Generate an X25519 keypair. Writes the 32-byte secret to `out_secret`
/// and the 32-byte public key to `out_public`. Returns 0 on success.
#[no_mangle]
pub extern "C" fn tux_generate_keypair(out_secret: *mut u8, out_public: *mut u8) -> i32 {
    if out_secret.is_null() || out_public.is_null() {
        return -1;
    }
    let secret = generate_secret();
    let public = public_from_secret(&secret);
    unsafe {
        std::ptr::copy_nonoverlapping(secret.as_ptr(), out_secret, 32);
        std::ptr::copy_nonoverlapping(public.as_ptr(), out_public, 32);
    }
    0
}

/// Derive the 32-byte session key from my secret and the peer public key.
/// Returns 0 on success.
#[no_mangle]
pub extern "C" fn tux_derive_key(
    secret: *const u8,
    peer_public: *const u8,
    out_key: *mut u8,
) -> i32 {
    if secret.is_null() || peer_public.is_null() || out_key.is_null() {
        return -1;
    }
    let mut s = [0u8; 32];
    let mut p = [0u8; 32];
    unsafe {
        std::ptr::copy_nonoverlapping(secret, s.as_mut_ptr(), 32);
        std::ptr::copy_nonoverlapping(peer_public, p.as_mut_ptr(), 32);
    }
    let key = derive_session_key(&s, &p);
    unsafe {
        std::ptr::copy_nonoverlapping(key.as_ptr(), out_key, 32);
    }
    0
}

/// Encrypt with the session key (ChaCha20-Poly1305). Writes ciphertext
/// (plaintext length + 16-byte tag) to `out`; returns bytes written or -1.
#[no_mangle]
pub extern "C" fn tux_encrypt(
    key: *const u8,
    nonce: *const u8,
    plaintext: *const u8,
    plaintext_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    if key.is_null() || nonce.is_null() || out.is_null() || (plaintext_len > 0 && plaintext.is_null())
    {
        return -1;
    }
    let mut k = [0u8; 32];
    let mut n = [0u8; 12];
    let pt = if plaintext_len == 0 {
        Vec::new()
    } else {
        unsafe { std::slice::from_raw_parts(plaintext, plaintext_len).to_vec() }
    };
    unsafe {
        std::ptr::copy_nonoverlapping(key, k.as_mut_ptr(), 32);
        std::ptr::copy_nonoverlapping(nonce, n.as_mut_ptr(), 12);
    }
    match encrypt_message(&k, &n, &pt) {
        Some(ct) => write_bytes(out, out_cap, &ct),
        None => -1,
    }
}

/// Decrypt with the session key. Returns plaintext bytes written or -1
/// (including on authentication failure).
#[no_mangle]
pub extern "C" fn tux_decrypt(
    key: *const u8,
    nonce: *const u8,
    ciphertext: *const u8,
    ciphertext_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> i32 {
    if key.is_null() || nonce.is_null() || out.is_null() || (ciphertext_len > 0 && ciphertext.is_null())
    {
        return -1;
    }
    let mut k = [0u8; 32];
    let mut n = [0u8; 12];
    let ct = if ciphertext_len == 0 {
        Vec::new()
    } else {
        unsafe { std::slice::from_raw_parts(ciphertext, ciphertext_len).to_vec() }
    };
    unsafe {
        std::ptr::copy_nonoverlapping(key, k.as_mut_ptr(), 32);
        std::ptr::copy_nonoverlapping(nonce, n.as_mut_ptr(), 12);
    }
    match decrypt_message(&k, &n, &ct) {
        Some(pt) => write_bytes(out, out_cap, &pt),
        None => -1,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hex(bytes: &[u8]) -> String {
        bytes.iter().map(|b| format!("{b:02x}")).collect()
    }

    fn unhex(s: &str) -> Vec<u8> {
        (0..s.len())
            .step_by(2)
            .map(|i| u8::from_str_radix(&s[i..i + 2], 16).unwrap())
            .collect()
    }

    #[test]
    fn cross_impl_kdf_vector() {
        // Shared with the Dart fallback test (test/ffi_vector_test.dart):
        // the same fixed seeds must yield the same public keys and the
        // same SHA-256 session key on both implementations, or a Rust
        // host and a fallback controller could not talk (v0.6.117).
        let mut a = [0u8; 32];
        let mut b = [0u8; 32];
        for i in 0..32 {
            a[i] = i as u8;
            b[i] = 32 + i as u8;
        }
        assert_eq!(
            hex(&public_from_secret(&a)),
            "8f40c5adb68f25624ae5b214ea767a6ec94d829d3d7b5e1ad1ba6f3e2138285f"
        );
        assert_eq!(
            hex(&public_from_secret(&b)),
            "358072d6365880d1aeea329adf9121383851ed21a28e3b75e965d0d2cd166254"
        );
        let expected = "07bbf3ff34d8faadd6d84c29f28056d14183996e90fdacf92e4a901ea6404aa6";
        assert_eq!(
            hex(&derive_session_key(&a, &public_from_secret(&b))),
            expected
        );
        assert_eq!(
            hex(&derive_session_key(&b, &public_from_secret(&a))),
            expected
        );
    }

    #[test]
    fn cross_impl_aead_vector() {
        // Same vector as the Dart fallback test: ChaCha20-Poly1305
        // output is ciphertext || 16-byte tag on both sides (v0.6.117).
        let mut key = [0u8; 32];
        key.copy_from_slice(&unhex(
            "07bbf3ff34d8faadd6d84c29f28056d14183996e90fdacf92e4a901ea6404aa6",
        ));
        let mut nonce = [0u8; 12];
        nonce.copy_from_slice(&unhex("a0a1a2a3a4a5a6a7a8a9aaab"));
        let ct = encrypt_message(&key, &nonce, b"tap:100,200").unwrap();
        assert_eq!(
            hex(&ct),
            "03f3dba8eb6347bc082e4e1cfe2cf5ece5d48b38a7966b9cd4307f"
        );
        assert_eq!(
            decrypt_message(&key, &nonce, &ct).unwrap(),
            b"tap:100,200".to_vec()
        );
    }

    #[test]
    fn code_is_six_digits() {
        let s = PairingSession::new(1_000);
        assert_eq!(s.code().len(), 6);
        assert!(s.code().chars().all(|c| c.is_ascii_digit()));
        assert_eq!(s.expires_at_unix(), 1_000 + CODE_TTL_SECONDS);
    }

    #[test]
    fn correct_code_works_once() {
        let mut s = PairingSession::with_code("123456", 0);
        assert_eq!(s.verify("123456", 10), VerifyResult::Ok);
        assert_eq!(s.verify("123456", 11), VerifyResult::AlreadyUsed);
    }

    #[test]
    fn expired_code_rejected() {
        let mut s = PairingSession::with_code("123456", 0);
        assert_eq!(
            s.verify("123456", CODE_TTL_SECONDS + 1),
            VerifyResult::Expired
        );
    }

    #[test]
    fn locks_after_five_wrong_tries() {
        let mut s = PairingSession::with_code("123456", 0);
        for _ in 0..4 {
            assert_eq!(s.verify("000000", 1), VerifyResult::WrongCode);
        }
        assert_eq!(s.verify("000000", 1), VerifyResult::Locked);
        // Even the right code is refused once locked.
        assert_eq!(s.verify("123456", 1), VerifyResult::Locked);
    }

    #[test]
    fn key_agreement_matches_both_sides() {
        let a = generate_secret();
        let b = generate_secret();
        let k1 = derive_session_key(&a, &public_from_secret(&b));
        let k2 = derive_session_key(&b, &public_from_secret(&a));
        assert_eq!(k1, k2);
    }

    #[test]
    fn encrypt_roundtrip_and_tamper_fails() {
        let key = [7u8; 32];
        let nonce = [3u8; 12];
        let ct = encrypt_message(&key, &nonce, b"tap:100,200").unwrap();
        assert_eq!(
            decrypt_message(&key, &nonce, &ct).unwrap(),
            b"tap:100,200".to_vec()
        );
        let mut bad = ct.clone();
        bad[0] ^= 1;
        assert!(decrypt_message(&key, &nonce, &bad).is_none());
    }

    #[test]
    fn message_tag_verifies() {
        let key = [9u8; 32];
        let tag = sign_message(&key, b"swipe");
        assert!(verify_message_tag(&key, b"swipe", &tag));
        assert!(!verify_message_tag(&key, b"tap", &tag));
    }

    // ---- Shared pairing transition cases (v0.6.140) ----
    // The SAME case set as test/pairing_transitions_test.dart on
    // the Dart side (HostPairing), case IDs identical: the pairing
    // state machine exists twice (this crate is authoritative,
    // HostPairing enforces the same rules live because the FFI
    // surface exposes no verify state) and the two must transition
    // identically — the state-machine twin of the v0.6.117 byte
    // vectors. Canonical setup: code "123456" created at t=1000,
    // expires at 1300; wrong input "000000". Result mapping:
    // Ok<->ok, WrongCode<->wrong, Expired<->expired,
    // Locked<->locked, AlreadyUsed<->used. Every case also pins
    // the end state (attempts / locked / used).

    fn shared_session() -> PairingSession {
        PairingSession::with_code("123456", 1000)
    }

    #[test]
    fn shared_t01_correct_code_consumed_exactly_once() {
        let mut s = shared_session();
        assert_eq!(s.verify("123456", 1010), VerifyResult::Ok);
        assert_eq!(s.verify("123456", 1011), VerifyResult::AlreadyUsed);
        assert_eq!(s.attempts(), 0);
        assert!(!s.locked);
        assert!(s.used);
    }

    #[test]
    fn shared_t02_wrong_tries_do_not_block_a_later_correct() {
        let mut s = shared_session();
        assert_eq!(s.verify("000000", 1010), VerifyResult::WrongCode);
        assert_eq!(s.verify("000000", 1011), VerifyResult::WrongCode);
        assert_eq!(s.verify("123456", 1012), VerifyResult::Ok);
        assert_eq!(s.attempts(), 2);
        assert!(!s.locked);
        assert!(s.used);
    }

    #[test]
    fn shared_t03_four_wrong_then_correct_still_opens() {
        let mut s = shared_session();
        for _ in 0..4 {
            assert_eq!(s.verify("000000", 1010), VerifyResult::WrongCode);
        }
        assert_eq!(s.verify("123456", 1011), VerifyResult::Ok);
        assert_eq!(s.attempts(), 4);
        assert!(!s.locked);
        assert!(s.used);
    }

    #[test]
    fn shared_t04_fifth_wrong_locks_and_reports_locked() {
        let mut s = shared_session();
        for _ in 0..4 {
            assert_eq!(s.verify("000000", 1010), VerifyResult::WrongCode);
        }
        assert_eq!(s.verify("000000", 1014), VerifyResult::Locked);
        assert_eq!(s.attempts(), 5);
        assert!(s.locked);
        assert!(!s.used);
    }

    #[test]
    fn shared_t05_after_lock_everything_is_locked() {
        let mut s = shared_session();
        for _ in 0..5 {
            s.verify("000000", 1010);
        }
        assert_eq!(s.verify("123456", 1015), VerifyResult::Locked);
        assert_eq!(s.verify("000000", 1016), VerifyResult::Locked);
        // The lock check precedes expiry: still Locked past it.
        assert_eq!(s.verify("123456", 1301), VerifyResult::Locked);
        assert_eq!(s.attempts(), 5);
        assert!(s.locked);
        assert!(!s.used);
    }

    #[test]
    fn shared_t06_expiry_second_itself_still_valid() {
        let mut s = shared_session();
        assert_eq!(s.verify("123456", 1300), VerifyResult::Ok);
        assert!(s.used);
    }

    #[test]
    fn shared_t07_past_expiry_everything_expired_and_uncounted() {
        let mut s = shared_session();
        assert_eq!(s.verify("000000", 1301), VerifyResult::Expired);
        assert_eq!(s.verify("123456", 1302), VerifyResult::Expired);
        assert_eq!(s.attempts(), 0);
        assert!(!s.locked);
        assert!(!s.used);
    }

    #[test]
    fn shared_t08_wrong_at_boundary_counts_past_expiry_does_not() {
        let mut s = shared_session();
        assert_eq!(s.verify("000000", 1300), VerifyResult::WrongCode);
        assert_eq!(s.verify("000000", 1301), VerifyResult::Expired);
        assert_eq!(s.verify("123456", 1301), VerifyResult::Expired);
        assert_eq!(s.attempts(), 1);
        assert!(!s.locked);
        assert!(!s.used);
    }

    #[test]
    fn shared_t09_after_use_wrong_is_used_never_counted() {
        let mut s = shared_session();
        assert_eq!(s.verify("123456", 1010), VerifyResult::Ok);
        for i in 0..6 {
            assert_eq!(
                s.verify("000000", 1011 + i),
                VerifyResult::AlreadyUsed
            );
        }
        // Expiry precedes used: past the deadline the answer flips.
        assert_eq!(s.verify("123456", 1301), VerifyResult::Expired);
        assert_eq!(s.attempts(), 0);
        assert!(!s.locked);
        assert!(s.used);
    }

    #[test]
    fn shared_t10_generation_contract() {
        let s = PairingSession::new(1000);
        assert_eq!(s.code().len(), 6);
        assert!(s.code().chars().all(|c| c.is_ascii_digit()));
        let n: u32 = s.code().parse().unwrap();
        assert!((100_000..=999_999).contains(&n));
        assert_eq!(s.expires_at_unix(), 1000 + CODE_TTL_SECONDS);
    }
}
