// Firestore rules, tested on the local emulator (project "demo-cnv": never the real data).
// Run with: npm test (inside the firebase folder; needs Java for the emulator).
import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import { assertFails, assertSucceeds, initializeTestEnvironment } from "@firebase/rules-unit-testing";
import { collection, deleteDoc, deleteField, doc, getDoc, getDocs, serverTimestamp, setDoc, updateDoc } from "firebase/firestore";

let env;

before(async () => {
    env = await initializeTestEnvironment({
        projectId: "demo-cnv",
        firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
    });
});
after(() => env.cleanup());

// Anyone with a verified e-mail is in: there is no list of invited people any more
beforeEach(async () => {
    await env.clearFirestore();
});

/** A signed-in account: its e-mail is "<uid>@example.com", verified unless said otherwise. */
const as = (uid, email = `${uid}@example.com`, verified = true) =>
    env.authenticatedContext(uid, { email, email_verified: verified }).firestore();
const anonymous = () => env.unauthenticatedContext().firestore();
const VOTES = {
    votes: { 12: "V", 40: "S" },
    seen: { 40: { date: "2026-11-08", cinema: "garden" } },
    exported: {},
    diary: {},
    updated: new Date(),
};

/** A document written with the console or by GitHub (they skip the rules). */
async function seed(path, data) {
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), path), data));
}

test("ognuno legge e scrive i suoi voti", async () => {
    for (const uid of ["capo", "amico"]) {
        const db = as(uid);
        await assertSucceeds(setDoc(doc(db, `utenti/${uid}`), VOTES));
        await assertSucceeds(getDoc(doc(db, `utenti/${uid}`)));
        await assertSucceeds(updateDoc(doc(db, `utenti/${uid}`), { "votes.99": "?" }));
        await assertSucceeds(deleteDoc(doc(db, `utenti/${uid}`)));
    }
});

test("l'app scrive voto per voto, con l'ora del server", async () => {
    const db = as("amico");
    const ref = doc(db, "utenti/amico");
    await assertSucceeds(setDoc(ref, { votes: { 12: "V" }, updated: serverTimestamp() }, { merge: true }));
    await assertSucceeds(setDoc(ref, { votes: { 12: deleteField(), 40: "S" }, seen: { 40: { date: "2026-11-14", cinema: null } }, updated: serverTimestamp() }, { merge: true }));
    const saved = (await getDoc(ref)).data();
    if (JSON.stringify(saved.votes) !== '{"40":"S"}') throw new Error(`voti sbagliati: ${JSON.stringify(saved.votes)}`);
});

test("nessuno vede o cambia i voti di un altro", async () => {
    await seed("utenti/amico", VOTES);
    await seed("utenti/capo", VOTES);
    await assertFails(getDoc(doc(as("capo"), "utenti/amico")));
    await assertFails(setDoc(doc(as("capo"), "utenti/amico"), VOTES));
    await assertFails(getDoc(doc(as("amico"), "utenti/capo")));
    await assertFails(deleteDoc(doc(as("amico"), "utenti/capo")));
});

test("chiunque con l'email verificata entra, ma solo nei suoi dati", async () => {
    const db = as("sconosciuto", "sconosciuto@altrove.it");
    await assertSucceeds(setDoc(doc(db, "utenti/sconosciuto"), VOTES));
    await assertSucceeds(getDoc(doc(db, "utenti/sconosciuto")));
    await assertFails(getDoc(doc(anonymous(), "utenti/amico")));
    await assertFails(setDoc(doc(anonymous(), "utenti/amico"), VOTES));
});

test("un'email non verificata non basta", async () => {
    await assertFails(getDoc(doc(as("amico", "amico@example.com", false), "utenti/amico")));
    await assertFails(setDoc(doc(as("amico", "amico@example.com", false), "utenti/amico"), VOTES));
});

test("la vecchia lista degli ammessi è chiusa a tutti", async () => {
    await seed("config/ammessi", { admin: "capo", email: ["amico@example.com"] });
    await assertFails(getDoc(doc(as("capo"), "config/ammessi")));
    await assertFails(updateDoc(doc(as("capo"), "config/ammessi"), { email: [] }));
    await assertFails(setDoc(doc(as("amico"), "config/qualcosa"), { a: 1 }));
});

test("i voti devono avere la forma della copia", async () => {
    const db = as("amico");
    await assertFails(setDoc(doc(db, "utenti/amico"), { ...VOTES, altro: 1 }));
    await assertFails(setDoc(doc(db, "utenti/amico"), { ...VOTES, votes: "V" }));
    await assertFails(setDoc(doc(db, "utenti/amico"), { ...VOTES, updated: "ieri" }));
    await assertSucceeds(setDoc(doc(db, "utenti/amico"), { votes: {} }));
});

test("ognuno registra i suoi telefoni e sceglie le notifiche", async () => {
    const db = as("amico");
    const phone = doc(db, "utenti/amico/telefoni/installazione-123");
    await assertSucceeds(setDoc(phone, { token: "fcm-token", updated: serverTimestamp() }));
    await assertSucceeds(updateDoc(phone, { localReleases: { "42": "2026-12-19" } }));
    await assertSucceeds(updateDoc(phone, { localReleases: {} }));
    await assertFails(updateDoc(phone, { localReleases: true }));
    await assertSucceeds(updateDoc(phone, { lang: "en" }));
    await assertFails(updateDoc(phone, { lang: "inglese" }));
    await assertFails(updateDoc(phone, { lang: 1 }));
    await assertSucceeds(getDoc(phone));
    await assertSucceeds(deleteDoc(phone));
    await assertSucceeds(setDoc(doc(db, "utenti/amico"), { notify: "v" }, { merge: true }));
    await assertFails(setDoc(doc(db, "utenti/amico"), { notify: "sempre" }, { merge: true }));
    await assertFails(setDoc(phone, { token: "" }));
    await assertFails(setDoc(phone, { token: "x", altro: 1 }));
    await assertFails(setDoc(doc(db, "utenti/amico/telefoni/a b"), { token: "x" }));
});

test("nessuno vede i telefoni di un altro; senza email verificata non se ne registrano", async () => {
    await seed("utenti/amico/telefoni/installazione-123", { token: "fcm-token" });
    await assertFails(getDoc(doc(as("capo"), "utenti/amico/telefoni/installazione-123")));
    await assertFails(setDoc(doc(as("capo"), "utenti/amico/telefoni/installazione-999"), { token: "mio" }));
    await assertFails(setDoc(doc(as("nuovo", "nuovo@example.com", false), "utenti/nuovo/telefoni/installazione-123"), { token: "x" }));
});

test("le altre raccolte sono chiuse a tutti", async () => {
    await assertFails(setDoc(doc(as("capo"), "altro/x"), { a: 1 }));
    await assertFails(getDoc(doc(as("capo"), "config/altro")));
    await assertFails(setDoc(doc(as("capo"), "utenti/capo/sotto/x"), { a: 1 }));
    await assertFails(setDoc(doc(as("capo"), "utenti/capo/telefoni/abcdefgh/altro/x"), { a: 1 }));
});

test("i voti possono essere solo V, ? o ✓", async () => {
    const db = as("amico");
    const ref = doc(db, "utenti/amico");
    await assertSucceeds(setDoc(ref, { votes: { 1: "V", 2: "?", 3: "S" }, updated: serverTimestamp() }));
    await assertSucceeds(setDoc(ref, { votes: {}, updated: serverTimestamp() }));
    await assertSucceeds(setDoc(ref, { updated: serverTimestamp() })); // no votes at all
    await assertFails(setDoc(ref, { votes: { 1: "X" }, updated: serverTimestamp() })); // the old "non mi interessa"
    await assertFails(setDoc(ref, { votes: { 1: "V", 2: "voglio" }, updated: serverTimestamp() }));
    await assertFails(setDoc(ref, { votes: { 1: 5 }, updated: serverTimestamp() }));
    // the app writes entry by entry, merging: the result is what counts
    await assertSucceeds(setDoc(ref, { votes: { 7: "V" } }, { merge: true }));
    await assertFails(setDoc(ref, { votes: { 8: "Q" } }, { merge: true }));
});

test("l'avviso degli ultimi giorni è solo sì o no", async () => {
    const ref = doc(as("amico"), "utenti/amico");
    await assertSucceeds(setDoc(ref, { votes: { 12: "V" }, notify: "off" }));
    await assertSucceeds(setDoc(ref, { lastDays: true }, { merge: true }));
    await assertSucceeds(setDoc(ref, { lastDays: false }, { merge: true }));
    await assertFails(setDoc(ref, { lastDays: "sì" }, { merge: true }));
    await assertFails(setDoc(ref, { lastDays: 1 }, { merge: true }));
    await assertFails(setDoc(doc(as("capo"), "utenti/amico"), { lastDays: true }, { merge: true })); // not someone else's
});

test("i cinema non seguiti sono un elenco, e non toccano il resto", async () => {
    const ref = doc(as("amico"), "utenti/amico");
    await assertSucceeds(setDoc(ref, { hiddenCinemas: ["garden"] }, { merge: true })); // before any vote
    await assertSucceeds(setDoc(ref, { votes: { 12: "V" }, updated: serverTimestamp() }, { merge: true }));
    await assertSucceeds(setDoc(ref, { hiddenCinemas: [] }, { merge: true })); // all followed again
    const saved = (await getDoc(ref)).data();
    if (saved.votes["12"] !== "V" || saved.hiddenCinemas.length !== 0) throw new Error(JSON.stringify(saved));
    await assertFails(setDoc(ref, { hiddenCinemas: "garden" }, { merge: true }));
    await assertFails(setDoc(ref, { hiddenCinemas: { garden: true } }, { merge: true }));
    await assertFails(setDoc(ref, { hiddenCinemas: Array(101).fill("x") }, { merge: true }));
    await assertFails(setDoc(doc(as("capo"), "utenti/amico"), { hiddenCinemas: [] }, { merge: true })); // not someone else's
});

const ASKED = () => ({ name: "Cinema Santa Chiara", town: "Rende", url: "https://www.santachiara.example/film", created: serverTimestamp() });

test("ognuno chiede i suoi cinema, li rilegge e li ritira", async () => {
    const db = as("amico");
    await assertSucceeds(setDoc(doc(db, "utenti/amico/richieste/1"), ASKED()));
    const { url, ...noLink } = ASKED();
    await assertSucceeds(setDoc(doc(db, "utenti/amico/richieste/10"), noLink));
    const mine = await assertSucceeds(getDocs(collection(db, "utenti/amico/richieste")));
    if (mine.size !== 2) throw new Error(`richieste: ${mine.size}`);
    await assertSucceeds(deleteDoc(doc(db, "utenti/amico/richieste/1")));
    await assertSucceeds(setDoc(doc(db, "utenti/amico/richieste/1"), ASKED())); // the place is free again
});

test("nessuno vede, scrive o ritira le richieste di un altro", async () => {
    await seed("utenti/amico/richieste/1", { name: "Moderno", town: "Paola", created: new Date() });
    for (const db of [as("capo"), anonymous(), as("amico", "amico@example.com", false)]) {
        await assertFails(getDoc(doc(db, "utenti/amico/richieste/1")));
        await assertFails(getDocs(collection(db, "utenti/amico/richieste")));
        await assertFails(setDoc(doc(db, "utenti/amico/richieste/2"), ASKED()));
        await assertFails(deleteDoc(doc(db, "utenti/amico/richieste/1")));
    }
});

test("al massimo dieci richieste, e una mandata non si cambia", async () => {
    const db = as("amico");
    for (const bad of ["0", "11", "01", "a", "1a", "100"]) {
        await assertFails(setDoc(doc(db, `utenti/amico/richieste/${bad}`), ASKED()));
    }
    await assertSucceeds(setDoc(doc(db, "utenti/amico/richieste/1"), ASKED()));
    await assertFails(setDoc(doc(db, "utenti/amico/richieste/1"), { ...ASKED(), name: "Altro" }));
    await assertFails(updateDoc(doc(db, "utenti/amico/richieste/1"), { town: "Paola" }));
});

test("una richiesta ha testi corti e un link https", async () => {
    const ref = doc(as("amico"), "utenti/amico/richieste/1");
    const bad = [
        { name: "" }, { name: "  " }, { name: "x".repeat(81) }, { name: 5 }, { name: "a\u001b[2Jb" }, { name: "a\nb" },
        { town: "" }, { town: "x".repeat(61) }, { town: " Rende" }, { town: null },
        { url: "" }, { url: "http://a.it" }, { url: "javascript:alert(1)" }, { url: "https://" }, { url: "https://noto.it@altro.it" }, { url: "https://a/b.it" }, { url: "https://a b.it" },
        { url: "https://a.it/\n" }, { url: `https://a.it/${"x".repeat(300)}` }, { url: 1 },
        { created: new Date(0) }, { created: "oggi" }, { altro: 1 },
    ];
    for (const change of bad) await assertFails(setDoc(ref, { ...ASKED(), ...change }));
    for (const gone of ["name", "town", "created"]) {
        const some = ASKED();
        delete some[gone];
        await assertFails(setDoc(ref, some));
    }
    await assertSucceeds(setDoc(ref, { ...ASKED(), name: "Così è, l'Odeon n° 2", town: "Città" }));
    await assertSucceeds(setDoc(doc(as("amico"), "utenti/amico/richieste/2"), { ...ASKED(), url: "https://a.it?x=1@2#b" }));
});
