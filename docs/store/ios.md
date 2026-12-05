# CNV su iPhone: cosa manca

La cartella `mobile/ios/` c'è già (creata il 5 dicembre 2026 con `flutter create --platforms=ios`):
- identificativo dell'app: `it.stardustxyz.cnv` (lo stesso di Android);
- nome sotto l'icona: **CNV**;
- iOS minimo: **15** (lo chiede Firebase);
- notifiche in background già attivate in `Info.plist`;
- `ITSAppUsesNonExemptEncryption = false`: CNV usa solo HTTPS, così App Store Connect non chiede
  documenti sulla crittografia a ogni versione.

Da Windows non si può compilare per iPhone. Serve **un Mac** (anche in prestito, con Xcode) oppure
**Codemagic** (compila nel cloud, ha un piano gratuito), e un **account Apple Developer** (99 $ all'anno).

## 1. Account Apple

1. Iscriviti all'Apple Developer Program.
2. In "Certificates, Identifiers & Profiles" crea l'App ID `it.stardustxyz.cnv` con le capacità
   **Push Notifications** e **Sign in with Apple** (vedi il punto 5).
3. In "Keys" crea una chiave **APNs** (file `.p8`). Scaricala una volta sola e mettila in
   `cnv-chiavi/` (mai nel repository). Annota Key ID e Team ID.

## 2. Firebase

1. Console Firebase → progetto di CNV → Aggiungi app → **iOS**, bundle ID `it.stardustxyz.cnv`.
2. Scarica `GoogleService-Info.plist` e mettilo in `mobile/ios/Runner/` (è già escluso da git).
   Con Xcode trascinalo dentro il gruppo Runner, spuntando "Copy items" e il target Runner:
   se è solo nella cartella, l'app non lo trova.
3. Impostazioni progetto → Cloud Messaging → app iOS → carica la chiave APNs `.p8` con Key ID e Team ID.
4. Apri `GoogleService-Info.plist`, copia il valore di `REVERSED_CLIENT_ID` e mettilo in
   `mobile/ios/Runner/Info.plist` al posto di `REVERSED_CLIENT_ID_DA_INSERIRE`. Serve a "Entra con Google".

## 3. Prima compilazione (sul Mac)

```
cd mobile
flutter pub get
cd ios && pod install && cd ..
```

- Nel `Podfile` creato da `pod install` togli il `#` davanti a `platform :ios` e scrivi `'15.0'`.
- In Xcode (`ios/Runner.xcworkspace`) → Runner → Signing & Capabilities: scegli il tuo Team e aggiungi
  **Push Notifications** e **Background Modes → Remote notifications**.
- Prova su un iPhone vero: le notifiche non arrivano sul simulatore.

Con Codemagic: collega il repository, scegli "Flutter App", carica la chiave APNs e il
`GoogleService-Info.plist` come file segreti, e fai fare la firma automatica con l'account Apple.

## 4. App Store Connect

- Crea l'app con il bundle ID `it.stardustxyz.cnv`.
- Privacy Policy URL e etichette della privacy: vedi `sicurezza-dati.md`.
- Account di prova per la revisione: vedi `sicurezza-dati.md`.
- Prima prova con **TestFlight** (fino a 100 tester interni senza revisione).

## 5. Da fare nel codice prima di inviare ad Apple

- **Accedi con Apple**: Apple lo chiede quando un'app offre l'accesso con Google (regola 4.8).
  Va aggiunto come terzo modo per entrare (pacchetto `sign_in_with_apple` + provider Apple in Firebase).
  Segnato tra le cose da fare dopo.
- L'aggiornamento dell'APK da GitHub non deve comparire su iPhone (su iOS si aggiorna solo dall'App Store).
  Anche questo è nel punto 2, segnato per dopo.
