//! Guest login as the Rail Planner app does it without an Eurail account:
//! a random device name is username *and* password in the guest Cognito
//! pool (signed up once), then USER_SRP_AUTH; the ID token authorises the
//! mobile pass API. The device is registered with the pass API once
//! (devicekey -> mobile/devices); its id goes into X-Device-ID.
//!
//! Everything lives in <data>/pass/account.json (0600).

use crate::netz::{Netz, Rumpf};
use crate::srp;
use serde_json::{json, Value};
use std::path::PathBuf;
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

const COGNITO: &str = "https://cognito-idp.eu-central-1.amazonaws.com/";
const POOL_ID: &str = "eu-central-1_YY27J5iTD";
const CLIENT_ID: &str = "6ht10nvl65r8bghovr9lmc8lpv";
const DEVICEKEY: &str = "https://3uiwjsimnh.execute-api.eu-central-1.amazonaws.com/Prod/devicekey";
pub const PASS_API: &str = "https://api.mobilepass.eurail.com/v1/";

pub fn jetzt() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

pub struct Konto {
    pfad: PathBuf,
    zustand: Mutex<Value>,
}

impl Konto {
    pub fn neu(ordner: &PathBuf) -> Konto {
        let pfad = ordner.join("account.json");
        let zustand = std::fs::read(&pfad)
            .ok()
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or_else(|| json!({}));
        Konto { pfad, zustand: Mutex::new(zustand) }
    }

    fn speichern(&self, z: &Value) {
        let _ = crate::ablage::schreiben_geheim(&self.pfad, z);
    }

    pub fn geraetename(&self) -> String {
        let mut z = self.zustand.lock().unwrap();
        if let Some(n) = z["deviceName"].as_str() {
            return n.to_string();
        }
        // like UserNameIdClientBase: UUID(l, l) from a 64-bit device id
        let mut r = [0u8; 8];
        getrandom::getrandom(&mut r).expect("no randomness");
        let l = u64::from_be_bytes(r);
        let name = format!(
            "{:08X}-{:04X}-{:04X}-{:04X}-{:012X}",
            l >> 32, (l >> 16) & 0xffff, l & 0xffff, l >> 48, l & 0xffff_ffff_ffff
        );
        z["deviceName"] = json!(name);
        self.speichern(&z);
        name
    }

    /// "SignD:ABC_DEF_GH" part of the app's user agent
    pub fn user_agent(&self) -> String {
        let n = self.geraetename();
        let s = if n.len() >= 8 { format!("{}_{}_{}", &n[0..3], &n[3..6], &n[6..8]) } else { String::new() };
        format!("Eurail/54.9.1 (org.eurail.railplanner; build:566; Android 14, SignD:{})", s)
    }

    pub fn status(&self) -> Value {
        let z = self.zustand.lock().unwrap();
        json!({
            "guest": z["signedUp"].as_bool().unwrap_or(false),
            "device": z["deviceId"].is_string(),
        })
    }

    fn cognito(&self, netz: &Netz, ziel: &str, rumpf: Value) -> Result<Value, String> {
        let kopf = vec![
            ("X-Amz-Target".to_string(), format!("AWSCognitoIdentityProviderService.{}", ziel)),
            ("X-Amz-User-Agent".to_string(), "aws-sdk-android/2.75.0".to_string()),
        ];
        let a = netz.senden("POST", COGNITO, &kopf, Rumpf::Roh("application/x-amz-json-1.1", rumpf.to_string()), true)?;
        let v = a.json()?;
        if a.status >= 400 {
            let typ = v["__type"].as_str().unwrap_or("").rsplit('#').next().unwrap_or("").to_string();
            return Err(format!("{}: {}", typ, v["message"].as_str().unwrap_or(&a.text)));
        }
        Ok(v)
    }

    fn anmelden(&self, netz: &Netz) -> Result<(), String> {
        let name = self.geraetename();
        let angemeldet = self.zustand.lock().unwrap()["signedUp"].as_bool().unwrap_or(false);
        if !angemeldet {
            match self.cognito(netz, "SignUp", json!({
                "ClientId": CLIENT_ID, "Username": name, "Password": name,
                "UserAttributes": [{"Name": "name", "Value": name}]
            })) {
                Ok(_) => {}
                Err(e) if e.starts_with("UsernameExistsException") => {}
                Err(e) => return Err(format!("{}: {}", crate::sprache::t("Gast-Anmeldung fehlgeschlagen", "Guest login failed"), e)),
            }
            let mut z = self.zustand.lock().unwrap();
            z["signedUp"] = json!(true);
            self.speichern(&z);
        }
        let srp = srp::Srp::new();
        let start = self.cognito(netz, "InitiateAuth", json!({
            "AuthFlow": "USER_SRP_AUTH", "ClientId": CLIENT_ID,
            "AuthParameters": {"USERNAME": name, "SRP_A": srp.a_hex()}
        }))?;
        let p = &start["ChallengeParameters"];
        let user_id = p["USER_ID_FOR_SRP"].as_str().ok_or("SRP: USER_ID_FOR_SRP fehlt")?;
        let pool = POOL_ID.split('_').nth(1).unwrap();
        let key = srp.auth_key(pool, user_id, &name,
                               p["SRP_B"].as_str().ok_or("SRP_B fehlt")?,
                               p["SALT"].as_str().ok_or("SALT fehlt")?)?;
        let ts = srp::timestamp(jetzt());
        let block = p["SECRET_BLOCK"].as_str().ok_or("SECRET_BLOCK fehlt")?;
        let sig = srp::signature(&key, pool, user_id, block, &ts)?;
        let antwort = self.cognito(netz, "RespondToAuthChallenge", json!({
            "ChallengeName": "PASSWORD_VERIFIER", "ClientId": CLIENT_ID,
            "ChallengeResponses": {
                "USERNAME": p["USERNAME"].as_str().unwrap_or(user_id),
                "TIMESTAMP": ts, "PASSWORD_CLAIM_SECRET_BLOCK": block,
                "PASSWORD_CLAIM_SIGNATURE": sig
            }
        }))?;
        self.tokens_merken(&antwort["AuthenticationResult"])
    }

    fn tokens_merken(&self, r: &Value) -> Result<(), String> {
        let id = r["IdToken"].as_str().ok_or("Cognito: kein IdToken")?;
        let mut z = self.zustand.lock().unwrap();
        z["idToken"] = json!(id);
        if let Some(rt) = r["RefreshToken"].as_str() {
            z["refreshToken"] = json!(rt);
        }
        z["expires"] = json!(jetzt() + r["ExpiresIn"].as_u64().unwrap_or(3600) - 120);
        self.speichern(&z);
        Ok(())
    }

    /// A valid ID token: cached, refreshed, or a fresh login.
    pub fn token(&self, netz: &Netz) -> Result<String, String> {
        let (tok, ablauf, refresh) = {
            let z = self.zustand.lock().unwrap();
            (z["idToken"].as_str().map(String::from), z["expires"].as_u64().unwrap_or(0),
             z["refreshToken"].as_str().map(String::from))
        };
        if let Some(t) = tok {
            if jetzt() < ablauf {
                return Ok(t);
            }
        }
        if let Some(rt) = refresh {
            match self.cognito(netz, "InitiateAuth", json!({
                "AuthFlow": "REFRESH_TOKEN_AUTH", "ClientId": CLIENT_ID,
                "AuthParameters": {"REFRESH_TOKEN": rt}
            })) {
                Ok(r) => { self.tokens_merken(&r["AuthenticationResult"])?; }
                Err(_) => self.anmelden(netz)?,
            }
        } else {
            self.anmelden(netz)?;
        }
        let z = self.zustand.lock().unwrap();
        Ok(z["idToken"].as_str().unwrap_or("").to_string())
    }

    /// The X-Device-ID, registering this phone with the pass API once.
    pub fn geraet(&self, netz: &Netz) -> Result<String, String> {
        if let Some(d) = self.zustand.lock().unwrap()["deviceId"].as_str() {
            return Ok(d.to_string());
        }
        let tok = self.token(netz)?;
        let name = self.geraetename();
        let auth = vec![("Authorization".to_string(), format!("Bearer {}", tok)),
                        ("User-Agent".to_string(), self.user_agent())];
        let a = netz.senden("GET", &format!("{}?deviceId={}", DEVICEKEY, name), &auth, Rumpf::Keiner, true)?;
        let v = a.json()?;
        let key = v["data"]["deviceKey"].as_str()
            .ok_or_else(|| format!("Geräteschlüssel: HTTP {} {:.100}", a.status, a.text))?.to_string();
        let modell = std::fs::read_to_string("/etc/hw-release").ok()
            .and_then(|t| t.lines().find(|l| l.starts_with("NAME=")).map(|l| l[5..].trim_matches('"').to_string()))
            .unwrap_or_else(|| "Sailfish".to_string());
        let r = netz.senden("POST", &format!("{}mobile/devices", PASS_API), &auth,
                            Rumpf::Json(&json!({"id": key, "name": modell, "os": "Android"})), true)?;
        if r.status >= 400 {
            return Err(format!("Gerät registrieren: HTTP {} {:.200}", r.status, r.text));
        }
        let id = r.json()?["id"].as_str().map(String::from).unwrap_or(key);
        let mut z = self.zustand.lock().unwrap();
        z["deviceId"] = json!(id);
        self.speichern(&z);
        Ok(id)
    }
}
