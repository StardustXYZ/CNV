# Store: privacy, sicurezza dei dati, account di prova

Risposte pronte da copiare nelle console di Google Play e App Store Connect.
Le ho ricavate dal codice di CNV v1.2.0+47 (dicembre 2026): Firebase Auth, Firestore, Firebase
Cloud Messaging, Google Sign-In, mappa di OpenStreetMap, posizione approssimativa. Niente Analytics, niente Crashlytics, niente pubblicità.
Se aggiungi una di queste cose, le risposte cambiano.

## Prima di tutto

1. Nome ed email di contatto sono già in `mobile/web/privacy.html` e `mobile/web/elimina-account.html`
   (28 dicembre 2026), anche in inglese (`privacy-en.html`, `elimina-account-en.html`). Il nome deve essere lo stesso dell'account Google Play.
2. L'AAB si crea con `flutter build appbundle --release --dart-define=CNV_STORE=true`: senza, la build si ferma.
   Dopo il prossimo giro notturno le pagine sono online:
   - Privacy: `https://stardustxyz.github.io/CNV/privacy.html`
   - Eliminazione account: `https://stardustxyz.github.io/CNV/elimina-account.html`
3. Usa questi due indirizzi nelle console (Play: "Norme sulla privacy" e "Eliminazione dell'account";
   Apple: "Privacy Policy URL").

## Google Play: modulo "Sicurezza dei dati"

**Domande generali**

| Domanda | Risposta |
|---|---|
| L'app raccoglie o condivide dati utente dei tipi richiesti? | Sì |
| Tutti i dati raccolti sono criptati in transito? | Sì (Firebase usa sempre HTTPS) |
| Fornisci un modo per chiedere l'eliminazione dei dati? | Sì: nell'app e con la pagina web `elimina-account.html` |
| Condividi dati con terze parti? | No. Google (Firebase) e GitHub lavorano per conto tuo: per Google sono "fornitori di servizi", non condivisione |

**Tipi di dati raccolti** (tutti: *raccolti*, *non condivisi*, *non trattati in modo temporaneo*, **facoltativi**, perché l'app funziona anche senza account)

| Categoria → tipo | Cosa è in CNV | Scopo |
|---|---|---|
| Informazioni personali → Indirizzo email | email dell'account | Gestione dell'account, Funzionalità dell'app |
| Informazioni personali → Nome | nome, solo se entri con Google | Gestione dell'account |
| Informazioni personali → ID utente | l'ID dell'account Firebase | Gestione dell'account, Funzionalità dell'app |
| Attività nelle app → Altri contenuti generati dagli utenti | voti, film visti con giorno e cinema, cosa hai portato su Letterboxd, cinema chiesti con "Manca un cinema?" (nome, paese, link) | Funzionalità dell'app |
| ID dispositivo o altri ID → ID dispositivo o altri ID | il codice del telefono per le notifiche (token FCM), con la lingua del telefono | Funzionalità dell'app (notifiche) |

**Non** spuntare: posizione, contatti, foto, file, cronologia di navigazione, diagnostica, dati
finanziari, salute.

Nota: la scelta delle notifiche ("tutti i film", "solo i V", "ultimi giorni"), come quella dei cinema seguiti, è un'impostazione
dell'account: rientra nei contenuti dell'utente, non serve un tipo a parte. Lo stesso per i codici dei film e le date
degli avvisi programmati (`localReleases`), salvati accanto al codice del telefono.

Nota: GitHub (dati e sito), TMDB (locandine) e OpenStreetMap (mappa) vedono l'indirizzo IP, come ogni sito. È scritto
nella privacy. CNV non lo legge, non lo salva e non ne ricava la posizione. Al momento dell'invio rileggi nella console
la definizione di "Posizione approssimativa", che parla anche di posizione ricavata dall'IP.

Nota: il backup di Android copia voti e scelte nell'account Google dell'utente. Il codice del telefono ne resta fuori.

**Posizione: perché non si spunta.** L'app chiede solo il permesso approssimativo (`ACCESS_COARSE_LOCATION`),
legge la posizione dopo il tocco su "Usa la mia posizione" o, per chi sceglie l'ordine per distanza, quando si apre "I miei cinema", e la usa sul telefono per ordinare i cinema. Non la
salva e non la manda a nessuno, e per Google un dato che resta sul dispositivo non è "raccolto". La mappa inquadra
sempre i cinema, mai l'utente: i server di OpenStreetMap vedono l'indirizzo IP e la zona di mappa guardata.
Se un giorno la posizione uscisse dal telefono, questa risposta va cambiata. Le definizioni vanno ricontrollate
nella console al momento dell'invio.

## Apple: etichette della privacy (App Store Connect → Privacy dell'app)

- **Dati usati per tracciarti:** nessuno.
- **Dati collegati alla tua identità** (tutti con scopo *Funzionalità dell'app*):
  - Informazioni di contatto → Indirizzo email; Nome
  - Identificatori → ID utente; ID dispositivo (il token delle notifiche: dichiararlo è la scelta prudente)
  - Contenuti dell'utente → Altri contenuti dell'utente (voti, film visti e cinema chiesti)
- **Dati non collegati alla tua identità:** nessuno.

Risposta alla domanda "Usate i dati per tracciare?": No. Niente IDFA, quindi niente richiesta
App Tracking Transparency.

## Account di prova per i revisori

Apple (sempre) e Google (se l'accesso è limitato) vogliono un account per provare le parti con login.

1. Crea un account email/password **dall'app**, con un indirizzo che controlli. Con Gmail puoi usare
   un alias: `tuonome+cnvdemo@gmail.com` arriva nella tua stessa casella.
2. Apri il link di verifica arrivato per email (senza verifica Firestore non salva i voti).
3. Segna qualche voto, così il revisore vede l'app "piena".
4. Scrivi email e password **solo** nelle console:
   - Play Console → Contenuti dell'app → Accesso alle app
   - App Store Connect → la versione → Informazioni per la revisione → Accesso
5. Non scriverle nel repository né nella scheda del Second Brain. Non eliminare quell'account.

## Limiti del piano gratuito di Firebase (Spark)

Valori della pagina prezzi di Firebase al dicembre 2026: ricontrollali su
`https://firebase.google.com/pricing` prima di aprire l'app a tutti.

| Servizio | Limite gratuito | Cosa usa CNV |
|---|---|---|
| Firestore: letture | 50.000 al giorno | ogni apertura legge i voti dell'account; ogni notte il programma legge ogni account e i suoi telefoni |
| Firestore: scritture | 20.000 al giorno | una a ogni voto |
| Firestore: cancellazioni | 20.000 al giorno | eliminazione account e pulizia notturna |
| Firestore: spazio | 1 GiB | pochi KB per account |
| Authentication (email e Google) | gratis | invio delle email di verifica con un limite giornaliero: vedi la pagina prezzi |
| Cloud Messaging (notifiche) | gratis | una notifica per telefono a notte, al massimo |

Stima: con 500 account attivi CNV usa circa 2-5 mila letture al giorno, lontano dal limite.
Se un giorno si supera, Firestore smette di rispondere fino a mezzanotte (ora del Pacifico):
non si paga niente, perché il piano Spark non ha una carta collegata.
