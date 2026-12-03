//! Language of the messages for the interface ("lang" command): English by
//! default, German on request.
use std::sync::atomic::{AtomicBool, Ordering};

static DEUTSCH: AtomicBool = AtomicBool::new(false);

pub fn setzen(lang: &str) {
    DEUTSCH.store(lang == "de", Ordering::Relaxed);
}
/// German or English text
pub fn t(de: &str, en: &str) -> String {
    if DEUTSCH.load(Ordering::Relaxed) { de.to_string() } else { en.to_string() }
}
