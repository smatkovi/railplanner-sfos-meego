//! Commands of the pass service. Every change on the server (redeem,
//! activations) only happens on an explicit command from the interface,
//! which asks the user first.

use crate::konto::{Konto, PASS_API};
use crate::netz::{Antwort, Netz, Rumpf};
use serde_json::{json, Value};
use std::path::PathBuf;
use std::sync::Mutex;

// versions of the mobile pass terms and privacy policy the app accepts
// when redeeming (strings version_local_tcmp / version_local_ppmp)
const TC_VERSION: i64 = 4;
const PP_VERSION: i64 = 3;

pub struct Kontext {
    pub netz: Netz,
    pub konto: Konto,
    ordner: PathBuf,
    passes: Mutex<Value>,
    /// My Trip: journeys added to the pass, kept on the phone (trips.json)
    fahrten: Mutex<Value>,
}

impl Kontext {
    pub fn neu(ordner: PathBuf) -> Kontext {
        let _ = std::fs::create_dir_all(ordner.join("img"));
        let passes = std::fs::read(ordner.join("passes.json"))
            .ok()
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or_else(|| json!({}));
        let fahrten = std::fs::read(ordner.join("trips.json"))
            .ok()
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or_else(|| json!([]));
        Kontext { netz: Netz::neu(), konto: Konto::neu(&ordner), ordner, passes: Mutex::new(passes), fahrten: Mutex::new(fahrten) }
    }

    fn aktualisiert_merken(&self) {
        let _ = crate::ablage::schreiben_geheim(&self.ordner.join("meta.json"), &json!({"refreshed": crate::konto::jetzt()}));
    }
    fn aktualisiert(&self) -> u64 {
        std::fs::read(self.ordner.join("meta.json")).ok()
            .and_then(|b| serde_json::from_slice::<Value>(&b).ok())
            .and_then(|v| v["refreshed"].as_u64()).unwrap_or(0)
    }

    /// Fetch the barcode and security image of every travel day from today on
    /// that is not on the phone yet -- right after an activation, over the
    /// connection that is still open, so the ticket later shows offline.
    fn bilder_vorladen(&self, pass_id: &str) {
        let p = match self.pass(pass_id) { Ok(p) => p, Err(_) => return };
        let heute = {
            let (y, m, d) = crate::srp::civil((crate::konto::jetzt() / 86400) as i64);
            format!("{:04}-{:02}-{:02}", y, m, d)
        };
        for r in p["travels"].as_array().cloned().unwrap_or_default() {
            if r["date"].as_str().map(|d| d >= heute.as_str()) != Some(true) {
                continue;
            }
            if let Some(t) = r["id"].as_i64() {
                let _ = bearbeiten(self, "ticket", &json!({"passId": pass_id, "travelId": t}));
            }
        }
    }

    fn pass_merken(&self, p: &Value) {
        if let Some(id) = p["id"].as_str() {
            let mut alle = self.passes.lock().unwrap();
            alle[id] = p.clone();
            let _ = crate::ablage::schreiben_geheim(&self.ordner.join("passes.json"), &alle);
        }
    }
    fn pass(&self, id: &str) -> Result<Value, String> {
        let alle = self.passes.lock().unwrap();
        if alle[id].is_object() { Ok(alle[id].clone()) } else { Err(crate::sprache::t("Unbekannter Pass", "Unknown pass")) }
    }

    fn kopf(&self, mit_geraet: bool) -> Result<Vec<(String, String)>, String> {
        let tok = self.konto.token(&self.netz)?;
        let mut k = vec![
            ("Authorization".to_string(), format!("Bearer {}", tok)),
            ("User-Agent".to_string(), self.konto.user_agent()),
            ("Accept-Language".to_string(), "de".to_string()),
        ];
        if mit_geraet {
            k.push(("X-Device-ID".to_string(), self.konto.geraet(&self.netz)?));
        }
        Ok(k)
    }

    fn rufen(&self, methode: &str, pfad: &str, rumpf: Option<&Value>) -> Result<Antwort, String> {
        let kopf = self.kopf(true)?;
        let r = match rumpf { Some(v) => Rumpf::Json(v), None => Rumpf::Keiner };
        // personal data (names, birth date) -> never into the log
        self.netz.senden(methode, &format!("{}{}", PASS_API, pfad), &kopf, r, true)
    }

    /// A pass from a 2xx answer, otherwise the server's error as text.
    fn pass_antwort(&self, a: Antwort) -> Result<Value, String> {
        if a.status >= 400 {
            return Err(fehler(&a));
        }
        let p = a.json()?;
        self.pass_merken(&p);
        Ok(zusammenfassung(&p))
    }
}

impl Kontext {
    fn fahrten_speichern(&self, f: &Value) {
        let _ = crate::ablage::schreiben_geheim(&self.ordner.join("trips.json"), f);
    }
}

fn neue_id() -> String {
    let mut r = [0u8; 8];
    let _ = getrandom::getrandom(&mut r);
    r.iter().map(|b| format!("{:02x}", b)).collect()
}

/// A connection of the timetable engine -> a My Trip journey.
/// Engine shapes: date [d,m,y]; section {dep:{loc,dep},arr:{loc,arr},train?}
fn fahrt_aus_verbindung(c: &Value) -> Result<Value, String> {
    let d = c["date"].as_array().ok_or_else(|| crate::sprache::t("Verbindung ohne Datum", "Connection without date"))?;
    let (tag, monat, jahr) = (d[0].as_i64().unwrap_or(0), d[1].as_i64().unwrap_or(0), d[2].as_i64().unwrap_or(0));
    // day offsets of the legs shift the date (night trains)
    let basis = tage_seit_1970(jahr, monat, tag);
    let mut legs = vec![];
    for (i, s) in c["sections"].as_array().ok_or_else(|| crate::sprache::t("Verbindung ohne Abschnitte", "Connection without sections"))?.iter().enumerate() {
        if s["train"].is_null() {
            continue;
        }
        let ab = &s["dep"]["dep"];
        let an = &s["arr"]["arr"];
        let ab_tag = basis + ab[2].as_i64().unwrap_or(0);
        legs.push(json!({
            "id": neue_id(), "order": i, "train": s["train"], "admin": s["admin"],
            "from": s["dep"]["loc"]["name"], "to": s["arr"]["loc"]["name"],
            "date": datum_text(ab_tag), "dep": [ab[0], ab[1]], "arr": [an[0], an[1]],
            "arrDate": datum_text(basis + an[2].as_i64().unwrap_or(0)),
            "checkedIn": false
        }));
    }
    if legs.is_empty() {
        return Err(crate::sprache::t("Die Verbindung hat keinen Zug.", "The connection has no train."));
    }
    let erste = legs[0].clone();
    let letzte = legs[legs.len() - 1].clone();
    Ok(json!({
        "id": neue_id(), "date": erste["date"], "from": erste["from"], "to": letzte["to"],
        "dep": erste["dep"], "arr": letzte["arr"], "arrDate": letzte["arrDate"], "legs": legs
    }))
}

fn tage_seit_1970(y: i64, m: i64, d: i64) -> i64 {
    // inverse of srp::civil (Howard Hinnant)
    let y = if m <= 2 { y - 1 } else { y };
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let mp = (m + 9) % 12;
    let doy = (153 * mp + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146097 + doe - 719468
}
#[cfg(test)]
pub fn tage_seit_1970_pub(y: i64, m: i64, d: i64) -> i64 { tage_seit_1970(y, m, d) }
fn datum_text(t: i64) -> String {
    let (y, m, d) = crate::srp::civil(t);
    format!("{:04}-{:02}-{:02}", y, m, d)
}

/// PNG, JPEG, GIF or WebP by their magic bytes.
fn ist_bild(b: &[u8]) -> bool {
    b.starts_with(b"\x89PNG") || b.starts_with(b"\xff\xd8\xff") || b.starts_with(b"GIF8")
        || (b.len() > 12 && &b[0..4] == b"RIFF" && &b[8..12] == b"WEBP")
}

fn fehler(a: &Antwort) -> String {
    let v: Value = serde_json::from_str(&a.text).unwrap_or(Value::Null);
    let code = v["code"].as_str().unwrap_or("");
    let text = match code {
        "ALREADY_REDEEMED" | "DEVICE_BIND_ERROR" => crate::sprache::t("Der Pass ist schon auf einem anderen Telefon.", "The pass is already on another phone."),
        "ALREADY_REDEEMED_NO_UNREDEEM" | "DEVICE_BIND_NO_UNREDEEM_ERROR" => crate::sprache::t("Der Pass ist auf einem anderen Telefon und kann nicht mehr umziehen.", "The pass is on another phone and cannot move any more."),
        "NO_PASSES_FOR_REDEEM" | "VALIDATION_ERROR" => crate::sprache::t("Passnummer und Nachname passen nicht zusammen.", "Pass number and last name do not match."),
        "MFA_TOKEN_EXPIRED" => crate::sprache::t("Der Code ist abgelaufen. Bitte neu anfordern.", "The code has expired. Please request a new one."),
        "MFA_VALIDATION_ERROR" => crate::sprache::t("Der Code stimmt nicht.", "The code is wrong."),
        "MFA_MAX_ATTEMPTS_EXCEEDED" => crate::sprache::t("Zu viele falsche Codes. Bitte später erneut versuchen.", "Too many wrong codes. Please try again later."),
        "DAY_ALREADY_ACTIVATED" => crate::sprache::t("Dieser Tag ist schon aktiviert.", "This day is already activated."),
        "TRAVEL_DATE_OUT_OF_PASS_START_END_DATE" => crate::sprache::t("Das Datum liegt außerhalb der Gültigkeit des Passes.", "The date is outside the validity of the pass."),
        "TRAVEL_DATE_IN_THE_PAST" => crate::sprache::t("Das Datum liegt in der Vergangenheit.", "The date is in the past."),
        "START_DATE_IN_THE_PAST_OR_TODAY" | "PASS_START_DATE_IN_THE_PAST" => crate::sprache::t("Das Startdatum muss in der Zukunft liegen.", "The start date must be in the future."),
        "PASS_IS_BLOCKED" => crate::sprache::t("Der Pass ist gesperrt.", "The pass is blocked."),
        "PASS_IS_EXPIRED" => crate::sprache::t("Der Pass ist abgelaufen.", "The pass has expired."),
        "ACTIVATE_NOT_POSSIBLE" => crate::sprache::t("Aktivieren ist nicht möglich.", "Activation is not possible."),
        "INVALID_VERSION" => crate::sprache::t("Der Pass wurde inzwischen geändert. Bitte aktualisieren.", "The pass has changed meanwhile. Please refresh."),
        "INBOUND_OUTBOUND_ALREADY_ACTIVATED" => crate::sprache::t("Diese Heimatland-Fahrt ist schon eingetragen.", "This home country trip is already added."),
        "INBOUND_OUTBOUND_DATE_IN_THE_PAST_OR_TODAY" => crate::sprache::t("Heimatland-Fahrten lassen sich nur für künftige Tage ändern.", "Home country trips can only be changed for future days."),
        "INCOMPATIBLE_MOBILE_APPLICATION" => crate::sprache::t("Der Server lehnt diese App-Version ab.", "The server rejects this app version."),
        "FILE_HAS_NOT_BEEN_GENERATED_YET" => crate::sprache::t("Das Ticket ist noch nicht fertig. Gleich nochmal versuchen.", "The ticket is not ready yet. Try again in a moment."),
        _ => String::new(),
    };
    if !text.is_empty() {
        return text;
    }
    let msg = v["message"].as_str().unwrap_or("");
    format!("Server: HTTP {} {} {}", a.status, code, if msg.is_empty() { a.text.chars().take(160).collect::<String>() } else { msg.to_string() })
}

/// What the interface shows; the full server object stays in passes.json.
fn zusammenfassung(p: &Value) -> Value {
    let reisende: Vec<Value> = p["travellers"].as_array().cloned().unwrap_or_default().iter()
        .map(|t| json!({"first": t["firstName"], "last": t["lastName"], "category": t["category"], "residence": t["countryOfResidence"], "birth": t["dateOfBirth"]}))
        .collect();
    let name = p["product"]["productName"]["de"].as_str()
        .or(p["product"]["productName"]["en"].as_str())
        .map(String::from)
        .or_else(|| p["product"]["productName"].as_object().and_then(|m| m.values().next()).and_then(|v| v.as_str()).map(String::from))
        .unwrap_or_default();
    // once the pass is active the server lists every travel day of the pass
    // as a slot; only the ones with a date have been used
    let tage: Vec<Value> = p["travels"].as_array().cloned().unwrap_or_default().iter()
        .filter(|t| t["date"].as_str().map(|d| !d.is_empty()).unwrap_or(false))
        .map(|t| json!({"id": t["id"], "date": t["date"], "activatedOn": t["activatedOn"], "class": t["travellingClass"], "type": t["type"], "countries": t["countries"],
                        "ticket": t["travelVersion"]["barcodeToken"].is_string()}))
        .collect();
    json!({
        "id": p["id"], "passNumber": p["passNumber"], "state": p["state"], "version": p["version"],
        "name": name, "class": p["product"]["travellingClass"], "type": p["product"]["productType"],
        "validity": p["product"]["validityPeriod"], "amount": p["product"]["validityAmount"],
        "start": p["startDate"], "end": p["endDate"], "expiry": p["expiryDate"],
        "firstActivation": p["firstPossibleActivationDate"],
        "travellers": reisende, "travels": tage, "inout": p["inboundoutbound"],
        "needPassport": !reisepass_da(p),
    })
}

fn reisepass_da(p: &Value) -> bool {
    p["travellers"].as_array().map(|l| !l.is_empty() && l.iter().all(|t| t["passportNumber"].as_str().map_or(false, |n| !n.trim().is_empty()))).unwrap_or(false)
}

/// Like the official app before activating: the traveller's passport (or ID
/// card) number goes onto the pass, PATCH .../travellers/{id}, unless the
/// same number is already there. Without it the server answers 400.
fn reisepass_setzen(k: &Kontext, id: &str, w: &Value) -> Result<(), String> {
    let nummer = match w["passport"].as_str().map(|n| n.trim().to_uppercase()).filter(|n| !n.is_empty()) {
        Some(n) => n,
        None => {
            if reisepass_da(&k.pass(id)?) { return Ok(()); }
            return Err(crate::sprache::t("Für die Aktivierung braucht der Pass deine Reisepass- oder Ausweisnummer.",
                                         "Activation needs your passport or ID card number."));
        }
    };
    let p = k.pass(id)?;
    for t in p["travellers"].as_array().cloned().unwrap_or_default() {
        if t["passportNumber"].as_str() == Some(nummer.as_str()) { continue; }
        let tid = t["id"].as_i64().ok_or("traveller id fehlt")?;
        let v = k.pass(id)?["version"].clone();
        let a = k.rufen("PATCH", &format!("mobile/passes/{}/travellers/{}?version={}", id, tid, v), Some(&json!({"passportNumber": nummer})))?;
        k.pass_antwort(a)?;
    }
    Ok(())
}

fn s<'a>(w: &'a Value, k: &str) -> Result<&'a str, String> {
    w[k].as_str().filter(|x| !x.is_empty()).ok_or_else(|| format!("{} {}", k, crate::sprache::t("fehlt", "missing")))
}
fn datum(w: &Value) -> Result<String, String> {
    let d = s(w, "date")?;
    let ok = d.len() == 10 && d.as_bytes()[4] == b'-' && d.as_bytes()[7] == b'-';
    if ok { Ok(d.to_string()) } else { Err(crate::sprache::t("Datum im Format JJJJ-MM-TT", "Date as YYYY-MM-DD")) }
}

pub fn bearbeiten(k: &Kontext, befehl: &str, w: &Value) -> Result<Value, String> {
    match befehl {
        "lang" => {
            crate::sprache::setzen(w["lang"].as_str().unwrap_or("en"));
            Ok(json!({}))
        }
        "status" => {
            let alle = k.passes.lock().unwrap();
            let liste: Vec<Value> = alle.as_object().map(|m| m.values().map(zusammenfassung).collect()).unwrap_or_default();
            // seconds since the last refresh: the interface only refreshes on its
            // own when the saved state is old (2G: no traffic on every visit)
            let alter = crate::konto::jetzt().saturating_sub(k.aktualisiert());
            Ok(json!({"account": k.konto.status(), "passes": liste, "age": alter}))
        }
        // log in (guest) and register the device, without touching any pass
        "connect" => {
            k.konto.token(&k.netz)?;
            k.konto.geraet(&k.netz)?;
            Ok(k.konto.status())
        }
        "refresh" => {
            let ids: Vec<String> = k.passes.lock().unwrap().as_object().map(|m| m.keys().cloned().collect()).unwrap_or_default();
            let mut liste = vec![];
            for id in ids {
                let a = k.rufen("GET", &format!("mobile/passes/{}", id), None)?;
                liste.push(k.pass_antwort(a)?);
            }
            k.aktualisiert_merken();
            Ok(json!({"passes": liste}))
        }
        // add a pass to this phone: first without code -> e-mail with a code (202)
        "redeem" => {
            let nummer = s(w, "passNumber")?.trim().to_uppercase();
            let name = s(w, "lastName")?.trim().to_string();
            let mut rumpf = json!({
                "passNumber": nummer, "travellerLastName": name,
                "legal": {"termsAndConditionsVersionRedeeming": TC_VERSION, "privacyPolicyVersionRedeeming": PP_VERSION}
            });
            if let Some(code) = w["code"].as_str().filter(|c| !c.trim().is_empty()) {
                rumpf["token"] = json!(code.trim());
            }
            let neu = w["newPhone"].as_bool().unwrap_or(false);
            let a = k.rufen("PUT", &format!("mobile/passes/redeem?newPhone={}", neu), Some(&rumpf))?;
            if a.status == 202 {
                let v = a.json()?;
                return Ok(json!({"needCode": true, "email": v["emailSentTo"], "validUntil": v["validUntil"]}));
            }
            if a.status >= 400 {
                return Err(fehler(&a));
            }
            let v = a.json()?;
            let liste: Vec<Value> = match v { Value::Array(l) => l, p => vec![p] };
            let mut aus = vec![];
            for p in liste {
                k.pass_merken(&p);
                aus.push(zusammenfassung(&p));
            }
            Ok(json!({"passes": aus}))
        }
        // passport/ID number onto the pass on its own (the Harmattan interface
        // sends it first, then activates)
        "passport" => {
            let id = s(w, "passId")?;
            s(w, "passport")?;
            reisepass_setzen(k, id, w)?;
            Ok(zusammenfassung(&k.pass(id)?))
        }
        // first travel day = start of validity
        "activate_pass" => {
            let id = s(w, "passId")?;
            let tag = datum(w)?;
            reisepass_setzen(k, id, w)?;
            let p = k.pass(id)?;
            let a = k.rufen("POST", &format!("mobile/passes/{}/activate?version={}", id, p["version"]), Some(&json!({"date": tag})))?;
            {
                let r = k.pass_antwort(a)?;
                k.bilder_vorladen(id);
                Ok(r)
            }
        }
        "change_start" => {
            let id = s(w, "passId")?;
            let p = k.pass(id)?;
            let a = k.rufen("PATCH", &format!("mobile/passes/{}/activate?version={}", id, p["version"]), Some(&json!({"date": datum(w)?})))?;
            k.pass_antwort(a)
        }
        "deactivate_pass" => {
            let id = s(w, "passId")?;
            let p = k.pass(id)?;
            let a = k.rufen("DELETE", &format!("mobile/passes/{}/activate?version={}", id, p["version"]), None)?;
            k.pass_antwort(a)
        }
        // a travel day (flexi pass); inout: the day also holds a home country trip
        "activate_day" => {
            let id = s(w, "passId")?;
            let tag = datum(w)?;
            // pass not active yet: first activate it from this day on, as the
            // official app does in its own step before any travel day
            if !k.pass(id)?["startDate"].is_string() {
                reisepass_setzen(k, id, w)?;
                let p = k.pass(id)?;
                let a = k.rufen("POST", &format!("mobile/passes/{}/activate?version={}", id, p["version"]), Some(&json!({"date": tag})))?;
                k.pass_antwort(a)?;
            }
            let p = k.pass(id)?;
            let io = w["inout"].as_bool().unwrap_or(false);
            let a = k.rufen("POST", &format!("mobile/passes/{}/travels/activate?changePass=true&version={}&inboundoutbound={}", id, p["version"], io),
                            Some(&json!({"date": datum(w)?})))?;
            {
                let r = k.pass_antwort(a)?;
                k.bilder_vorladen(id);
                Ok(r)
            }
        }
        "deactivate_day" => {
            let id = s(w, "passId")?;
            let p = k.pass(id)?;
            let t = w["travelId"].as_i64().ok_or("travelId fehlt")?;
            let a = k.rufen("DELETE", &format!("mobile/passes/{}/travels/{}/activate?changePass=false&version={}", id, t, p["version"]), None)?;
            k.pass_antwort(a)
        }
        "activate_inout" => {
            let id = s(w, "passId")?;
            let p = k.pass(id)?;
            let a = k.rufen("PATCH", &format!("mobile/passes/{}/inboundoutbound?version={}", id, p["version"]), Some(&json!({"date": datum(w)?})))?;
            {
                let r = k.pass_antwort(a)?;
                k.bilder_vorladen(id);
                Ok(r)
            }
        }
        "deactivate_inout" => {
            let id = s(w, "passId")?;
            let p = k.pass(id)?;
            let io = w["inoutId"].as_i64().ok_or("inoutId fehlt")?;
            let a = k.rufen("DELETE", &format!("mobile/passes/{}/inboundoutbound/{}?version={}", id, io, p["version"]), None)?;
            k.pass_antwort(a)
        }
        // barcode + security image of a travel day, cached for offline use
        "ticket" => {
            let id = s(w, "passId")?;
            let t = w["travelId"].as_i64().ok_or("travelId fehlt")?;
            let p = k.pass(id)?;
            let reise = p["travels"].as_array().and_then(|l| l.iter().find(|x| x["id"].as_i64() == Some(t)).cloned())
                .ok_or_else(|| crate::sprache::t("Unbekannter Reisetag", "Unknown travel day"))?;
            let v = &reise["travelVersion"];
            let mut aus = json!({});
            for (art, pfad, tk, vk, hk, hv) in [
                ("barcode", "barcode", "barcodeToken", "barcodeVersion", "X-Barcode-Token", "X-Barcode-Version"),
                ("security", "securityImage", "securityImageToken", "securityImageVersion", "X-Security-Image-Token", "X-Security-Image-Version"),
            ] {
                let tok = v[tk].as_str().ok_or_else(|| crate::sprache::t("Für diesen Tag gibt es noch kein Ticket.", "There is no ticket for this day yet."))?;
                let ver = v[vk].as_str().unwrap_or("");
                let datei = k.ordner.join("img").join(format!("{}-{}-{}-{}.png", id, t, art, ver));
                // an earlier version cached the server's "not generated yet"
                // JSON as the image: drop anything that is not a picture
                if datei.exists() && !std::fs::read(&datei).map(|b| ist_bild(&b)).unwrap_or(false) {
                    let _ = std::fs::remove_file(&datei);
                }
                if !datei.exists() {
                    let mut kopf = k.kopf(false)?;
                    kopf.push((hk.to_string(), tok.to_string()));
                    kopf.push((hv.to_string(), ver.to_string()));
                    let (st, roh) = k.netz.holen_roh_mit(&format!("{}mobile/passes/{}/travels/{}/{}", PASS_API, id, t, pfad), &kopf)?;
                    // right after an activation the server answers with a
                    // success status and a JSON body ("FILE_HAS_NOT_BEEN_
                    // GENERATED_YET") instead of the image
                    if st >= 400 || !ist_bild(&roh) {
                        let a = Antwort { status: st, text: String::from_utf8_lossy(&roh).into_owned(), ort: None };
                        return Err(fehler(&a));
                    }
                    crate::ablage::schreiben_roh(&datei, &roh).map_err(|e| e.to_string())?;
                }
                aus[art] = json!(datei.to_string_lossy());
            }
            let tag = reise["date"].as_str().unwrap_or("").to_string();
            let mut legs: Vec<Value> = vec![];
            for f in k.fahrten.lock().unwrap().as_array().cloned().unwrap_or_default() {
                for x in f["legs"].as_array().cloned().unwrap_or_default() {
                    if x["checkedIn"].as_bool() == Some(true) && x["date"].as_str() == Some(tag.as_str()) {
                        legs.push(x);
                    }
                }
            }
            legs.sort_by_key(|x| x["dep"].to_string());
            aus["legs"] = json!(legs);
            Ok(aus)
        }
        // ---- My Trip: journeys added to the pass, check-in per train
        "trips" => {
            Ok(json!({"trips": k.fahrten.lock().unwrap().clone()}))
        }
        "trip_add" => {
            let f = fahrt_aus_verbindung(&w["connection"])?;
            let mut alle = k.fahrten.lock().unwrap();
            let l = alle.as_array_mut().ok_or("trips.json kaputt")?;
            l.push(f.clone());
            l.sort_by(|a, b| (a["date"].as_str(), a["dep"].to_string()).cmp(&(b["date"].as_str(), b["dep"].to_string())));
            let kopie = alle.clone();
            k.fahrten_speichern(&kopie);
            Ok(json!({"trip": f, "trips": kopie}))
        }
        "trip_remove" => {
            let id = s(w, "id")?;
            let mut alle = k.fahrten.lock().unwrap();
            if let Some(l) = alle.as_array_mut() {
                l.retain(|f| f["id"].as_str() != Some(id));
            }
            let kopie = alle.clone();
            k.fahrten_speichern(&kopie);
            Ok(json!({"trips": kopie}))
        }
        // only on the phone: the official app shows the checked-in trains of
        // the day on the ticket; the barcode does not depend on them
        "checkin" => {
            let id = s(w, "tripId")?;
            let leg = s(w, "legId")?;
            let an = w["on"].as_bool().unwrap_or(true);
            let mut alle = k.fahrten.lock().unwrap();
            let mut gefunden = false;
            if let Some(l) = alle.as_array_mut() {
                for f in l.iter_mut().filter(|f| f["id"].as_str() == Some(id)) {
                    if let Some(legs) = f["legs"].as_array_mut() {
                        for x in legs.iter_mut().filter(|x| x["id"].as_str() == Some(leg)) {
                            x["checkedIn"] = json!(an);
                            gefunden = true;
                        }
                    }
                }
            }
            if !gefunden {
                return Err(crate::sprache::t("Unbekannte Fahrt", "Unknown trip"));
            }
            let kopie = alle.clone();
            k.fahrten_speichern(&kopie);
            Ok(json!({"trips": kopie}))
        }
        _ => Err(format!("Unbekannter Befehl {}", befehl)),
    }
}
