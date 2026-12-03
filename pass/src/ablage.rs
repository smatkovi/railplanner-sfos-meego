//! Files: always write a side file and rename, so an empty battery never
//! leaves half a file. Account and passes are readable by the owner only.

use serde_json::Value;
use std::fs;
use std::io::Write;
use std::os::unix::fs::OpenOptionsExt;
use std::path::{Path, PathBuf};

/// <RP_DATA>/pass, RP_DATA set by the interface (Sailjail data folder).
pub fn ordner() -> PathBuf {
    let basis = std::env::var("RP_DATA").unwrap_or_else(|_| {
        format!("{}/.local/share/railplanner", std::env::var("HOME").unwrap_or_else(|_| "/home/user".into()))
    });
    let p = Path::new(&basis).join("pass");
    let _ = fs::create_dir_all(&p);
    p
}

fn schreiben_mit(pfad: &Path, inhalt: &[u8], modus: u32) -> std::io::Result<()> {
    let neben = pfad.with_extension("tmp");
    {
        let mut f = fs::OpenOptions::new().create(true).write(true).truncate(true).mode(modus).open(&neben)?;
        f.write_all(inhalt)?;
        f.sync_all()?;
    }
    fs::rename(&neben, pfad)
}
pub fn schreiben_geheim(pfad: &Path, wert: &Value) -> std::io::Result<()> {
    schreiben_mit(pfad, wert.to_string().as_bytes(), 0o600)
}
pub fn schreiben_roh(pfad: &Path, roh: &[u8]) -> std::io::Result<()> {
    schreiben_mit(pfad, roh, 0o600)
}
