// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get onThisBrowser => 'in questo browser';

  @override
  String get onThisPhone => 'su questo telefono';

  @override
  String get inBrowser => 'nel browser';

  @override
  String get onPhone => 'sul telefono';

  @override
  String get deleteStoppedSignedOut =>
      'Mi sono fermato: nel frattempo sei uscito dall’account. Per eliminarlo rientra e riprova.';

  @override
  String get deleteStoppedOther =>
      'Mi sono fermato: nel frattempo è entrato un altro account. Per eliminare quello di prima rientra e riprova.';

  @override
  String get reauthNeeded => 'Per sicurezza conferma di nuovo chi sei.';

  @override
  String get signInUnavailable =>
      'L\'accesso non è disponibile in questa versione.';

  @override
  String get googleNoPermission =>
      'Google non ha dato il permesso di accesso. Riprova.';

  @override
  String googleFailed(Object code) {
    return 'Accesso con Google non riuscito ($code). Riprova.';
  }

  @override
  String get phoneReleasesFailed =>
      'Il telefono non ha potuto registrare le uscite locali.';

  @override
  String get deleteCancelled =>
      'Conferma annullata: l’account non è stato eliminato.';

  @override
  String dataNotDeleted(Object code) {
    return 'Dati non cancellati ($code). Controlla la connessione e riprova.';
  }

  @override
  String get errInvalidEmail => 'L’indirizzo email non è valido.';

  @override
  String get errUserDisabled => 'Questo account è stato disattivato.';

  @override
  String get errWrongPassword => 'Email o password sbagliate.';

  @override
  String get errEmailInUse =>
      'Esiste già un account con questa email: accedi, o recupera la password.';

  @override
  String get errWeakPassword =>
      'La password è troppo debole: usane una di almeno 6 caratteri.';

  @override
  String get errTooMany =>
      'Troppi tentativi: aspetta qualche minuto e riprova.';

  @override
  String get errOffline => 'Senza connessione: riprova quando sei online.';

  @override
  String get errOtherProvider =>
      'Questa email ha già un account con un altro modo di accesso: usa quello.';

  @override
  String get errPopupBlocked =>
      'Il browser ha bloccato la finestra di Google: permetti le finestre di questo sito e riprova.';

  @override
  String get errDomain =>
      'Questo indirizzo non è autorizzato per l’accesso: va aggiunto nella console di Firebase.';

  @override
  String errSignIn(Object code) {
    return 'Accesso non riuscito ($code).';
  }

  @override
  String get requestsChanged =>
      'Riprova: l’elenco delle richieste era cambiato.';

  @override
  String get notGiven => 'Non indicato';

  @override
  String get genreUnknown => 'Non noto';

  @override
  String get updateCheckFailed =>
      'Non riesco a controllare se ci sono versioni nuove.';

  @override
  String get lessThanKm => 'meno di 1 km';

  @override
  String get notifyNotOnHere =>
      'Su questo telefono le notifiche non sono ancora attive: scegli di nuovo quali vuoi.';

  @override
  String get notifyCantTurnOn =>
      'Non riesco ad attivare le notifiche. Controlla la connessione e riprova.';

  @override
  String get notifyNoToken =>
      'Il telefono non ha dato il codice per le notifiche.';

  @override
  String get notifyNoPermission =>
      'Android non ha dato il permesso: attiva le notifiche di CNV dalle impostazioni del telefono, poi riprova.';

  @override
  String get choiceNotSavedOnline =>
      'Non riesco a salvare la scelta. Controlla la connessione e riprova.';

  @override
  String get notifyAll => 'Tutti i film nuovi';

  @override
  String notifyMine(Object V) {
    return 'Solo i miei $V';
  }

  @override
  String get notifyNone => 'Nessuna';

  @override
  String outTodayOne(Object title) {
    return '🎬 Esce oggi: $title';
  }

  @override
  String outTodayMany(Object n) {
    return '🎬 Escono oggi $n film';
  }

  @override
  String get voteWant => 'Voglio vederlo';

  @override
  String get voteMaybe => 'Indeciso';

  @override
  String get voteSeen => 'Visto';

  @override
  String get notVotesCopy => 'Il file non è una copia dei voti.';

  @override
  String get accountNoAnswer =>
      'L’account non risponde: esci, rientra e riprova.';

  @override
  String get cantSetAside =>
      'Non riesco a mettere da parte i voti dell’altro account. Libera un po’ di spazio e riprova.';

  @override
  String get cantReachAccount =>
      'Non riesco a raggiungere l’account. Controlla la connessione e riprova.';

  @override
  String get changesNotSent =>
      'Le ultime modifiche non sono arrivate all’account.';

  @override
  String get partBeforeSix => 'Prima delle 18';

  @override
  String get partSixToNine => 'Dalle 18 alle 21';

  @override
  String get partAfterNine => 'Dalle 21 in poi';

  @override
  String get tabNow => 'In sala';

  @override
  String get tabSoon => 'In uscita';

  @override
  String get tabWatchlist => 'Watchlist';

  @override
  String get tabSeen => 'Visti';

  @override
  String get tabProfile => 'Profilo';

  @override
  String get loadingShowtimes => 'Scarico gli orari dei cinema';

  @override
  String get refreshData => 'Aggiorna i dati';

  @override
  String get loadingData => 'Scarico i dati…';

  @override
  String get noData => 'Nessun dato';

  @override
  String dataUpdated(Object day, Object month, Object h, Object m) {
    return 'Dati aggiornati il $day/$month alle $h:$m';
  }

  @override
  String offlineCopy(Object day, Object month) {
    return 'Senza connessione · copia del $day/$month';
  }

  @override
  String get dataYesterday => 'Dati di ieri · ↻';

  @override
  String dataDaysAgo(Object days) {
    return 'Dati di $days giorni fa · ↻';
  }

  @override
  String get noDataTitle => 'NESSUN DATO';

  @override
  String get noDataText =>
      'Non riesco a scaricare i dati.\nControlla la connessione e riprova.';

  @override
  String get retrying => 'Riprovo…';

  @override
  String get retry => 'Riprova';

  @override
  String votesNotSaved(Object where) {
    return 'Voti non salvati $where\nLibera un po’ di spazio, poi cambia di nuovo un voto.';
  }

  @override
  String onTheMap(Object n, Object name) {
    return '$n, $name sulla mappa';
  }

  @override
  String get yourPosition => 'La tua posizione';

  @override
  String get outToday => 'Esce oggi';

  @override
  String checkConnection(Object what) {
    return '$what Controlla la connessione e riprova.';
  }

  @override
  String get requestNeedsName => 'Scrivi il nome del cinema.';

  @override
  String get requestNeedsTown => 'Scrivi in che paese si trova.';

  @override
  String get requestBadLink =>
      'Il link non è valido. Puoi anche lasciarlo vuoto.';

  @override
  String get requestSent => 'Richiesta mandata. Grazie!';

  @override
  String get requestNotSent => 'Richiesta non mandata.';

  @override
  String get missingCinema => 'Manca un cinema?';

  @override
  String get requestIntro =>
      'Dicci quale: se il suo sito si può leggere, lo aggiungiamo.';

  @override
  String get requestAccountOff =>
      'Per chiederlo serve l’account, che ora non è disponibile.';

  @override
  String get requestNeedsAccount =>
      'Per mandare una richiesta serve l’account.';

  @override
  String get signIn => 'Accedi';

  @override
  String get requestConfirmEmail =>
      'Prima conferma la tua email: trovi come fare in Profilo.';

  @override
  String get requestsNotLoaded =>
      'Le tue richieste non si caricano: controlla la connessione. Quello che hai scritto resta qui.';

  @override
  String get requestsLoading => 'Carico le tue richieste…';

  @override
  String requestsFull(Object max) {
    return 'Hai già $max richieste: per mandarne un’altra ritirane una.';
  }

  @override
  String get fieldName => 'Nome';

  @override
  String get fieldNameHint => 'Cinema Moderno';

  @override
  String get fieldTown => 'Paese';

  @override
  String get fieldLink => 'Link del sito, se lo conosci';

  @override
  String get oneMoment => 'Un momento…';

  @override
  String get sendRequest => 'Manda la richiesta';

  @override
  String get requestWhoReads =>
      'La richiesta resta nel tuo account e la legge chi gestisce CNV.';

  @override
  String get yourRequests => 'Le tue richieste';

  @override
  String get requestTakenBack => 'Richiesta ritirata.';

  @override
  String get requestNotTakenBack => 'Richiesta non ritirata.';

  @override
  String get takeBack => 'Ritira';

  @override
  String takeBackOf(Object name) {
    return 'Ritira la richiesta di $name';
  }

  @override
  String get today => 'Oggi';

  @override
  String get cinemaPageFailed => 'Non riesco ad aprire la pagina del cinema';

  @override
  String get event => 'Evento';

  @override
  String nameWithOldTimes(Object name) {
    return '$name';
  }

  @override
  String sitesNotAnswering(Object names, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'i loro orari',
      one: 'i suoi orari',
    );
    return '⚠️ All\'ultimo aggiornamento non ha risposto il sito di $names: $_temp0 potrebbero essere cambiati. Controlla sul sito del cinema prima di andare.';
  }

  @override
  String get screen => 'Sala';

  @override
  String showLabel(Object time, Object place) {
    return 'Spettacolo delle $time, $place';
  }

  @override
  String nameTimesOf(Object name, Object day) {
    return '$name (orari del $day)';
  }

  @override
  String showLabelEnds(Object time) {
    return 'finisce verso le $time';
  }

  @override
  String get showLabelOriginal => '';

  @override
  String showLabelAge(Object age) {
    return 'dai $age anni';
  }

  @override
  String get showLabelOpens => '';

  @override
  String get crashLabel =>
      'Qualcosa è andato storto. Riavviare l’app di solito risolve.';

  @override
  String get crashTitle => 'QUALCOSA È ANDATO STORTO';

  @override
  String get crashText => 'Riavvia l’app: di solito basta.';

  @override
  String fileFailed(Object err) {
    return 'Non riesco a preparare il file: $err';
  }

  @override
  String get importedAsk => 'Hai importato il file?';

  @override
  String get importedText =>
      'I film segnati come importati non finiscono nel prossimo file per Letterboxd.';

  @override
  String get notYet => 'Non ancora';

  @override
  String get yesImported => 'Sì, importati';

  @override
  String get stepDownload => 'Scarica il file CSV';

  @override
  String get stepImport => 'Importalo su Letterboxd';

  @override
  String get stepDoneNote => 'Così non finiscono nel prossimo file.';

  @override
  String get importedThem => 'Li ho importati';

  @override
  String noTmdbMatch(int n, Object titles) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n film senza abbinamento TMDB non sono nel file: $titles. Sistemali dalla versione di CNV sul PC.',
      one:
          '1 film senza abbinamento TMDB non è nel file: $titles. Sistemalo dalla versione di CNV sul PC.',
    );
    return '$_temp0';
  }

  @override
  String get searchTitle => 'Cerca un titolo';

  @override
  String get clear => 'Cancella';

  @override
  String get filters => 'Filtri';

  @override
  String get tapToClose => 'Tocca per chiudere';

  @override
  String get close => 'Chiudi';

  @override
  String get removeVote => 'Togli il voto';

  @override
  String seenOn(Object when) {
    return 'Visto il $when';
  }

  @override
  String seenDot(Object when) {
    return 'Visto · $when';
  }

  @override
  String todayAt(Object times) {
    return 'oggi $times';
  }

  @override
  String get whereSeenTitle => 'DOVE L\'HAI VISTO?';

  @override
  String whereSeenFilm(Object title) {
    return 'Dove hai visto $title?';
  }

  @override
  String get whereSeenHint =>
      'Tocca il cinema: lo salvo con la data di oggi. Puoi correggere tutto in Visti.';

  @override
  String get skipCinema => 'Salta, senza cinema';

  @override
  String get noneShowing => 'Nessun film in programmazione.';

  @override
  String filmCount(int n) {
    return '$n film';
  }

  @override
  String get allFilms => 'Tutti i film';

  @override
  String get clearFilters => 'Togli filtri';

  @override
  String get vote => 'Voto';

  @override
  String get voteAny => 'Tutti';

  @override
  String get voteNone => 'Da votare';

  @override
  String get time => 'Orario';

  @override
  String get timeAny => 'A qualsiasi ora';

  @override
  String get cinema => 'Cinema';

  @override
  String get allCinemas => 'Tutti i cinema';

  @override
  String get genre => 'Genere';

  @override
  String get allGenres => 'Tutti i generi';

  @override
  String get onlyOriginal => 'Solo V.O.';

  @override
  String showFilms(int n) {
    return 'Mostra $n film';
  }

  @override
  String get tomorrow => 'Domani';

  @override
  String get noMoreToday => 'nessun altro spettacolo oggi';

  @override
  String get noShows => 'nessuno spettacolo';

  @override
  String filmsInCinemas(int n, int cinemas) {
    return '$n film in $cinemas cinema';
  }

  @override
  String dayInCinemas(Object when) {
    return '$when in sala';
  }

  @override
  String get noneWithFilters => 'Nessun film in sala con questi filtri.';

  @override
  String get comingSoonUpper => 'IN USCITA';

  @override
  String get openFilm => 'Apri la scheda del film';

  @override
  String inCinemasSince(Object day) {
    return 'In sala dal $day';
  }

  @override
  String nextShows(Object day) {
    return 'PROSSIMI SPETTACOLI: $day';
  }

  @override
  String alsoComing(Object names) {
    return 'In arrivo anche: $names';
  }

  @override
  String noLongerShowing(Object n) {
    return 'Non più in programmazione ($n)';
  }

  @override
  String get noLongerText =>
      'Spariti dai siti dei cinema, in attesa di essere segnati come usciti';

  @override
  String lastSeenShowing(Object last, Object day) {
    return 'Visto l\'ultima volta $last · uscito dalle sale dal $day se non ricompare';
  }

  @override
  String fromDayBrackets(Object day) {
    return ' (dal $day)';
  }

  @override
  String get announced => 'I film annunciati dai cinema';

  @override
  String get noneComing => 'Nessun film in uscita al momento.';

  @override
  String get noneComingTitle => 'Nessun film in uscita con questo titolo.';

  @override
  String get dateTbd => 'Data da definire';

  @override
  String get list => 'Elenco';

  @override
  String get calendar => 'Calendario';

  @override
  String fromDay(Object day) {
    return 'Dal $day';
  }

  @override
  String get dateTbdSmall => 'data da definire';

  @override
  String fromDaySmall(Object day, Object month) {
    return 'dal $day/$month';
  }

  @override
  String get previousMonth => 'Mese precedente';

  @override
  String get nextMonth => 'Mese successivo';

  @override
  String get noneThisMonth => 'Nessun film in uscita questo mese.';

  @override
  String comingFrom(Object day) {
    return 'In uscita dal $day';
  }

  @override
  String get comingTbd => 'In uscita, data da definire';

  @override
  String leftOn(Object day) {
    return 'Uscito dalle sale il $day';
  }

  @override
  String get neverArrived => 'Non è arrivato in sala';

  @override
  String get notInYours => 'Non nei tuoi cinema';

  @override
  String get director => 'Regia';

  @override
  String get castWith => 'Con';

  @override
  String get noShowsInYours =>
      'Nessuno spettacolo nei tuoi cinema.\nLi scegli in Profilo.';

  @override
  String get onCinemaSites => 'Sui siti dei cinema';

  @override
  String get onCinemaSitesText =>
      'La scheda del film sul sito di ogni cinema che lo proietta o lo annuncia.';

  @override
  String get film => 'Film';

  @override
  String get share => 'Condividi';

  @override
  String get tmdbPage => 'Scheda su TMDB';

  @override
  String get shows => 'Spettacoli';

  @override
  String get tapTime =>
      'Tocca un orario per aprire la pagina d\'acquisto sul sito del cinema.';

  @override
  String get alsoComingTo => 'In arrivo anche al ';

  @override
  String get comingTo => 'In arrivo al ';

  @override
  String noShowsLeaving(Object day) {
    return 'Nessuno spettacolo in programma.\nEsce dalle sale il $day se non ricompare.';
  }

  @override
  String get noShowsPlanned => 'Nessuno spettacolo in programma.';

  @override
  String get less => 'Meno';

  @override
  String get more => 'Altro';

  @override
  String get cinemaSite => 'Sito del cinema';

  @override
  String get siteNoShows =>
      'Il sito del cinema non ha spettacoli in programma.';

  @override
  String get tapTimeOpens =>
      'Tocca un orario: si apre la pagina d’acquisto sul sito del cinema.';

  @override
  String noMoreHere(Object day) {
    return 'Oggi non ci sono altri spettacoli: ecco quelli di $day.';
  }

  @override
  String get comingHere => 'In arrivo qui';

  @override
  String get comingHereText =>
      'I film che questo cinema proietterà o annuncia.';

  @override
  String filmsLeftToday(int n) {
    return '$n film ancora oggi';
  }

  @override
  String get cinemaUpper => 'CINEMA';

  @override
  String get chooseShows =>
      'Scegli quali spettacoli vedere. Con › apri la pagina del cinema.';

  @override
  String cinemaCount(int n) {
    return '$n cinema';
  }

  @override
  String get showShows => 'Mostra gli spettacoli';

  @override
  String pageOf(Object name) {
    return 'Pagina di $name';
  }

  @override
  String get watchlistText =>
      'Film usciti dalle sale che volevi vedere, da aggiungere alla watchlist di Letterboxd.';

  @override
  String get watchlistNote => 'usciti dalle sale, non ancora visti';

  @override
  String get csvForLetterboxd => 'Scarica CSV per Letterboxd';

  @override
  String get watchlistImport =>
      'Nella tua watchlist, con l’importazione da CSV.';

  @override
  String get onlyInOff => 'Sono solo nei cinema che hai spento in Profilo.';

  @override
  String alreadyExported(Object n) {
    return 'Già esportati ($n)';
  }

  @override
  String exportedOn(Object when) {
    return 'esportato $when';
  }

  @override
  String get exportAgain => 'Esporta di nuovo';

  @override
  String get nothingToExport => 'Nessun film da esportare per ora.';

  @override
  String get nothingToExportText =>
      'Quando un film che vuoi vedere, o su cui sei indeciso, esce da tutte le sale, apparirà qui.';

  @override
  String get toExport => 'Da esportare';

  @override
  String get seenUpper => 'VISTI';

  @override
  String get noneSeen => 'Nessun film visto per ora.';

  @override
  String get noneSeenText =>
      'Quando vedi un film al cinema, segnalo con l’occhio.';

  @override
  String get seenText =>
      'I film che hai visto, con giorno e cinema. Da qui vanno nel diario di Letterboxd.';

  @override
  String get filmsForDiary => 'film per il diario';

  @override
  String get diaryNote => 'con il giorno in cui li hai visti';

  @override
  String get csvForDiary => 'Scarica CSV per il diario';

  @override
  String get diaryImport =>
      'Impostazioni → Importa ed esporta → Importa i tuoi dati.';

  @override
  String get markImported => 'Segnali come importati';

  @override
  String get editHere => 'giorno e cinema si correggono qui';

  @override
  String get whenSeen => 'Quando l\'hai visto?';

  @override
  String get whereSeen => 'Dove l\'hai visto?';

  @override
  String get dayAsk => 'Giorno?';

  @override
  String get cinemaAsk => 'Cinema?';

  @override
  String get inDiary => 'Nel diario di Letterboxd';

  @override
  String get inNextFile => 'Nel prossimo file per il diario';

  @override
  String get noTmdb => 'Senza abbinamento TMDB';

  @override
  String get filmsSeen => 'film visti';

  @override
  String get thisMonth => 'questo mese';

  @override
  String get topCinema => 'cinema più frequentato';

  @override
  String get topGenre => 'Genere più visto';

  @override
  String get statistics => 'Statistiche';

  @override
  String get perMonth => 'Per mese';

  @override
  String get perCinema => 'Per cinema';

  @override
  String get perGenre => 'Per genere';

  @override
  String somethingWrong(Object err) {
    return 'Qualcosa non ha funzionato: $err';
  }

  @override
  String get signOutAsk => 'Uscire dall’account?';

  @override
  String signOutText(Object where, Object unsent) {
    return 'I voti, i film visti e quello che hai portato su Letterboxd restano nell’account e spariscono $where. Li ritrovi quando rientri.$unsent';
  }

  @override
  String get signOutUnsent => '';

  @override
  String signOutNotLinked(Object where) {
    return 'I voti restano $where: non sono collegati a questo account.';
  }

  @override
  String get signOut => 'Esci';

  @override
  String get deleteAsk => 'Eliminare l’account?';

  @override
  String deleteText(Object votes) {
    return 'Cancello da Firebase i tuoi voti, i film visti, i cinema chiesti, i telefoni registrati per le notifiche e l’account stesso. Non si può annullare. $votes';
  }

  @override
  String deleteVotesGone(Object where) {
    return 'I voti spariscono anche $where: se vuoi tenerli, salva prima una copia. La ripristini da Profilo, “Copia dei voti”.';
  }

  @override
  String deleteVotesStay(Object where) {
    return 'I voti $where restano: non sono collegati a questo account.';
  }

  @override
  String get saveCopy => 'Salva una copia';

  @override
  String get delete => 'Elimina';

  @override
  String get accountDeleted => 'Account eliminato.';

  @override
  String get confirmWho => 'Conferma chi sei';

  @override
  String get confirm => 'Conferma';

  @override
  String confirmPassword(Object email) {
    return 'Per sicurezza scrivi di nuovo la password di $email.';
  }

  @override
  String get password => 'Password';

  @override
  String get showPassword => 'Mostra la password';

  @override
  String get hidePassword => 'Nascondi la password';

  @override
  String get noAccount => 'Senza account';

  @override
  String votesStay(Object where) {
    return 'I voti restano $where';
  }

  @override
  String signInUnavailableHere(Object where) {
    return 'L\'accesso non è disponibile $where.';
  }

  @override
  String signInWhy(Object why) {
    return '$why CNV funziona anche senza.';
  }

  @override
  String get signInWhyWeb => '';

  @override
  String get signInWhyPhone => '';

  @override
  String get signInGoogle => 'Accedi con Google';

  @override
  String get signInEmail => 'Accedi con email e password';

  @override
  String confirmEmailSent(Object email) {
    return 'Ti ho mandato un’email di conferma a $email. Apri il link che contiene (guarda anche nello spam), poi torna qui e tocca “Ho confermato”.';
  }

  @override
  String get emailNotConfirmed => 'L’email non risulta ancora confermata.';

  @override
  String get iConfirmed => 'Ho confermato';

  @override
  String get emailSentAgain => 'Email di conferma mandata di nuovo.';

  @override
  String get sendEmailAgain => 'Rimanda l’email';

  @override
  String get checkingAccount => 'Controllo l’account…';

  @override
  String get accountRefused =>
      'Firebase non accetta ancora questo account: esci, rientra e tocca “Riprova”.';

  @override
  String get cantCheckAccount =>
      'Non riesco a controllare l’account. Controlla la connessione e riprova.';

  @override
  String get deleteAccount => 'Elimina l’account';

  @override
  String get badEmail => 'Scrivi un indirizzo email valido.';

  @override
  String get shortPassword => 'La password deve avere almeno 6 caratteri.';

  @override
  String get emailFirst =>
      'Scrivi prima la tua email, poi tocca di nuovo “Password dimenticata?”.';

  @override
  String get resetSent =>
      'Ti ho mandato un’email per scegliere una nuova password.';

  @override
  String get signInTitle => 'Accedi · CNV';

  @override
  String get createAccountUpper => 'CREA UN ACCOUNT';

  @override
  String get signInUpper => 'ACCEDI';

  @override
  String get createAccount => 'Crea un account';

  @override
  String signInIntro(Object device) {
    return 'Con l’account i voti si salvano anche online e li ritrovi su un altro $device.';
  }

  @override
  String get aDevice => '';

  @override
  String get aPhone => '';

  @override
  String get orWithEmail => 'oppure con email';

  @override
  String get haveAccount => 'Ho già un account';

  @override
  String get iAmNew => 'Sono nuovo';

  @override
  String get email => 'Email';

  @override
  String get emailHint => 'nome@esempio.it';

  @override
  String get sixCharacters => 'Almeno 6 caratteri';

  @override
  String get createTheAccount => 'Crea l’account';

  @override
  String get confirmEmailNote =>
      'Ti arriva un’email di conferma: l’account vale solo dopo aver aperto il suo link.';

  @override
  String get forgotPassword => 'Password dimenticata?';

  @override
  String get linkingVotes => 'Collego i tuoi voti all’account…';

  @override
  String votesSavedOffline(Object where) {
    return 'Voti salvati $where: arrivano all’account appena c’è connessione.';
  }

  @override
  String get votesInAccount => 'I tuoi voti sono salvati anche nell’account.';

  @override
  String get votesNotArriving => 'I voti non arrivano all’account.';

  @override
  String get linkAgain => 'Riprova a collegare i voti';

  @override
  String get notifications => 'Notifiche';

  @override
  String get needsAccount => 'Serve l’account';

  @override
  String get thereIsProblem => 'C’è un problema';

  @override
  String notificationsText(Object V) {
    return 'Quando arrivano film nuovi nei cinema che segui. Con “Solo i miei $V” solo quelli segnati $V.';
  }

  @override
  String lastDaysTitle(Object V) {
    return 'Ultimi giorni dei miei $V';
  }

  @override
  String lastDaysText(Object V) {
    return 'Un avviso quando un film segnato $V sta per lasciare tutti i cinema.';
  }

  @override
  String get myCinemas => 'I miei cinema';

  @override
  String allOf(Object n) {
    return 'Tutti e $n';
  }

  @override
  String someOf(Object n, Object total) {
    return '$n su $total';
  }

  @override
  String get keepOrder => 'Tieni quest’ordine?';

  @override
  String get byDistance => 'Per distanza';

  @override
  String get alphabetical => 'Alfabetico';

  @override
  String get keepOrderText =>
      'Ora i cinema sono dal più vicino a te. Se scegli “Per distanza” li trovi sempre così: CNV legge la posizione quando apri questa pagina. Puoi cambiare idea quando vuoi.';

  @override
  String choiceNotSaved(Object where) {
    return 'Scelta non salvata $where: libera un po’ di spazio e riprova.';
  }

  @override
  String get whichCinemasUpper => 'QUALI CINEMA SEGUI?';

  @override
  String get myCinemasUpper => 'I MIEI CINEMA';

  @override
  String get whichCinemas => 'Quali cinema segui?';

  @override
  String get continueLabel => 'Continua';

  @override
  String get save => 'Salva';

  @override
  String get onlyTheirShows =>
      'Vedi solo i loro spettacoli. Li cambi quando vuoi in Profilo.';

  @override
  String get offCinemas =>
      'Dei cinema spenti non vedi spettacoli e annunci, e non ricevi notifiche. I tuoi voti restano. Almeno uno deve essere acceso.';

  @override
  String get mapNotLoading =>
      'La mappa non si carica: controlla la connessione.';

  @override
  String get youAreFar => 'Sei lontano: per ora CNV copre Cosenza e Rende.';

  @override
  String get nearestFirst =>
      'Dal più vicino a te, in linea d’aria. La posizione è approssimativa.';

  @override
  String get alphabeticalNote =>
      'In ordine alfabetico. Le distanze sono in linea d’aria e approssimative.';

  @override
  String get useAlphabetical => 'Usa l’ordine alfabetico';

  @override
  String get sortByDistance => 'Ordina per distanza';

  @override
  String get findingPosition => 'Cerco la posizione…';

  @override
  String get useMyPosition => 'Usa la mia posizione';

  @override
  String get noPosition =>
      'Senza la posizione i cinema restano in ordine di nome.';

  @override
  String get browserNoPosition =>
      'Il browser non dà la posizione a CNV. Puoi permetterla dalle impostazioni del sito.';

  @override
  String get phoneNoPosition =>
      'CNV non ha il permesso per la posizione. Puoi darlo dalle impostazioni del telefono.';

  @override
  String get positionOff =>
      'La posizione del telefono è spenta. Accendila e riprova.';

  @override
  String get positionUnavailable =>
      'La posizione non arriva. Riprova tra poco, o scegli dall’elenco.';

  @override
  String get openSettings => 'Apri le impostazioni';

  @override
  String positionWhy(Object where) {
    return 'Serve solo a ordinarli per distanza. Resta $where.';
  }

  @override
  String privacyNoAccount(Object where) {
    return 'I voti, i film visti e quello che hai portato su Letterboxd restano solo $where. CNV scarica i programmi dei cinema e le locandine (da TMDB), ma non manda niente di tuo.';
  }

  @override
  String get privacyPositionTitle => 'Posizione e mappa';

  @override
  String privacyPosition(Object where) {
    return 'La posizione è facoltativa: CNV la legge quando tocchi “Usa la mia posizione” e, se scegli l’ordine per distanza, quando apri “I miei cinema”. Lo fa solo con l’app aperta e in modo approssimativo (circa 1 km). Serve a ordinare i cinema per distanza. Resta $where, non viene salvata e non arriva a CNV. Le immagini della mappa vengono dai server di OpenStreetMap, che vedono il tuo indirizzo IP e la zona di mappa che guardi, non la tua posizione.';
  }

  @override
  String get privacyAccountTitle => 'Con l’account';

  @override
  String privacyAccount(Object where, Object where2) {
    return 'L’account usa Firebase, un servizio di Google. Lì sono salvati: la tua email (e il nome, se entri con Google), i tuoi voti, i film visti con giorno e cinema, cosa hai già portato su Letterboxd, i cinema che non segui, quelli che chiedi di aggiungere, la scelta delle notifiche e un codice per ogni telefono dove le hai attivate, con la sua lingua. Quando esci, i voti spariscono $where e restano nell’account. Le modifiche non ancora arrivate all’account restano da parte $where2, finché non rientri.';
  }

  @override
  String get privacyWhoTitle => 'Chi vede i tuoi dati';

  @override
  String get privacyWho =>
      'Nell’app nessun altro: ogni account legge e scrive solo i suoi dati. Chi gestisce CNV ha però accesso alla console di Firebase, dove i dati si potrebbero vedere: non li guarda, non li condivide e non li usa per altro. Fanno eccezione le richieste di “Manca un cinema?” (nome, paese e link): chi gestisce CNV le legge per decidere quali cinema aggiungere, senza guardare chi le ha mandate.';

  @override
  String get privacyNotifications =>
      'Se attivi le notifiche dei film nuovi, su Android CNV programma “Esce oggi” per la mezzanotte del primo spettacolo. Per evitare doppioni salva su Firebase, per ogni telefono, i codici dei film e le date degli avvisi programmati. Il programma su GitHub legge questi dati, le tue scelte, i tuoi voti e i codici dei telefoni. Ti manda le altre novità e, se li hai chiesti, gli ultimi giorni dei film che vuoi vedere. Non salva questi dati altrove e non scrive nel registro né la tua email né i tuoi voti.';

  @override
  String get privacyNotTitle => 'Cosa non fa';

  @override
  String get privacyNot =>
      'Niente pubblicità, niente statistiche su come usi l’app, niente dati venduti o dati a terzi oltre a Google (Firebase) e GitHub, che servono per far funzionare account e notifiche, e a OpenStreetMap per la mappa.';

  @override
  String get privacyDeleteTitle => 'Cancellare i dati';

  @override
  String privacyDelete(
    Object delete,
    Object where,
    Object web,
    Object how,
    Object page,
  ) {
    return 'Nella pagina Profilo, con l’account aperto, “Elimina l’account” cancella da Firebase i tuoi voti, i cinema chiesti, i telefoni registrati e l’account stesso; se qualcosa resta indietro, la pulizia notturna su GitHub lo cancella, di solito entro un giorno. Puoi chiedere la cancellazione anche senza l’app, dalla pagina $delete. Eliminando l’account da qui, i suoi voti spariscono anche $where; su altri dispositivi restano finché non $web. Senza account basta $how. Questa informativa è anche sul web: $page.';
  }

  @override
  String get clearOrUninstall => '';

  @override
  String get youUninstall => '';

  @override
  String get clearSite => '';

  @override
  String get uninstall => '';

  @override
  String get privacyTitle => 'Privacy · CNV';

  @override
  String get privacyUpper => 'PRIVACY';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyIntro => 'Quali dati usa CNV';

  @override
  String get profileUpper => 'PROFILO';

  @override
  String get whatYouFollow => 'Cosa segui';

  @override
  String cinemasNotInAccount(Object where) {
    return 'I cinema scelti valgono $where, ma non sono arrivati al tuo account. Riprovo quando riapri l’app.';
  }

  @override
  String get colours => 'Colori';

  @override
  String get lookPhone => 'Automatico';

  @override
  String get lookLight => 'Chiaro';

  @override
  String get lookDark => 'Scuro';

  @override
  String get votesCopy => 'Copia dei voti';

  @override
  String votesPrivateAccount(Object where) {
    return 'I tuoi voti li vedi solo tu: sono $where e nel tuo account.';
  }

  @override
  String votesPrivate(Object where) {
    return 'I tuoi voti li vedi solo tu e restano $where.';
  }

  @override
  String get copyWhyWeb =>
      'Salva una copia ogni tanto: se cambi browser o PC, o cancelli i dati del sito, la ripristini da qui. Va bene anche la copia fatta con l’app sul telefono o con la vecchia versione web.';

  @override
  String get copyWhyPhone =>
      'Salva una copia ogni tanto (su Drive, per email…): se cambi telefono o reinstalli l’app la ripristini da qui. Va bene anche la copia fatta con la versione web.';

  @override
  String get restore => 'Ripristina';

  @override
  String cantOpenFiles(Object err) {
    return 'Non riesco ad aprire i file: $err';
  }

  @override
  String get restoreAsk => 'Ripristinare la copia?';

  @override
  String restoreText(int n, Object now, Object where) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n voti',
      one: '1 voto',
    );
    return 'La copia ha $_temp0 e prende il posto dei $now che hai ora $where.';
  }

  @override
  String restoredNotSaved(Object where) {
    return 'Copia letta ma non salvata $where: libera un po’ di spazio e ripristinala di nuovo.';
  }

  @override
  String restored(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n voti',
      one: '1 voto',
    );
    return 'Ripristinati $_temp0.';
  }

  @override
  String get iconNoteWeb => 'Cambia anche l’icona nella scheda del browser.';

  @override
  String get iconNotePhone =>
      'Cambia anche l’icona di CNV sul telefono, quando esci dall’app.';

  @override
  String coloursOnlyHere(Object where, Object note) {
    return 'Valgono solo $where. $note';
  }

  @override
  String themeLabel(Object name) {
    return 'Tema $name';
  }

  @override
  String themeName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'sipario': 'Sipario',
      'viola': 'Viola',
      'notte': 'Notte',
      'neon': 'Neon',
      'smeraldo': 'Smeraldo',
      'ghiaccio': 'Ghiaccio',
      'ottone': 'Ottone',
      'pellicola': 'Pellicola',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get downloadHow =>
      'Quando il download finisce, apri il file e tocca Aggiorna. Se Android lo chiede, permetti l’installazione dal browser. I tuoi voti restano.';

  @override
  String cantOpenBrowser(Object page) {
    return 'Non riesco ad aprire il browser. Scarica la versione da $page';
  }

  @override
  String newVersion(Object version) {
    return 'È uscita la versione $version di CNV';
  }

  @override
  String get notNow => 'Non ora';

  @override
  String get download => 'Scarica';

  @override
  String get information => 'Informazioni';

  @override
  String downloadVersion(Object version) {
    return 'Scarica la versione $version';
  }

  @override
  String get infoSubtitle => 'TMDB, siti dei cinema, licenze';

  @override
  String get independent =>
      'CNV è un’app indipendente: i cinema non la gestiscono e non l’hanno approvata. Gli orari vengono dai loro siti: prima di uscire controllali lì.';

  @override
  String get tmdbCredit =>
      'Locandine, trame e cast vengono da TMDB. This application uses TMDB and the TMDB APIs but is not endorsed, certified, or otherwise approved by TMDB.';

  @override
  String versionLatest(Object version) {
    return 'Versione $version, l’ultima uscita';
  }

  @override
  String version(Object version) {
    return 'Versione $version';
  }

  @override
  String get checking => 'Controllo…';

  @override
  String get checkUpdate => 'Controlla se c’è una versione nuova';

  @override
  String get licences => 'Licenze';

  @override
  String userCode(Object id) {
    return 'Codice utente: $id';
  }

  @override
  String get copyUserCode => 'Copia il codice utente';

  @override
  String get userCodeCopied => 'Codice utente copiato.';

  @override
  String leftVotesStay(Object where) {
    return 'Sei uscito, ma i voti restano $where: le ultime modifiche non sono ancora nell’account e non c’è spazio per metterle da parte.';
  }

  @override
  String deletedVotesStay(Object where, Object how) {
    return 'Account eliminato, ma $where non sono riuscito a cancellare i voti: libera un po’ di spazio e $how.';
  }

  @override
  String get clearSiteDo => 'cancella i dati del sito';

  @override
  String get clearAppDo => 'cancella i dati di CNV dalle impostazioni';

  @override
  String get filmsToExport => 'film da esportare';

  @override
  String get markExported => 'Segnali come esportati';

  @override
  String get cancel => 'Annulla';
}
