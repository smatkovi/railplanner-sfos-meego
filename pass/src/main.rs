//! railplanner-pass: the mobile pass side of RailPlanner for Sailfish OS
//! and MeeGo Harmattan.
//!
//! Reads `id TAB command TAB json` lines from stdin and writes one
//! `id TAB 1|0 TAB json` line per request; each request in its own thread.
//! Ends when stdin ends (the app closed).
//!
//!     printf '1\tstatus\t{}\n' | RP_DATA=/tmp/x railplanner-pass

mod ablage;
mod api;
mod konto;
mod netz;
mod sprache;
mod srp;

use serde_json::Value;
use std::io::{BufRead, Write};
use std::sync::{Arc, Mutex};

pub fn protokoll(zeile: &str) {
    eprintln!("pass: {}", zeile);
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() > 1 && args[1] == "--srp-test" {
        // a_hex b_hex salt_hex pool user password -> hex key (cross-check with pycognito)
        let a = num_bigint::BigUint::parse_bytes(args[2].as_bytes(), 16).unwrap();
        let s = srp::Srp::with_a(a);
        let k = s.auth_key(&args[5], &args[6], &args[7], &args[3], &args[4]).unwrap();
        println!("{}", s.a_hex());
        println!("{}", k.iter().map(|b| format!("{:02x}", b)).collect::<String>());
        return;
    }
    // language from the interface's settings.json, so a restarted service
    // does not fall back to English until the next "lang" command
    if let Some(l) = ablage::ordner().parent()
        .and_then(|d| std::fs::read(d.join("settings.json")).ok())
        .and_then(|b| serde_json::from_slice::<serde_json::Value>(&b).ok())
        .and_then(|v| v["lang"].as_str().map(String::from)) {
        sprache::setzen(&l);
    }
    let kontext = Arc::new(api::Kontext::neu(ablage::ordner()));
    let aus = Arc::new(Mutex::new(std::io::stdout()));
    let mut faeden = Vec::new();
    for zeile in std::io::stdin().lock().lines() {
        let zeile = match zeile { Ok(z) => z, Err(_) => break };
        let mut t = zeile.splitn(3, '\t');
        let (id, befehl, json) = match (t.next(), t.next(), t.next()) {
            (Some(i), Some(b), Some(j)) => (i.to_string(), b.to_string(), j.to_string()),
            _ => continue,
        };
        let k = kontext.clone();
        let aus = aus.clone();
        faeden.push(std::thread::spawn(move || {
            let w: Value = serde_json::from_str(&json).unwrap_or(Value::Null);
            let e = api::bearbeiten(&k, &befehl, &w);
            if let Err(f) = &e { protokoll(&format!("{}: {}", befehl, f)); }
            let (ok, text) = match e { Ok(v) => ("1", v.to_string()), Err(f) => ("0", Value::String(f).to_string()) };
            let mut o = aus.lock().unwrap_or_else(|x| x.into_inner());
            let _ = o.write_all(format!("{}\t{}\t{}\n", id, ok, text).as_bytes());
            let _ = o.flush();
        }));
    }
    // stdin closed: let running requests finish before exiting
    for f in faeden {
        let _ = f.join();
    }
}
