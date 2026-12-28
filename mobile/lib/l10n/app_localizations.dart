import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('it'),
  ];

  /// No description provided for @onThisBrowser.
  ///
  /// In it, this message translates to:
  /// **'in questo browser'**
  String get onThisBrowser;

  /// No description provided for @onThisPhone.
  ///
  /// In it, this message translates to:
  /// **'su questo telefono'**
  String get onThisPhone;

  /// No description provided for @inBrowser.
  ///
  /// In it, this message translates to:
  /// **'nel browser'**
  String get inBrowser;

  /// No description provided for @onPhone.
  ///
  /// In it, this message translates to:
  /// **'sul telefono'**
  String get onPhone;

  /// No description provided for @deleteStoppedSignedOut.
  ///
  /// In it, this message translates to:
  /// **'Mi sono fermato: nel frattempo sei uscito dall’account. Per eliminarlo rientra e riprova.'**
  String get deleteStoppedSignedOut;

  /// No description provided for @deleteStoppedOther.
  ///
  /// In it, this message translates to:
  /// **'Mi sono fermato: nel frattempo è entrato un altro account. Per eliminare quello di prima rientra e riprova.'**
  String get deleteStoppedOther;

  /// No description provided for @reauthNeeded.
  ///
  /// In it, this message translates to:
  /// **'Per sicurezza conferma di nuovo chi sei.'**
  String get reauthNeeded;

  /// No description provided for @signInUnavailable.
  ///
  /// In it, this message translates to:
  /// **'L\'accesso non è disponibile in questa versione.'**
  String get signInUnavailable;

  /// No description provided for @googleNoPermission.
  ///
  /// In it, this message translates to:
  /// **'Google non ha dato il permesso di accesso. Riprova.'**
  String get googleNoPermission;

  /// No description provided for @googleFailed.
  ///
  /// In it, this message translates to:
  /// **'Accesso con Google non riuscito ({code}). Riprova.'**
  String googleFailed(Object code);

  /// No description provided for @phoneReleasesFailed.
  ///
  /// In it, this message translates to:
  /// **'Il telefono non ha potuto registrare le uscite locali.'**
  String get phoneReleasesFailed;

  /// No description provided for @deleteCancelled.
  ///
  /// In it, this message translates to:
  /// **'Conferma annullata: l’account non è stato eliminato.'**
  String get deleteCancelled;

  /// No description provided for @dataNotDeleted.
  ///
  /// In it, this message translates to:
  /// **'Dati non cancellati ({code}). Controlla la connessione e riprova.'**
  String dataNotDeleted(Object code);

  /// No description provided for @errInvalidEmail.
  ///
  /// In it, this message translates to:
  /// **'L’indirizzo email non è valido.'**
  String get errInvalidEmail;

  /// No description provided for @errUserDisabled.
  ///
  /// In it, this message translates to:
  /// **'Questo account è stato disattivato.'**
  String get errUserDisabled;

  /// No description provided for @errWrongPassword.
  ///
  /// In it, this message translates to:
  /// **'Email o password sbagliate.'**
  String get errWrongPassword;

  /// No description provided for @errEmailInUse.
  ///
  /// In it, this message translates to:
  /// **'Esiste già un account con questa email: accedi, o recupera la password.'**
  String get errEmailInUse;

  /// No description provided for @errWeakPassword.
  ///
  /// In it, this message translates to:
  /// **'La password è troppo debole: usane una di almeno 6 caratteri.'**
  String get errWeakPassword;

  /// No description provided for @errTooMany.
  ///
  /// In it, this message translates to:
  /// **'Troppi tentativi: aspetta qualche minuto e riprova.'**
  String get errTooMany;

  /// No description provided for @errOffline.
  ///
  /// In it, this message translates to:
  /// **'Senza connessione: riprova quando sei online.'**
  String get errOffline;

  /// No description provided for @errOtherProvider.
  ///
  /// In it, this message translates to:
  /// **'Questa email ha già un account con un altro modo di accesso: usa quello.'**
  String get errOtherProvider;

  /// No description provided for @errPopupBlocked.
  ///
  /// In it, this message translates to:
  /// **'Il browser ha bloccato la finestra di Google: permetti le finestre di questo sito e riprova.'**
  String get errPopupBlocked;

  /// No description provided for @errDomain.
  ///
  /// In it, this message translates to:
  /// **'Questo indirizzo non è autorizzato per l’accesso: va aggiunto nella console di Firebase.'**
  String get errDomain;

  /// No description provided for @errSignIn.
  ///
  /// In it, this message translates to:
  /// **'Accesso non riuscito ({code}).'**
  String errSignIn(Object code);

  /// No description provided for @requestsChanged.
  ///
  /// In it, this message translates to:
  /// **'Riprova: l’elenco delle richieste era cambiato.'**
  String get requestsChanged;

  /// No description provided for @notGiven.
  ///
  /// In it, this message translates to:
  /// **'Non indicato'**
  String get notGiven;

  /// No description provided for @genreUnknown.
  ///
  /// In it, this message translates to:
  /// **'Non noto'**
  String get genreUnknown;

  /// No description provided for @updateCheckFailed.
  ///
  /// In it, this message translates to:
  /// **'Non riesco a controllare se ci sono versioni nuove.'**
  String get updateCheckFailed;

  /// No description provided for @lessThanKm.
  ///
  /// In it, this message translates to:
  /// **'meno di 1 km'**
  String get lessThanKm;

  /// No description provided for @notifyNotOnHere.
  ///
  /// In it, this message translates to:
  /// **'Su questo telefono le notifiche non sono ancora attive: scegli di nuovo quali vuoi.'**
  String get notifyNotOnHere;

  /// No description provided for @notifyCantTurnOn.
  ///
  /// In it, this message translates to:
  /// **'Non riesco ad attivare le notifiche. Controlla la connessione e riprova.'**
  String get notifyCantTurnOn;

  /// No description provided for @notifyNoToken.
  ///
  /// In it, this message translates to:
  /// **'Il telefono non ha dato il codice per le notifiche.'**
  String get notifyNoToken;

  /// No description provided for @notifyNoPermission.
  ///
  /// In it, this message translates to:
  /// **'Android non ha dato il permesso: attiva le notifiche di CNV dalle impostazioni del telefono, poi riprova.'**
  String get notifyNoPermission;

  /// No description provided for @choiceNotSavedOnline.
  ///
  /// In it, this message translates to:
  /// **'Non riesco a salvare la scelta. Controlla la connessione e riprova.'**
  String get choiceNotSavedOnline;

  /// No description provided for @notifyAll.
  ///
  /// In it, this message translates to:
  /// **'Tutti i film nuovi'**
  String get notifyAll;

  /// No description provided for @notifyMine.
  ///
  /// In it, this message translates to:
  /// **'Solo i miei {V}'**
  String notifyMine(Object V);

  /// No description provided for @notifyNone.
  ///
  /// In it, this message translates to:
  /// **'Nessuna'**
  String get notifyNone;

  /// No description provided for @outTodayOne.
  ///
  /// In it, this message translates to:
  /// **'🎬 Esce oggi: {title}'**
  String outTodayOne(Object title);

  /// No description provided for @outTodayMany.
  ///
  /// In it, this message translates to:
  /// **'🎬 Escono oggi {n} film'**
  String outTodayMany(Object n);

  /// No description provided for @voteWant.
  ///
  /// In it, this message translates to:
  /// **'Voglio vederlo'**
  String get voteWant;

  /// No description provided for @voteMaybe.
  ///
  /// In it, this message translates to:
  /// **'Indeciso'**
  String get voteMaybe;

  /// No description provided for @voteSeen.
  ///
  /// In it, this message translates to:
  /// **'Visto'**
  String get voteSeen;

  /// No description provided for @notVotesCopy.
  ///
  /// In it, this message translates to:
  /// **'Il file non è una copia dei voti.'**
  String get notVotesCopy;

  /// No description provided for @accountNoAnswer.
  ///
  /// In it, this message translates to:
  /// **'L’account non risponde: esci, rientra e riprova.'**
  String get accountNoAnswer;

  /// No description provided for @cantSetAside.
  ///
  /// In it, this message translates to:
  /// **'Non riesco a mettere da parte i voti dell’altro account. Libera un po’ di spazio e riprova.'**
  String get cantSetAside;

  /// No description provided for @cantReachAccount.
  ///
  /// In it, this message translates to:
  /// **'Non riesco a raggiungere l’account. Controlla la connessione e riprova.'**
  String get cantReachAccount;

  /// No description provided for @changesNotSent.
  ///
  /// In it, this message translates to:
  /// **'Le ultime modifiche non sono arrivate all’account.'**
  String get changesNotSent;

  /// No description provided for @partBeforeSix.
  ///
  /// In it, this message translates to:
  /// **'Prima delle 18'**
  String get partBeforeSix;

  /// No description provided for @partSixToNine.
  ///
  /// In it, this message translates to:
  /// **'Dalle 18 alle 21'**
  String get partSixToNine;

  /// No description provided for @partAfterNine.
  ///
  /// In it, this message translates to:
  /// **'Dalle 21 in poi'**
  String get partAfterNine;

  /// No description provided for @tabNow.
  ///
  /// In it, this message translates to:
  /// **'In sala'**
  String get tabNow;

  /// No description provided for @tabSoon.
  ///
  /// In it, this message translates to:
  /// **'In uscita'**
  String get tabSoon;

  /// No description provided for @tabWatchlist.
  ///
  /// In it, this message translates to:
  /// **'Watchlist'**
  String get tabWatchlist;

  /// No description provided for @tabSeen.
  ///
  /// In it, this message translates to:
  /// **'Visti'**
  String get tabSeen;

  /// No description provided for @tabProfile.
  ///
  /// In it, this message translates to:
  /// **'Profilo'**
  String get tabProfile;

  /// No description provided for @loadingShowtimes.
  ///
  /// In it, this message translates to:
  /// **'Scarico gli orari dei cinema'**
  String get loadingShowtimes;

  /// No description provided for @refreshData.
  ///
  /// In it, this message translates to:
  /// **'Aggiorna i dati'**
  String get refreshData;

  /// No description provided for @loadingData.
  ///
  /// In it, this message translates to:
  /// **'Scarico i dati…'**
  String get loadingData;

  /// No description provided for @noData.
  ///
  /// In it, this message translates to:
  /// **'Nessun dato'**
  String get noData;

  /// No description provided for @dataUpdated.
  ///
  /// In it, this message translates to:
  /// **'Dati aggiornati il {day}/{month} alle {h}:{m}'**
  String dataUpdated(Object day, Object month, Object h, Object m);

  /// No description provided for @offlineCopy.
  ///
  /// In it, this message translates to:
  /// **'Senza connessione · copia del {day}/{month}'**
  String offlineCopy(Object day, Object month);

  /// No description provided for @dataYesterday.
  ///
  /// In it, this message translates to:
  /// **'Dati di ieri · ↻'**
  String get dataYesterday;

  /// No description provided for @dataDaysAgo.
  ///
  /// In it, this message translates to:
  /// **'Dati di {days} giorni fa · ↻'**
  String dataDaysAgo(Object days);

  /// No description provided for @noDataTitle.
  ///
  /// In it, this message translates to:
  /// **'NESSUN DATO'**
  String get noDataTitle;

  /// No description provided for @noDataText.
  ///
  /// In it, this message translates to:
  /// **'Non riesco a scaricare i dati.\nControlla la connessione e riprova.'**
  String get noDataText;

  /// No description provided for @retrying.
  ///
  /// In it, this message translates to:
  /// **'Riprovo…'**
  String get retrying;

  /// No description provided for @retry.
  ///
  /// In it, this message translates to:
  /// **'Riprova'**
  String get retry;

  /// No description provided for @votesNotSaved.
  ///
  /// In it, this message translates to:
  /// **'Voti non salvati {where}\nLibera un po’ di spazio, poi cambia di nuovo un voto.'**
  String votesNotSaved(Object where);

  /// No description provided for @onTheMap.
  ///
  /// In it, this message translates to:
  /// **'{n}, {name} sulla mappa'**
  String onTheMap(Object n, Object name);

  /// No description provided for @yourPosition.
  ///
  /// In it, this message translates to:
  /// **'La tua posizione'**
  String get yourPosition;

  /// No description provided for @outToday.
  ///
  /// In it, this message translates to:
  /// **'Esce oggi'**
  String get outToday;

  /// No description provided for @checkConnection.
  ///
  /// In it, this message translates to:
  /// **'{what} Controlla la connessione e riprova.'**
  String checkConnection(Object what);

  /// No description provided for @requestNeedsName.
  ///
  /// In it, this message translates to:
  /// **'Scrivi il nome del cinema.'**
  String get requestNeedsName;

  /// No description provided for @requestNeedsTown.
  ///
  /// In it, this message translates to:
  /// **'Scrivi in che paese si trova.'**
  String get requestNeedsTown;

  /// No description provided for @requestBadLink.
  ///
  /// In it, this message translates to:
  /// **'Il link non è valido. Puoi anche lasciarlo vuoto.'**
  String get requestBadLink;

  /// No description provided for @requestSent.
  ///
  /// In it, this message translates to:
  /// **'Richiesta mandata. Grazie!'**
  String get requestSent;

  /// No description provided for @requestNotSent.
  ///
  /// In it, this message translates to:
  /// **'Richiesta non mandata.'**
  String get requestNotSent;

  /// No description provided for @missingCinema.
  ///
  /// In it, this message translates to:
  /// **'Manca un cinema?'**
  String get missingCinema;

  /// No description provided for @requestIntro.
  ///
  /// In it, this message translates to:
  /// **'Dicci quale: se il suo sito si può leggere, lo aggiungiamo.'**
  String get requestIntro;

  /// No description provided for @requestAccountOff.
  ///
  /// In it, this message translates to:
  /// **'Per chiederlo serve l’account, che ora non è disponibile.'**
  String get requestAccountOff;

  /// No description provided for @requestNeedsAccount.
  ///
  /// In it, this message translates to:
  /// **'Per mandare una richiesta serve l’account.'**
  String get requestNeedsAccount;

  /// No description provided for @signIn.
  ///
  /// In it, this message translates to:
  /// **'Accedi'**
  String get signIn;

  /// No description provided for @requestConfirmEmail.
  ///
  /// In it, this message translates to:
  /// **'Prima conferma la tua email: trovi come fare in Profilo.'**
  String get requestConfirmEmail;

  /// No description provided for @requestsNotLoaded.
  ///
  /// In it, this message translates to:
  /// **'Le tue richieste non si caricano: controlla la connessione. Quello che hai scritto resta qui.'**
  String get requestsNotLoaded;

  /// No description provided for @requestsLoading.
  ///
  /// In it, this message translates to:
  /// **'Carico le tue richieste…'**
  String get requestsLoading;

  /// No description provided for @requestsFull.
  ///
  /// In it, this message translates to:
  /// **'Hai già {max} richieste: per mandarne un’altra ritirane una.'**
  String requestsFull(Object max);

  /// No description provided for @fieldName.
  ///
  /// In it, this message translates to:
  /// **'Nome'**
  String get fieldName;

  /// No description provided for @fieldNameHint.
  ///
  /// In it, this message translates to:
  /// **'Cinema Moderno'**
  String get fieldNameHint;

  /// No description provided for @fieldTown.
  ///
  /// In it, this message translates to:
  /// **'Paese'**
  String get fieldTown;

  /// No description provided for @fieldLink.
  ///
  /// In it, this message translates to:
  /// **'Link del sito, se lo conosci'**
  String get fieldLink;

  /// No description provided for @oneMoment.
  ///
  /// In it, this message translates to:
  /// **'Un momento…'**
  String get oneMoment;

  /// No description provided for @sendRequest.
  ///
  /// In it, this message translates to:
  /// **'Manda la richiesta'**
  String get sendRequest;

  /// No description provided for @requestWhoReads.
  ///
  /// In it, this message translates to:
  /// **'La richiesta resta nel tuo account e la legge chi gestisce CNV.'**
  String get requestWhoReads;

  /// No description provided for @yourRequests.
  ///
  /// In it, this message translates to:
  /// **'Le tue richieste'**
  String get yourRequests;

  /// No description provided for @requestTakenBack.
  ///
  /// In it, this message translates to:
  /// **'Richiesta ritirata.'**
  String get requestTakenBack;

  /// No description provided for @requestNotTakenBack.
  ///
  /// In it, this message translates to:
  /// **'Richiesta non ritirata.'**
  String get requestNotTakenBack;

  /// No description provided for @takeBack.
  ///
  /// In it, this message translates to:
  /// **'Ritira'**
  String get takeBack;

  /// No description provided for @takeBackOf.
  ///
  /// In it, this message translates to:
  /// **'Ritira la richiesta di {name}'**
  String takeBackOf(Object name);

  /// No description provided for @today.
  ///
  /// In it, this message translates to:
  /// **'Oggi'**
  String get today;

  /// No description provided for @cinemaPageFailed.
  ///
  /// In it, this message translates to:
  /// **'Non riesco ad aprire la pagina del cinema'**
  String get cinemaPageFailed;

  /// No description provided for @event.
  ///
  /// In it, this message translates to:
  /// **'Evento'**
  String get event;

  /// No description provided for @nameWithOldTimes.
  ///
  /// In it, this message translates to:
  /// **'{name}'**
  String nameWithOldTimes(Object name);

  /// No description provided for @sitesNotAnswering.
  ///
  /// In it, this message translates to:
  /// **'⚠️ All\'ultimo aggiornamento non ha risposto il sito di {names}: {n, plural, =1{i suoi orari} other{i loro orari}} potrebbero essere cambiati. Controlla sul sito del cinema prima di andare.'**
  String sitesNotAnswering(Object names, int n);

  /// No description provided for @screen.
  ///
  /// In it, this message translates to:
  /// **'Sala'**
  String get screen;

  /// No description provided for @showLabel.
  ///
  /// In it, this message translates to:
  /// **'Spettacolo delle {time}, {place}'**
  String showLabel(Object time, Object place);

  /// No description provided for @nameTimesOf.
  ///
  /// In it, this message translates to:
  /// **'{name} (orari del {day})'**
  String nameTimesOf(Object name, Object day);

  /// No description provided for @showLabelEnds.
  ///
  /// In it, this message translates to:
  /// **'finisce verso le {time}'**
  String showLabelEnds(Object time);

  /// No description provided for @showLabelOriginal.
  ///
  /// In it, this message translates to:
  /// **''**
  String get showLabelOriginal;

  /// No description provided for @showLabelAge.
  ///
  /// In it, this message translates to:
  /// **'dai {age} anni'**
  String showLabelAge(Object age);

  /// No description provided for @showLabelOpens.
  ///
  /// In it, this message translates to:
  /// **''**
  String get showLabelOpens;

  /// No description provided for @crashLabel.
  ///
  /// In it, this message translates to:
  /// **'Qualcosa è andato storto. Riavviare l’app di solito risolve.'**
  String get crashLabel;

  /// No description provided for @crashTitle.
  ///
  /// In it, this message translates to:
  /// **'QUALCOSA È ANDATO STORTO'**
  String get crashTitle;

  /// No description provided for @crashText.
  ///
  /// In it, this message translates to:
  /// **'Riavvia l’app: di solito basta.'**
  String get crashText;

  /// No description provided for @fileFailed.
  ///
  /// In it, this message translates to:
  /// **'Non riesco a preparare il file: {err}'**
  String fileFailed(Object err);

  /// No description provided for @importedAsk.
  ///
  /// In it, this message translates to:
  /// **'Hai importato il file?'**
  String get importedAsk;

  /// No description provided for @importedText.
  ///
  /// In it, this message translates to:
  /// **'I film segnati come importati non finiscono nel prossimo file per Letterboxd.'**
  String get importedText;

  /// No description provided for @notYet.
  ///
  /// In it, this message translates to:
  /// **'Non ancora'**
  String get notYet;

  /// No description provided for @yesImported.
  ///
  /// In it, this message translates to:
  /// **'Sì, importati'**
  String get yesImported;

  /// No description provided for @stepDownload.
  ///
  /// In it, this message translates to:
  /// **'Scarica il file CSV'**
  String get stepDownload;

  /// No description provided for @stepImport.
  ///
  /// In it, this message translates to:
  /// **'Importalo su Letterboxd'**
  String get stepImport;

  /// No description provided for @stepDoneNote.
  ///
  /// In it, this message translates to:
  /// **'Così non finiscono nel prossimo file.'**
  String get stepDoneNote;

  /// No description provided for @importedThem.
  ///
  /// In it, this message translates to:
  /// **'Li ho importati'**
  String get importedThem;

  /// No description provided for @noTmdbMatch.
  ///
  /// In it, this message translates to:
  /// **'{n, plural, =1{1 film senza abbinamento TMDB non è nel file: {titles}. Sistemalo dalla versione di CNV sul PC.} other{{n} film senza abbinamento TMDB non sono nel file: {titles}. Sistemali dalla versione di CNV sul PC.}}'**
  String noTmdbMatch(int n, Object titles);

  /// No description provided for @searchTitle.
  ///
  /// In it, this message translates to:
  /// **'Cerca un titolo'**
  String get searchTitle;

  /// No description provided for @clear.
  ///
  /// In it, this message translates to:
  /// **'Cancella'**
  String get clear;

  /// No description provided for @filters.
  ///
  /// In it, this message translates to:
  /// **'Filtri'**
  String get filters;

  /// No description provided for @tapToClose.
  ///
  /// In it, this message translates to:
  /// **'Tocca per chiudere'**
  String get tapToClose;

  /// No description provided for @close.
  ///
  /// In it, this message translates to:
  /// **'Chiudi'**
  String get close;

  /// No description provided for @removeVote.
  ///
  /// In it, this message translates to:
  /// **'Togli il voto'**
  String get removeVote;

  /// No description provided for @seenOn.
  ///
  /// In it, this message translates to:
  /// **'Visto il {when}'**
  String seenOn(Object when);

  /// No description provided for @seenDot.
  ///
  /// In it, this message translates to:
  /// **'Visto · {when}'**
  String seenDot(Object when);

  /// No description provided for @todayAt.
  ///
  /// In it, this message translates to:
  /// **'oggi {times}'**
  String todayAt(Object times);

  /// No description provided for @whereSeenTitle.
  ///
  /// In it, this message translates to:
  /// **'DOVE L\'HAI VISTO?'**
  String get whereSeenTitle;

  /// No description provided for @whereSeenFilm.
  ///
  /// In it, this message translates to:
  /// **'Dove hai visto {title}?'**
  String whereSeenFilm(Object title);

  /// No description provided for @whereSeenHint.
  ///
  /// In it, this message translates to:
  /// **'Tocca il cinema: lo salvo con la data di oggi. Puoi correggere tutto in Visti.'**
  String get whereSeenHint;

  /// No description provided for @skipCinema.
  ///
  /// In it, this message translates to:
  /// **'Salta, senza cinema'**
  String get skipCinema;

  /// No description provided for @noneShowing.
  ///
  /// In it, this message translates to:
  /// **'Nessun film in programmazione.'**
  String get noneShowing;

  /// No description provided for @filmCount.
  ///
  /// In it, this message translates to:
  /// **'{n} film'**
  String filmCount(int n);

  /// No description provided for @allFilms.
  ///
  /// In it, this message translates to:
  /// **'Tutti i film'**
  String get allFilms;

  /// No description provided for @clearFilters.
  ///
  /// In it, this message translates to:
  /// **'Togli filtri'**
  String get clearFilters;

  /// No description provided for @vote.
  ///
  /// In it, this message translates to:
  /// **'Voto'**
  String get vote;

  /// No description provided for @voteAny.
  ///
  /// In it, this message translates to:
  /// **'Tutti'**
  String get voteAny;

  /// No description provided for @voteNone.
  ///
  /// In it, this message translates to:
  /// **'Da votare'**
  String get voteNone;

  /// No description provided for @time.
  ///
  /// In it, this message translates to:
  /// **'Orario'**
  String get time;

  /// No description provided for @timeAny.
  ///
  /// In it, this message translates to:
  /// **'A qualsiasi ora'**
  String get timeAny;

  /// No description provided for @cinema.
  ///
  /// In it, this message translates to:
  /// **'Cinema'**
  String get cinema;

  /// No description provided for @allCinemas.
  ///
  /// In it, this message translates to:
  /// **'Tutti i cinema'**
  String get allCinemas;

  /// No description provided for @genre.
  ///
  /// In it, this message translates to:
  /// **'Genere'**
  String get genre;

  /// No description provided for @allGenres.
  ///
  /// In it, this message translates to:
  /// **'Tutti i generi'**
  String get allGenres;

  /// No description provided for @onlyOriginal.
  ///
  /// In it, this message translates to:
  /// **'Solo V.O.'**
  String get onlyOriginal;

  /// No description provided for @showFilms.
  ///
  /// In it, this message translates to:
  /// **'Mostra {n} film'**
  String showFilms(int n);

  /// No description provided for @tomorrow.
  ///
  /// In it, this message translates to:
  /// **'Domani'**
  String get tomorrow;

  /// No description provided for @noMoreToday.
  ///
  /// In it, this message translates to:
  /// **'nessun altro spettacolo oggi'**
  String get noMoreToday;

  /// No description provided for @noShows.
  ///
  /// In it, this message translates to:
  /// **'nessuno spettacolo'**
  String get noShows;

  /// No description provided for @filmsInCinemas.
  ///
  /// In it, this message translates to:
  /// **'{n} film in {cinemas} cinema'**
  String filmsInCinemas(int n, int cinemas);

  /// No description provided for @dayInCinemas.
  ///
  /// In it, this message translates to:
  /// **'{when} in sala'**
  String dayInCinemas(Object when);

  /// No description provided for @noneWithFilters.
  ///
  /// In it, this message translates to:
  /// **'Nessun film in sala con questi filtri.'**
  String get noneWithFilters;

  /// No description provided for @comingSoonUpper.
  ///
  /// In it, this message translates to:
  /// **'IN USCITA'**
  String get comingSoonUpper;

  /// No description provided for @openFilm.
  ///
  /// In it, this message translates to:
  /// **'Apri la scheda del film'**
  String get openFilm;

  /// No description provided for @inCinemasSince.
  ///
  /// In it, this message translates to:
  /// **'In sala dal {day}'**
  String inCinemasSince(Object day);

  /// No description provided for @nextShows.
  ///
  /// In it, this message translates to:
  /// **'PROSSIMI SPETTACOLI: {day}'**
  String nextShows(Object day);

  /// No description provided for @alsoComing.
  ///
  /// In it, this message translates to:
  /// **'In arrivo anche: {names}'**
  String alsoComing(Object names);

  /// No description provided for @noLongerShowing.
  ///
  /// In it, this message translates to:
  /// **'Non più in programmazione ({n})'**
  String noLongerShowing(Object n);

  /// No description provided for @noLongerText.
  ///
  /// In it, this message translates to:
  /// **'Spariti dai siti dei cinema, in attesa di essere segnati come usciti'**
  String get noLongerText;

  /// No description provided for @lastSeenShowing.
  ///
  /// In it, this message translates to:
  /// **'Visto l\'ultima volta {last} · uscito dalle sale dal {day} se non ricompare'**
  String lastSeenShowing(Object last, Object day);

  /// No description provided for @fromDayBrackets.
  ///
  /// In it, this message translates to:
  /// **' (dal {day})'**
  String fromDayBrackets(Object day);

  /// No description provided for @announced.
  ///
  /// In it, this message translates to:
  /// **'I film annunciati dai cinema'**
  String get announced;

  /// No description provided for @noneComing.
  ///
  /// In it, this message translates to:
  /// **'Nessun film in uscita al momento.'**
  String get noneComing;

  /// No description provided for @noneComingTitle.
  ///
  /// In it, this message translates to:
  /// **'Nessun film in uscita con questo titolo.'**
  String get noneComingTitle;

  /// No description provided for @dateTbd.
  ///
  /// In it, this message translates to:
  /// **'Data da definire'**
  String get dateTbd;

  /// No description provided for @list.
  ///
  /// In it, this message translates to:
  /// **'Elenco'**
  String get list;

  /// No description provided for @calendar.
  ///
  /// In it, this message translates to:
  /// **'Calendario'**
  String get calendar;

  /// No description provided for @fromDay.
  ///
  /// In it, this message translates to:
  /// **'Dal {day}'**
  String fromDay(Object day);

  /// No description provided for @dateTbdSmall.
  ///
  /// In it, this message translates to:
  /// **'data da definire'**
  String get dateTbdSmall;

  /// No description provided for @fromDaySmall.
  ///
  /// In it, this message translates to:
  /// **'dal {day}/{month}'**
  String fromDaySmall(Object day, Object month);

  /// No description provided for @previousMonth.
  ///
  /// In it, this message translates to:
  /// **'Mese precedente'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In it, this message translates to:
  /// **'Mese successivo'**
  String get nextMonth;

  /// No description provided for @noneThisMonth.
  ///
  /// In it, this message translates to:
  /// **'Nessun film in uscita questo mese.'**
  String get noneThisMonth;

  /// No description provided for @comingFrom.
  ///
  /// In it, this message translates to:
  /// **'In uscita dal {day}'**
  String comingFrom(Object day);

  /// No description provided for @comingTbd.
  ///
  /// In it, this message translates to:
  /// **'In uscita, data da definire'**
  String get comingTbd;

  /// No description provided for @leftOn.
  ///
  /// In it, this message translates to:
  /// **'Uscito dalle sale il {day}'**
  String leftOn(Object day);

  /// No description provided for @neverArrived.
  ///
  /// In it, this message translates to:
  /// **'Non è arrivato in sala'**
  String get neverArrived;

  /// No description provided for @notInYours.
  ///
  /// In it, this message translates to:
  /// **'Non nei tuoi cinema'**
  String get notInYours;

  /// No description provided for @director.
  ///
  /// In it, this message translates to:
  /// **'Regia'**
  String get director;

  /// No description provided for @castWith.
  ///
  /// In it, this message translates to:
  /// **'Con'**
  String get castWith;

  /// No description provided for @noShowsInYours.
  ///
  /// In it, this message translates to:
  /// **'Nessuno spettacolo nei tuoi cinema.\nLi scegli in Profilo.'**
  String get noShowsInYours;

  /// No description provided for @onCinemaSites.
  ///
  /// In it, this message translates to:
  /// **'Sui siti dei cinema'**
  String get onCinemaSites;

  /// No description provided for @onCinemaSitesText.
  ///
  /// In it, this message translates to:
  /// **'La scheda del film sul sito di ogni cinema che lo proietta o lo annuncia.'**
  String get onCinemaSitesText;

  /// No description provided for @film.
  ///
  /// In it, this message translates to:
  /// **'Film'**
  String get film;

  /// No description provided for @share.
  ///
  /// In it, this message translates to:
  /// **'Condividi'**
  String get share;

  /// No description provided for @tmdbPage.
  ///
  /// In it, this message translates to:
  /// **'Scheda su TMDB'**
  String get tmdbPage;

  /// No description provided for @shows.
  ///
  /// In it, this message translates to:
  /// **'Spettacoli'**
  String get shows;

  /// No description provided for @tapTime.
  ///
  /// In it, this message translates to:
  /// **'Tocca un orario per aprire la pagina d\'acquisto sul sito del cinema.'**
  String get tapTime;

  /// No description provided for @alsoComingTo.
  ///
  /// In it, this message translates to:
  /// **'In arrivo anche al '**
  String get alsoComingTo;

  /// No description provided for @comingTo.
  ///
  /// In it, this message translates to:
  /// **'In arrivo al '**
  String get comingTo;

  /// No description provided for @noShowsLeaving.
  ///
  /// In it, this message translates to:
  /// **'Nessuno spettacolo in programma.\nEsce dalle sale il {day} se non ricompare.'**
  String noShowsLeaving(Object day);

  /// No description provided for @noShowsPlanned.
  ///
  /// In it, this message translates to:
  /// **'Nessuno spettacolo in programma.'**
  String get noShowsPlanned;

  /// No description provided for @less.
  ///
  /// In it, this message translates to:
  /// **'Meno'**
  String get less;

  /// No description provided for @more.
  ///
  /// In it, this message translates to:
  /// **'Altro'**
  String get more;

  /// No description provided for @cinemaSite.
  ///
  /// In it, this message translates to:
  /// **'Sito del cinema'**
  String get cinemaSite;

  /// No description provided for @siteNoShows.
  ///
  /// In it, this message translates to:
  /// **'Il sito del cinema non ha spettacoli in programma.'**
  String get siteNoShows;

  /// No description provided for @tapTimeOpens.
  ///
  /// In it, this message translates to:
  /// **'Tocca un orario: si apre la pagina d’acquisto sul sito del cinema.'**
  String get tapTimeOpens;

  /// No description provided for @noMoreHere.
  ///
  /// In it, this message translates to:
  /// **'Oggi non ci sono altri spettacoli: ecco quelli di {day}.'**
  String noMoreHere(Object day);

  /// No description provided for @comingHere.
  ///
  /// In it, this message translates to:
  /// **'In arrivo qui'**
  String get comingHere;

  /// No description provided for @comingHereText.
  ///
  /// In it, this message translates to:
  /// **'I film che questo cinema proietterà o annuncia.'**
  String get comingHereText;

  /// No description provided for @filmsLeftToday.
  ///
  /// In it, this message translates to:
  /// **'{n} film ancora oggi'**
  String filmsLeftToday(int n);

  /// No description provided for @cinemaUpper.
  ///
  /// In it, this message translates to:
  /// **'CINEMA'**
  String get cinemaUpper;

  /// No description provided for @chooseShows.
  ///
  /// In it, this message translates to:
  /// **'Scegli quali spettacoli vedere. Con › apri la pagina del cinema.'**
  String get chooseShows;

  /// No description provided for @cinemaCount.
  ///
  /// In it, this message translates to:
  /// **'{n} cinema'**
  String cinemaCount(int n);

  /// No description provided for @showShows.
  ///
  /// In it, this message translates to:
  /// **'Mostra gli spettacoli'**
  String get showShows;

  /// No description provided for @pageOf.
  ///
  /// In it, this message translates to:
  /// **'Pagina di {name}'**
  String pageOf(Object name);

  /// No description provided for @watchlistText.
  ///
  /// In it, this message translates to:
  /// **'Film usciti dalle sale che volevi vedere, da aggiungere alla watchlist di Letterboxd.'**
  String get watchlistText;

  /// No description provided for @watchlistNote.
  ///
  /// In it, this message translates to:
  /// **'usciti dalle sale, non ancora visti'**
  String get watchlistNote;

  /// No description provided for @csvForLetterboxd.
  ///
  /// In it, this message translates to:
  /// **'Scarica CSV per Letterboxd'**
  String get csvForLetterboxd;

  /// No description provided for @watchlistImport.
  ///
  /// In it, this message translates to:
  /// **'Nella tua watchlist, con l’importazione da CSV.'**
  String get watchlistImport;

  /// No description provided for @onlyInOff.
  ///
  /// In it, this message translates to:
  /// **'Sono solo nei cinema che hai spento in Profilo.'**
  String get onlyInOff;

  /// No description provided for @alreadyExported.
  ///
  /// In it, this message translates to:
  /// **'Già esportati ({n})'**
  String alreadyExported(Object n);

  /// No description provided for @exportedOn.
  ///
  /// In it, this message translates to:
  /// **'esportato {when}'**
  String exportedOn(Object when);

  /// No description provided for @exportAgain.
  ///
  /// In it, this message translates to:
  /// **'Esporta di nuovo'**
  String get exportAgain;

  /// No description provided for @nothingToExport.
  ///
  /// In it, this message translates to:
  /// **'Nessun film da esportare per ora.'**
  String get nothingToExport;

  /// No description provided for @nothingToExportText.
  ///
  /// In it, this message translates to:
  /// **'Quando un film che vuoi vedere, o su cui sei indeciso, esce da tutte le sale, apparirà qui.'**
  String get nothingToExportText;

  /// No description provided for @toExport.
  ///
  /// In it, this message translates to:
  /// **'Da esportare'**
  String get toExport;

  /// No description provided for @seenUpper.
  ///
  /// In it, this message translates to:
  /// **'VISTI'**
  String get seenUpper;

  /// No description provided for @noneSeen.
  ///
  /// In it, this message translates to:
  /// **'Nessun film visto per ora.'**
  String get noneSeen;

  /// No description provided for @noneSeenText.
  ///
  /// In it, this message translates to:
  /// **'Quando vedi un film al cinema, segnalo con l’occhio.'**
  String get noneSeenText;

  /// No description provided for @seenText.
  ///
  /// In it, this message translates to:
  /// **'I film che hai visto, con giorno e cinema. Da qui vanno nel diario di Letterboxd.'**
  String get seenText;

  /// No description provided for @filmsForDiary.
  ///
  /// In it, this message translates to:
  /// **'film per il diario'**
  String get filmsForDiary;

  /// No description provided for @diaryNote.
  ///
  /// In it, this message translates to:
  /// **'con il giorno in cui li hai visti'**
  String get diaryNote;

  /// No description provided for @csvForDiary.
  ///
  /// In it, this message translates to:
  /// **'Scarica CSV per il diario'**
  String get csvForDiary;

  /// No description provided for @diaryImport.
  ///
  /// In it, this message translates to:
  /// **'Impostazioni → Importa ed esporta → Importa i tuoi dati.'**
  String get diaryImport;

  /// No description provided for @markImported.
  ///
  /// In it, this message translates to:
  /// **'Segnali come importati'**
  String get markImported;

  /// No description provided for @editHere.
  ///
  /// In it, this message translates to:
  /// **'giorno e cinema si correggono qui'**
  String get editHere;

  /// No description provided for @whenSeen.
  ///
  /// In it, this message translates to:
  /// **'Quando l\'hai visto?'**
  String get whenSeen;

  /// No description provided for @whereSeen.
  ///
  /// In it, this message translates to:
  /// **'Dove l\'hai visto?'**
  String get whereSeen;

  /// No description provided for @dayAsk.
  ///
  /// In it, this message translates to:
  /// **'Giorno?'**
  String get dayAsk;

  /// No description provided for @cinemaAsk.
  ///
  /// In it, this message translates to:
  /// **'Cinema?'**
  String get cinemaAsk;

  /// No description provided for @inDiary.
  ///
  /// In it, this message translates to:
  /// **'Nel diario di Letterboxd'**
  String get inDiary;

  /// No description provided for @inNextFile.
  ///
  /// In it, this message translates to:
  /// **'Nel prossimo file per il diario'**
  String get inNextFile;

  /// No description provided for @noTmdb.
  ///
  /// In it, this message translates to:
  /// **'Senza abbinamento TMDB'**
  String get noTmdb;

  /// No description provided for @filmsSeen.
  ///
  /// In it, this message translates to:
  /// **'film visti'**
  String get filmsSeen;

  /// No description provided for @thisMonth.
  ///
  /// In it, this message translates to:
  /// **'questo mese'**
  String get thisMonth;

  /// No description provided for @topCinema.
  ///
  /// In it, this message translates to:
  /// **'cinema più frequentato'**
  String get topCinema;

  /// No description provided for @topGenre.
  ///
  /// In it, this message translates to:
  /// **'Genere più visto'**
  String get topGenre;

  /// No description provided for @statistics.
  ///
  /// In it, this message translates to:
  /// **'Statistiche'**
  String get statistics;

  /// No description provided for @perMonth.
  ///
  /// In it, this message translates to:
  /// **'Per mese'**
  String get perMonth;

  /// No description provided for @perCinema.
  ///
  /// In it, this message translates to:
  /// **'Per cinema'**
  String get perCinema;

  /// No description provided for @perGenre.
  ///
  /// In it, this message translates to:
  /// **'Per genere'**
  String get perGenre;

  /// No description provided for @somethingWrong.
  ///
  /// In it, this message translates to:
  /// **'Qualcosa non ha funzionato: {err}'**
  String somethingWrong(Object err);

  /// No description provided for @signOutAsk.
  ///
  /// In it, this message translates to:
  /// **'Uscire dall’account?'**
  String get signOutAsk;

  /// No description provided for @signOutText.
  ///
  /// In it, this message translates to:
  /// **'I voti, i film visti e quello che hai portato su Letterboxd restano nell’account e spariscono {where}. Li ritrovi quando rientri.{unsent}'**
  String signOutText(Object where, Object unsent);

  /// No description provided for @signOutUnsent.
  ///
  /// In it, this message translates to:
  /// **''**
  String get signOutUnsent;

  /// No description provided for @signOutNotLinked.
  ///
  /// In it, this message translates to:
  /// **'I voti restano {where}: non sono collegati a questo account.'**
  String signOutNotLinked(Object where);

  /// No description provided for @signOut.
  ///
  /// In it, this message translates to:
  /// **'Esci'**
  String get signOut;

  /// No description provided for @deleteAsk.
  ///
  /// In it, this message translates to:
  /// **'Eliminare l’account?'**
  String get deleteAsk;

  /// No description provided for @deleteText.
  ///
  /// In it, this message translates to:
  /// **'Cancello da Firebase i tuoi voti, i film visti, i cinema chiesti, i telefoni registrati per le notifiche e l’account stesso. Non si può annullare. {votes}'**
  String deleteText(Object votes);

  /// No description provided for @deleteVotesGone.
  ///
  /// In it, this message translates to:
  /// **'I voti spariscono anche {where}: se vuoi tenerli, salva prima una copia. La ripristini da Profilo, “Copia dei voti”.'**
  String deleteVotesGone(Object where);

  /// No description provided for @deleteVotesStay.
  ///
  /// In it, this message translates to:
  /// **'I voti {where} restano: non sono collegati a questo account.'**
  String deleteVotesStay(Object where);

  /// No description provided for @saveCopy.
  ///
  /// In it, this message translates to:
  /// **'Salva una copia'**
  String get saveCopy;

  /// No description provided for @delete.
  ///
  /// In it, this message translates to:
  /// **'Elimina'**
  String get delete;

  /// No description provided for @accountDeleted.
  ///
  /// In it, this message translates to:
  /// **'Account eliminato.'**
  String get accountDeleted;

  /// No description provided for @confirmWho.
  ///
  /// In it, this message translates to:
  /// **'Conferma chi sei'**
  String get confirmWho;

  /// No description provided for @confirm.
  ///
  /// In it, this message translates to:
  /// **'Conferma'**
  String get confirm;

  /// No description provided for @confirmPassword.
  ///
  /// In it, this message translates to:
  /// **'Per sicurezza scrivi di nuovo la password di {email}.'**
  String confirmPassword(Object email);

  /// No description provided for @password.
  ///
  /// In it, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @showPassword.
  ///
  /// In it, this message translates to:
  /// **'Mostra la password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In it, this message translates to:
  /// **'Nascondi la password'**
  String get hidePassword;

  /// No description provided for @noAccount.
  ///
  /// In it, this message translates to:
  /// **'Senza account'**
  String get noAccount;

  /// No description provided for @votesStay.
  ///
  /// In it, this message translates to:
  /// **'I voti restano {where}'**
  String votesStay(Object where);

  /// No description provided for @signInUnavailableHere.
  ///
  /// In it, this message translates to:
  /// **'L\'accesso non è disponibile {where}.'**
  String signInUnavailableHere(Object where);

  /// No description provided for @signInWhy.
  ///
  /// In it, this message translates to:
  /// **'{why} CNV funziona anche senza.'**
  String signInWhy(Object why);

  /// No description provided for @signInWhyWeb.
  ///
  /// In it, this message translates to:
  /// **''**
  String get signInWhyWeb;

  /// No description provided for @signInWhyPhone.
  ///
  /// In it, this message translates to:
  /// **''**
  String get signInWhyPhone;

  /// No description provided for @signInGoogle.
  ///
  /// In it, this message translates to:
  /// **'Accedi con Google'**
  String get signInGoogle;

  /// No description provided for @signInEmail.
  ///
  /// In it, this message translates to:
  /// **'Accedi con email e password'**
  String get signInEmail;

  /// No description provided for @confirmEmailSent.
  ///
  /// In it, this message translates to:
  /// **'Ti ho mandato un’email di conferma a {email}. Apri il link che contiene (guarda anche nello spam), poi torna qui e tocca “Ho confermato”.'**
  String confirmEmailSent(Object email);

  /// No description provided for @emailNotConfirmed.
  ///
  /// In it, this message translates to:
  /// **'L’email non risulta ancora confermata.'**
  String get emailNotConfirmed;

  /// No description provided for @iConfirmed.
  ///
  /// In it, this message translates to:
  /// **'Ho confermato'**
  String get iConfirmed;

  /// No description provided for @emailSentAgain.
  ///
  /// In it, this message translates to:
  /// **'Email di conferma mandata di nuovo.'**
  String get emailSentAgain;

  /// No description provided for @sendEmailAgain.
  ///
  /// In it, this message translates to:
  /// **'Rimanda l’email'**
  String get sendEmailAgain;

  /// No description provided for @checkingAccount.
  ///
  /// In it, this message translates to:
  /// **'Controllo l’account…'**
  String get checkingAccount;

  /// No description provided for @accountRefused.
  ///
  /// In it, this message translates to:
  /// **'Firebase non accetta ancora questo account: esci, rientra e tocca “Riprova”.'**
  String get accountRefused;

  /// No description provided for @cantCheckAccount.
  ///
  /// In it, this message translates to:
  /// **'Non riesco a controllare l’account. Controlla la connessione e riprova.'**
  String get cantCheckAccount;

  /// No description provided for @deleteAccount.
  ///
  /// In it, this message translates to:
  /// **'Elimina l’account'**
  String get deleteAccount;

  /// No description provided for @badEmail.
  ///
  /// In it, this message translates to:
  /// **'Scrivi un indirizzo email valido.'**
  String get badEmail;

  /// No description provided for @shortPassword.
  ///
  /// In it, this message translates to:
  /// **'La password deve avere almeno 6 caratteri.'**
  String get shortPassword;

  /// No description provided for @emailFirst.
  ///
  /// In it, this message translates to:
  /// **'Scrivi prima la tua email, poi tocca di nuovo “Password dimenticata?”.'**
  String get emailFirst;

  /// No description provided for @resetSent.
  ///
  /// In it, this message translates to:
  /// **'Ti ho mandato un’email per scegliere una nuova password.'**
  String get resetSent;

  /// No description provided for @signInTitle.
  ///
  /// In it, this message translates to:
  /// **'Accedi · CNV'**
  String get signInTitle;

  /// No description provided for @createAccountUpper.
  ///
  /// In it, this message translates to:
  /// **'CREA UN ACCOUNT'**
  String get createAccountUpper;

  /// No description provided for @signInUpper.
  ///
  /// In it, this message translates to:
  /// **'ACCEDI'**
  String get signInUpper;

  /// No description provided for @createAccount.
  ///
  /// In it, this message translates to:
  /// **'Crea un account'**
  String get createAccount;

  /// No description provided for @signInIntro.
  ///
  /// In it, this message translates to:
  /// **'Con l’account i voti si salvano anche online e li ritrovi su un altro {device}.'**
  String signInIntro(Object device);

  /// No description provided for @aDevice.
  ///
  /// In it, this message translates to:
  /// **''**
  String get aDevice;

  /// No description provided for @aPhone.
  ///
  /// In it, this message translates to:
  /// **''**
  String get aPhone;

  /// No description provided for @orWithEmail.
  ///
  /// In it, this message translates to:
  /// **'oppure con email'**
  String get orWithEmail;

  /// No description provided for @haveAccount.
  ///
  /// In it, this message translates to:
  /// **'Ho già un account'**
  String get haveAccount;

  /// No description provided for @iAmNew.
  ///
  /// In it, this message translates to:
  /// **'Sono nuovo'**
  String get iAmNew;

  /// No description provided for @email.
  ///
  /// In it, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @emailHint.
  ///
  /// In it, this message translates to:
  /// **'nome@esempio.it'**
  String get emailHint;

  /// No description provided for @sixCharacters.
  ///
  /// In it, this message translates to:
  /// **'Almeno 6 caratteri'**
  String get sixCharacters;

  /// No description provided for @createTheAccount.
  ///
  /// In it, this message translates to:
  /// **'Crea l’account'**
  String get createTheAccount;

  /// No description provided for @confirmEmailNote.
  ///
  /// In it, this message translates to:
  /// **'Ti arriva un’email di conferma: l’account vale solo dopo aver aperto il suo link.'**
  String get confirmEmailNote;

  /// No description provided for @forgotPassword.
  ///
  /// In it, this message translates to:
  /// **'Password dimenticata?'**
  String get forgotPassword;

  /// No description provided for @linkingVotes.
  ///
  /// In it, this message translates to:
  /// **'Collego i tuoi voti all’account…'**
  String get linkingVotes;

  /// No description provided for @votesSavedOffline.
  ///
  /// In it, this message translates to:
  /// **'Voti salvati {where}: arrivano all’account appena c’è connessione.'**
  String votesSavedOffline(Object where);

  /// No description provided for @votesInAccount.
  ///
  /// In it, this message translates to:
  /// **'I tuoi voti sono salvati anche nell’account.'**
  String get votesInAccount;

  /// No description provided for @votesNotArriving.
  ///
  /// In it, this message translates to:
  /// **'I voti non arrivano all’account.'**
  String get votesNotArriving;

  /// No description provided for @linkAgain.
  ///
  /// In it, this message translates to:
  /// **'Riprova a collegare i voti'**
  String get linkAgain;

  /// No description provided for @notifications.
  ///
  /// In it, this message translates to:
  /// **'Notifiche'**
  String get notifications;

  /// No description provided for @needsAccount.
  ///
  /// In it, this message translates to:
  /// **'Serve l’account'**
  String get needsAccount;

  /// No description provided for @thereIsProblem.
  ///
  /// In it, this message translates to:
  /// **'C’è un problema'**
  String get thereIsProblem;

  /// No description provided for @notificationsText.
  ///
  /// In it, this message translates to:
  /// **'Quando arrivano film nuovi nei cinema che segui. Con “Solo i miei {V}” solo quelli segnati {V}.'**
  String notificationsText(Object V);

  /// No description provided for @lastDaysTitle.
  ///
  /// In it, this message translates to:
  /// **'Ultimi giorni dei miei {V}'**
  String lastDaysTitle(Object V);

  /// No description provided for @lastDaysText.
  ///
  /// In it, this message translates to:
  /// **'Un avviso quando un film segnato {V} sta per lasciare tutti i cinema.'**
  String lastDaysText(Object V);

  /// No description provided for @myCinemas.
  ///
  /// In it, this message translates to:
  /// **'I miei cinema'**
  String get myCinemas;

  /// No description provided for @allOf.
  ///
  /// In it, this message translates to:
  /// **'Tutti e {n}'**
  String allOf(Object n);

  /// No description provided for @someOf.
  ///
  /// In it, this message translates to:
  /// **'{n} su {total}'**
  String someOf(Object n, Object total);

  /// No description provided for @keepOrder.
  ///
  /// In it, this message translates to:
  /// **'Tieni quest’ordine?'**
  String get keepOrder;

  /// No description provided for @byDistance.
  ///
  /// In it, this message translates to:
  /// **'Per distanza'**
  String get byDistance;

  /// No description provided for @alphabetical.
  ///
  /// In it, this message translates to:
  /// **'Alfabetico'**
  String get alphabetical;

  /// No description provided for @keepOrderText.
  ///
  /// In it, this message translates to:
  /// **'Ora i cinema sono dal più vicino a te. Se scegli “Per distanza” li trovi sempre così: CNV legge la posizione quando apri questa pagina. Puoi cambiare idea quando vuoi.'**
  String get keepOrderText;

  /// No description provided for @choiceNotSaved.
  ///
  /// In it, this message translates to:
  /// **'Scelta non salvata {where}: libera un po’ di spazio e riprova.'**
  String choiceNotSaved(Object where);

  /// No description provided for @whichCinemasUpper.
  ///
  /// In it, this message translates to:
  /// **'QUALI CINEMA SEGUI?'**
  String get whichCinemasUpper;

  /// No description provided for @myCinemasUpper.
  ///
  /// In it, this message translates to:
  /// **'I MIEI CINEMA'**
  String get myCinemasUpper;

  /// No description provided for @whichCinemas.
  ///
  /// In it, this message translates to:
  /// **'Quali cinema segui?'**
  String get whichCinemas;

  /// No description provided for @continueLabel.
  ///
  /// In it, this message translates to:
  /// **'Continua'**
  String get continueLabel;

  /// No description provided for @save.
  ///
  /// In it, this message translates to:
  /// **'Salva'**
  String get save;

  /// No description provided for @onlyTheirShows.
  ///
  /// In it, this message translates to:
  /// **'Vedi solo i loro spettacoli. Li cambi quando vuoi in Profilo.'**
  String get onlyTheirShows;

  /// No description provided for @offCinemas.
  ///
  /// In it, this message translates to:
  /// **'Dei cinema spenti non vedi spettacoli e annunci, e non ricevi notifiche. I tuoi voti restano. Almeno uno deve essere acceso.'**
  String get offCinemas;

  /// No description provided for @mapNotLoading.
  ///
  /// In it, this message translates to:
  /// **'La mappa non si carica: controlla la connessione.'**
  String get mapNotLoading;

  /// No description provided for @youAreFar.
  ///
  /// In it, this message translates to:
  /// **'Sei lontano: per ora CNV copre Cosenza e Rende.'**
  String get youAreFar;

  /// No description provided for @nearestFirst.
  ///
  /// In it, this message translates to:
  /// **'Dal più vicino a te, in linea d’aria. La posizione è approssimativa.'**
  String get nearestFirst;

  /// No description provided for @alphabeticalNote.
  ///
  /// In it, this message translates to:
  /// **'In ordine alfabetico. Le distanze sono in linea d’aria e approssimative.'**
  String get alphabeticalNote;

  /// No description provided for @useAlphabetical.
  ///
  /// In it, this message translates to:
  /// **'Usa l’ordine alfabetico'**
  String get useAlphabetical;

  /// No description provided for @sortByDistance.
  ///
  /// In it, this message translates to:
  /// **'Ordina per distanza'**
  String get sortByDistance;

  /// No description provided for @findingPosition.
  ///
  /// In it, this message translates to:
  /// **'Cerco la posizione…'**
  String get findingPosition;

  /// No description provided for @useMyPosition.
  ///
  /// In it, this message translates to:
  /// **'Usa la mia posizione'**
  String get useMyPosition;

  /// No description provided for @noPosition.
  ///
  /// In it, this message translates to:
  /// **'Senza la posizione i cinema restano in ordine di nome.'**
  String get noPosition;

  /// No description provided for @browserNoPosition.
  ///
  /// In it, this message translates to:
  /// **'Il browser non dà la posizione a CNV. Puoi permetterla dalle impostazioni del sito.'**
  String get browserNoPosition;

  /// No description provided for @phoneNoPosition.
  ///
  /// In it, this message translates to:
  /// **'CNV non ha il permesso per la posizione. Puoi darlo dalle impostazioni del telefono.'**
  String get phoneNoPosition;

  /// No description provided for @positionOff.
  ///
  /// In it, this message translates to:
  /// **'La posizione del telefono è spenta. Accendila e riprova.'**
  String get positionOff;

  /// No description provided for @positionUnavailable.
  ///
  /// In it, this message translates to:
  /// **'La posizione non arriva. Riprova tra poco, o scegli dall’elenco.'**
  String get positionUnavailable;

  /// No description provided for @openSettings.
  ///
  /// In it, this message translates to:
  /// **'Apri le impostazioni'**
  String get openSettings;

  /// No description provided for @positionWhy.
  ///
  /// In it, this message translates to:
  /// **'Serve solo a ordinarli per distanza. Resta {where}.'**
  String positionWhy(Object where);

  /// No description provided for @privacyNoAccount.
  ///
  /// In it, this message translates to:
  /// **'I voti, i film visti e quello che hai portato su Letterboxd restano solo {where}. CNV scarica i programmi dei cinema e le locandine (da TMDB), ma non manda niente di tuo.'**
  String privacyNoAccount(Object where);

  /// No description provided for @privacyPositionTitle.
  ///
  /// In it, this message translates to:
  /// **'Posizione e mappa'**
  String get privacyPositionTitle;

  /// No description provided for @privacyPosition.
  ///
  /// In it, this message translates to:
  /// **'La posizione è facoltativa: CNV la legge quando tocchi “Usa la mia posizione” e, se scegli l’ordine per distanza, quando apri “I miei cinema”. Lo fa solo con l’app aperta e in modo approssimativo (circa 1 km). Serve a ordinare i cinema per distanza. Resta {where}, non viene salvata e non arriva a CNV. Le immagini della mappa vengono dai server di OpenStreetMap, che vedono il tuo indirizzo IP e la zona di mappa che guardi, non la tua posizione.'**
  String privacyPosition(Object where);

  /// No description provided for @privacyAccountTitle.
  ///
  /// In it, this message translates to:
  /// **'Con l’account'**
  String get privacyAccountTitle;

  /// No description provided for @privacyAccount.
  ///
  /// In it, this message translates to:
  /// **'L’account usa Firebase, un servizio di Google. Lì sono salvati: la tua email (e il nome, se entri con Google), i tuoi voti, i film visti con giorno e cinema, cosa hai già portato su Letterboxd, i cinema che non segui, quelli che chiedi di aggiungere, la scelta delle notifiche e un codice per ogni telefono dove le hai attivate, con la sua lingua. Quando esci, i voti spariscono {where} e restano nell’account. Le modifiche non ancora arrivate all’account restano da parte {where2}, finché non rientri.'**
  String privacyAccount(Object where, Object where2);

  /// No description provided for @privacyWhoTitle.
  ///
  /// In it, this message translates to:
  /// **'Chi vede i tuoi dati'**
  String get privacyWhoTitle;

  /// No description provided for @privacyWho.
  ///
  /// In it, this message translates to:
  /// **'Nell’app nessun altro: ogni account legge e scrive solo i suoi dati. Chi gestisce CNV ha però accesso alla console di Firebase, dove i dati si potrebbero vedere: non li guarda, non li condivide e non li usa per altro. Fanno eccezione le richieste di “Manca un cinema?” (nome, paese e link): chi gestisce CNV le legge per decidere quali cinema aggiungere, senza guardare chi le ha mandate.'**
  String get privacyWho;

  /// No description provided for @privacyNotifications.
  ///
  /// In it, this message translates to:
  /// **'Se attivi le notifiche dei film nuovi, su Android CNV programma “Esce oggi” per la mezzanotte del primo spettacolo. Per evitare doppioni salva su Firebase, per ogni telefono, i codici dei film e le date degli avvisi programmati. Il programma su GitHub legge questi dati, le tue scelte, i tuoi voti e i codici dei telefoni. Ti manda le altre novità e, se li hai chiesti, gli ultimi giorni dei film che vuoi vedere. Non salva questi dati altrove e non scrive nel registro né la tua email né i tuoi voti.'**
  String get privacyNotifications;

  /// No description provided for @privacyNotTitle.
  ///
  /// In it, this message translates to:
  /// **'Cosa non fa'**
  String get privacyNotTitle;

  /// No description provided for @privacyNot.
  ///
  /// In it, this message translates to:
  /// **'Niente pubblicità, niente statistiche su come usi l’app, niente dati venduti o dati a terzi oltre a Google (Firebase) e GitHub, che servono per far funzionare account e notifiche, e a OpenStreetMap per la mappa.'**
  String get privacyNot;

  /// No description provided for @privacyDeleteTitle.
  ///
  /// In it, this message translates to:
  /// **'Cancellare i dati'**
  String get privacyDeleteTitle;

  /// No description provided for @privacyDelete.
  ///
  /// In it, this message translates to:
  /// **'Nella pagina Profilo, con l’account aperto, “Elimina l’account” cancella da Firebase i tuoi voti, i cinema chiesti, i telefoni registrati e l’account stesso; se qualcosa resta indietro, la pulizia notturna su GitHub lo cancella, di solito entro un giorno. Puoi chiedere la cancellazione anche senza l’app, dalla pagina {delete}. Eliminando l’account da qui, i suoi voti spariscono anche {where}; su altri dispositivi restano finché non {web}. Senza account basta {how}. Questa informativa è anche sul web: {page}.'**
  String privacyDelete(
    Object delete,
    Object where,
    Object web,
    Object how,
    Object page,
  );

  /// No description provided for @clearOrUninstall.
  ///
  /// In it, this message translates to:
  /// **''**
  String get clearOrUninstall;

  /// No description provided for @youUninstall.
  ///
  /// In it, this message translates to:
  /// **''**
  String get youUninstall;

  /// No description provided for @clearSite.
  ///
  /// In it, this message translates to:
  /// **''**
  String get clearSite;

  /// No description provided for @uninstall.
  ///
  /// In it, this message translates to:
  /// **''**
  String get uninstall;

  /// No description provided for @privacyTitle.
  ///
  /// In it, this message translates to:
  /// **'Privacy · CNV'**
  String get privacyTitle;

  /// No description provided for @privacyUpper.
  ///
  /// In it, this message translates to:
  /// **'PRIVACY'**
  String get privacyUpper;

  /// No description provided for @privacy.
  ///
  /// In it, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @privacyIntro.
  ///
  /// In it, this message translates to:
  /// **'Quali dati usa CNV'**
  String get privacyIntro;

  /// No description provided for @profileUpper.
  ///
  /// In it, this message translates to:
  /// **'PROFILO'**
  String get profileUpper;

  /// No description provided for @whatYouFollow.
  ///
  /// In it, this message translates to:
  /// **'Cosa segui'**
  String get whatYouFollow;

  /// No description provided for @cinemasNotInAccount.
  ///
  /// In it, this message translates to:
  /// **'I cinema scelti valgono {where}, ma non sono arrivati al tuo account. Riprovo quando riapri l’app.'**
  String cinemasNotInAccount(Object where);

  /// No description provided for @colours.
  ///
  /// In it, this message translates to:
  /// **'Colori'**
  String get colours;

  /// No description provided for @lookPhone.
  ///
  /// In it, this message translates to:
  /// **'Automatico'**
  String get lookPhone;

  /// No description provided for @lookLight.
  ///
  /// In it, this message translates to:
  /// **'Chiaro'**
  String get lookLight;

  /// No description provided for @lookDark.
  ///
  /// In it, this message translates to:
  /// **'Scuro'**
  String get lookDark;

  /// No description provided for @votesCopy.
  ///
  /// In it, this message translates to:
  /// **'Copia dei voti'**
  String get votesCopy;

  /// No description provided for @votesPrivateAccount.
  ///
  /// In it, this message translates to:
  /// **'I tuoi voti li vedi solo tu: sono {where} e nel tuo account.'**
  String votesPrivateAccount(Object where);

  /// No description provided for @votesPrivate.
  ///
  /// In it, this message translates to:
  /// **'I tuoi voti li vedi solo tu e restano {where}.'**
  String votesPrivate(Object where);

  /// No description provided for @copyWhyWeb.
  ///
  /// In it, this message translates to:
  /// **'Salva una copia ogni tanto: se cambi browser o PC, o cancelli i dati del sito, la ripristini da qui. Va bene anche la copia fatta con l’app sul telefono o con la vecchia versione web.'**
  String get copyWhyWeb;

  /// No description provided for @copyWhyPhone.
  ///
  /// In it, this message translates to:
  /// **'Salva una copia ogni tanto (su Drive, per email…): se cambi telefono o reinstalli l’app la ripristini da qui. Va bene anche la copia fatta con la versione web.'**
  String get copyWhyPhone;

  /// No description provided for @restore.
  ///
  /// In it, this message translates to:
  /// **'Ripristina'**
  String get restore;

  /// No description provided for @cantOpenFiles.
  ///
  /// In it, this message translates to:
  /// **'Non riesco ad aprire i file: {err}'**
  String cantOpenFiles(Object err);

  /// No description provided for @restoreAsk.
  ///
  /// In it, this message translates to:
  /// **'Ripristinare la copia?'**
  String get restoreAsk;

  /// No description provided for @restoreText.
  ///
  /// In it, this message translates to:
  /// **'La copia ha {n, plural, =1{1 voto} other{{n} voti}} e prende il posto dei {now} che hai ora {where}.'**
  String restoreText(int n, Object now, Object where);

  /// No description provided for @restoredNotSaved.
  ///
  /// In it, this message translates to:
  /// **'Copia letta ma non salvata {where}: libera un po’ di spazio e ripristinala di nuovo.'**
  String restoredNotSaved(Object where);

  /// No description provided for @restored.
  ///
  /// In it, this message translates to:
  /// **'Ripristinati {n, plural, =1{1 voto} other{{n} voti}}.'**
  String restored(int n);

  /// No description provided for @iconNoteWeb.
  ///
  /// In it, this message translates to:
  /// **'Cambia anche l’icona nella scheda del browser.'**
  String get iconNoteWeb;

  /// No description provided for @iconNotePhone.
  ///
  /// In it, this message translates to:
  /// **'Cambia anche l’icona di CNV sul telefono, quando esci dall’app.'**
  String get iconNotePhone;

  /// No description provided for @coloursOnlyHere.
  ///
  /// In it, this message translates to:
  /// **'Valgono solo {where}. {note}'**
  String coloursOnlyHere(Object where, Object note);

  /// No description provided for @themeLabel.
  ///
  /// In it, this message translates to:
  /// **'Tema {name}'**
  String themeLabel(Object name);

  /// No description provided for @themeName.
  ///
  /// In it, this message translates to:
  /// **'{id, select, sipario{Sipario} viola{Viola} notte{Notte} neon{Neon} smeraldo{Smeraldo} ghiaccio{Ghiaccio} ottone{Ottone} pellicola{Pellicola} other{}}'**
  String themeName(String id);

  /// No description provided for @downloadHow.
  ///
  /// In it, this message translates to:
  /// **'Quando il download finisce, apri il file e tocca Aggiorna. Se Android lo chiede, permetti l’installazione dal browser. I tuoi voti restano.'**
  String get downloadHow;

  /// No description provided for @cantOpenBrowser.
  ///
  /// In it, this message translates to:
  /// **'Non riesco ad aprire il browser. Scarica la versione da {page}'**
  String cantOpenBrowser(Object page);

  /// No description provided for @newVersion.
  ///
  /// In it, this message translates to:
  /// **'È uscita la versione {version} di CNV'**
  String newVersion(Object version);

  /// No description provided for @notNow.
  ///
  /// In it, this message translates to:
  /// **'Non ora'**
  String get notNow;

  /// No description provided for @download.
  ///
  /// In it, this message translates to:
  /// **'Scarica'**
  String get download;

  /// No description provided for @information.
  ///
  /// In it, this message translates to:
  /// **'Informazioni'**
  String get information;

  /// No description provided for @downloadVersion.
  ///
  /// In it, this message translates to:
  /// **'Scarica la versione {version}'**
  String downloadVersion(Object version);

  /// No description provided for @infoSubtitle.
  ///
  /// In it, this message translates to:
  /// **'TMDB, siti dei cinema, licenze'**
  String get infoSubtitle;

  /// No description provided for @independent.
  ///
  /// In it, this message translates to:
  /// **'CNV è un’app indipendente: i cinema non la gestiscono e non l’hanno approvata. Gli orari vengono dai loro siti: prima di uscire controllali lì.'**
  String get independent;

  /// No description provided for @tmdbCredit.
  ///
  /// In it, this message translates to:
  /// **'Locandine, trame e cast vengono da TMDB. This application uses TMDB and the TMDB APIs but is not endorsed, certified, or otherwise approved by TMDB.'**
  String get tmdbCredit;

  /// No description provided for @versionLatest.
  ///
  /// In it, this message translates to:
  /// **'Versione {version}, l’ultima uscita'**
  String versionLatest(Object version);

  /// No description provided for @version.
  ///
  /// In it, this message translates to:
  /// **'Versione {version}'**
  String version(Object version);

  /// No description provided for @checking.
  ///
  /// In it, this message translates to:
  /// **'Controllo…'**
  String get checking;

  /// No description provided for @checkUpdate.
  ///
  /// In it, this message translates to:
  /// **'Controlla se c’è una versione nuova'**
  String get checkUpdate;

  /// No description provided for @licences.
  ///
  /// In it, this message translates to:
  /// **'Licenze'**
  String get licences;

  /// No description provided for @userCode.
  ///
  /// In it, this message translates to:
  /// **'Codice utente: {id}'**
  String userCode(Object id);

  /// No description provided for @copyUserCode.
  ///
  /// In it, this message translates to:
  /// **'Copia il codice utente'**
  String get copyUserCode;

  /// No description provided for @userCodeCopied.
  ///
  /// In it, this message translates to:
  /// **'Codice utente copiato.'**
  String get userCodeCopied;

  /// No description provided for @leftVotesStay.
  ///
  /// In it, this message translates to:
  /// **'Sei uscito, ma i voti restano {where}: le ultime modifiche non sono ancora nell’account e non c’è spazio per metterle da parte.'**
  String leftVotesStay(Object where);

  /// No description provided for @deletedVotesStay.
  ///
  /// In it, this message translates to:
  /// **'Account eliminato, ma {where} non sono riuscito a cancellare i voti: libera un po’ di spazio e {how}.'**
  String deletedVotesStay(Object where, Object how);

  /// No description provided for @clearSiteDo.
  ///
  /// In it, this message translates to:
  /// **'cancella i dati del sito'**
  String get clearSiteDo;

  /// No description provided for @clearAppDo.
  ///
  /// In it, this message translates to:
  /// **'cancella i dati di CNV dalle impostazioni'**
  String get clearAppDo;

  /// No description provided for @filmsToExport.
  ///
  /// In it, this message translates to:
  /// **'film da esportare'**
  String get filmsToExport;

  /// No description provided for @markExported.
  ///
  /// In it, this message translates to:
  /// **'Segnali come esportati'**
  String get markExported;

  /// No description provided for @cancel.
  ///
  /// In it, this message translates to:
  /// **'Annulla'**
  String get cancel;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
