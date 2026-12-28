// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get onThisBrowser => 'in this browser';

  @override
  String get onThisPhone => 'on this phone';

  @override
  String get inBrowser => 'in the browser';

  @override
  String get onPhone => 'on your phone';

  @override
  String get deleteStoppedSignedOut =>
      'I stopped: you signed out in the meantime. To delete the account, sign in again and retry.';

  @override
  String get deleteStoppedOther =>
      'I stopped: another account signed in meanwhile. To delete the previous one, sign in with it again and retry.';

  @override
  String get reauthNeeded => 'For your security, confirm again that it’s you.';

  @override
  String get signInUnavailable => 'Signing in isn’t available in this version.';

  @override
  String get googleNoPermission =>
      'Google didn’t give permission to sign in. Try again.';

  @override
  String googleFailed(Object code) {
    return 'Google sign-in didn’t work ($code). Try again.';
  }

  @override
  String get phoneReleasesFailed =>
      'This phone couldn’t register its release notices.';

  @override
  String get deleteCancelled =>
      'Confirmation cancelled: the account has not been deleted.';

  @override
  String dataNotDeleted(Object code) {
    return 'Data not deleted ($code). Check your connection and try again.';
  }

  @override
  String get errInvalidEmail => 'That email address isn’t valid.';

  @override
  String get errUserDisabled => 'This account has been disabled.';

  @override
  String get errWrongPassword => 'Wrong email or password.';

  @override
  String get errEmailInUse =>
      'There’s already an account with this email: sign in, or reset the password.';

  @override
  String get errWeakPassword =>
      'That password is too weak: use at least 6 characters.';

  @override
  String get errTooMany =>
      'Too many attempts: wait a few minutes and try again.';

  @override
  String get errOffline => 'No connection: try again when you’re online.';

  @override
  String get errOtherProvider =>
      'This email already has an account with a different sign-in method: use that one.';

  @override
  String get errPopupBlocked =>
      'The browser blocked Google’s window: allow pop-ups for this site and try again.';

  @override
  String get errDomain =>
      'This address isn’t allowed to sign in: it has to be added in the Firebase console.';

  @override
  String errSignIn(Object code) {
    return 'Sign-in didn’t work ($code).';
  }

  @override
  String get requestsChanged => 'Try again: the list of requests had changed.';

  @override
  String get notGiven => 'Not given';

  @override
  String get genreUnknown => 'Unknown';

  @override
  String get updateCheckFailed => 'I can’t check for new versions.';

  @override
  String get lessThanKm => 'less than 1 km';

  @override
  String get notifyNotOnHere =>
      'Notifications aren’t on yet on this phone: choose again which ones you want.';

  @override
  String get notifyCantTurnOn =>
      'I can’t turn on notifications. Check your connection and try again.';

  @override
  String get notifyNoToken =>
      'The phone didn’t give the code for notifications.';

  @override
  String get notifyNoPermission =>
      'Android didn’t give permission: turn on CNV’s notifications in the phone’s settings, then try again.';

  @override
  String get choiceNotSavedOnline =>
      'I can’t save your choice. Check your connection and try again.';

  @override
  String get notifyAll => 'All new films';

  @override
  String notifyMine(Object V) {
    return 'Only my $V';
  }

  @override
  String get notifyNone => 'None';

  @override
  String outTodayOne(Object title) {
    return '🎬 Out today: $title';
  }

  @override
  String outTodayMany(Object n) {
    return '🎬 $n films out today';
  }

  @override
  String get voteWant => 'Want to see';

  @override
  String get voteMaybe => 'Not sure';

  @override
  String get voteSeen => 'Seen';

  @override
  String get notVotesCopy => 'This file isn’t a copy of your votes.';

  @override
  String get accountNoAnswer =>
      'The account isn’t answering: sign out, sign in again and retry.';

  @override
  String get cantSetAside =>
      'I can’t set aside the other account’s votes. Free up some space and try again.';

  @override
  String get cantReachAccount =>
      'I can’t reach the account. Check your connection and try again.';

  @override
  String get changesNotSent => 'Your latest changes didn’t reach the account.';

  @override
  String get partBeforeSix => 'Before 6 pm';

  @override
  String get partSixToNine => '6 pm to 9 pm';

  @override
  String get partAfterNine => 'After 9 pm';

  @override
  String get tabNow => 'In cinemas';

  @override
  String get tabSoon => 'Coming soon';

  @override
  String get tabWatchlist => 'Watchlist';

  @override
  String get tabSeen => 'Seen';

  @override
  String get tabProfile => 'Profile';

  @override
  String get loadingShowtimes => 'Loading the showtimes';

  @override
  String get refreshData => 'Refresh the data';

  @override
  String get loadingData => 'Loading data…';

  @override
  String get noData => 'No data';

  @override
  String dataUpdated(Object day, Object month, Object h, Object m) {
    return 'Updated on $day/$month at $h:$m';
  }

  @override
  String offlineCopy(Object day, Object month) {
    return 'Offline · copy from $day/$month';
  }

  @override
  String get dataYesterday => 'Data from yesterday · ↻';

  @override
  String dataDaysAgo(Object days) {
    return 'Data from $days days ago · ↻';
  }

  @override
  String get noDataTitle => 'NO DATA';

  @override
  String get noDataText =>
      'I can’t load the data.\nCheck your connection and try again.';

  @override
  String get retrying => 'Trying again…';

  @override
  String get retry => 'Try again';

  @override
  String votesNotSaved(Object where) {
    return 'Votes not saved $where\nFree up some space, then change a vote again.';
  }

  @override
  String onTheMap(Object n, Object name) {
    return '$n, $name on the map';
  }

  @override
  String get yourPosition => 'Your location';

  @override
  String get outToday => 'Out today';

  @override
  String checkConnection(Object what) {
    return '$what Check your connection and try again.';
  }

  @override
  String get requestNeedsName => 'Write the name of the cinema.';

  @override
  String get requestNeedsTown => 'Write which town it’s in.';

  @override
  String get requestBadLink =>
      'That link isn’t valid. You can also leave it empty.';

  @override
  String get requestSent => 'Request sent. Thank you!';

  @override
  String get requestNotSent => 'Request not sent.';

  @override
  String get missingCinema => 'Missing a cinema?';

  @override
  String get requestIntro =>
      'Tell us which one: if its website can be read, we’ll add it.';

  @override
  String get requestAccountOff =>
      'You need an account to ask, and it isn’t available right now.';

  @override
  String get requestNeedsAccount => 'You need an account to send a request.';

  @override
  String get signIn => 'Sign in';

  @override
  String get requestConfirmEmail =>
      'Confirm your email first: Profile tells you how.';

  @override
  String get requestsNotLoaded =>
      'Your requests don’t load: check your connection. What you wrote stays here.';

  @override
  String get requestsLoading => 'Loading your requests…';

  @override
  String requestsFull(Object max) {
    return 'You already have $max requests: take one back to send another.';
  }

  @override
  String get fieldName => 'Name';

  @override
  String get fieldNameHint => 'Cinema Moderno';

  @override
  String get fieldTown => 'Town';

  @override
  String get fieldLink => 'Website link, if you know it';

  @override
  String get oneMoment => 'One moment…';

  @override
  String get sendRequest => 'Send the request';

  @override
  String get requestWhoReads =>
      'The request stays in your account and is read by whoever runs CNV.';

  @override
  String get yourRequests => 'Your requests';

  @override
  String get requestTakenBack => 'Request taken back.';

  @override
  String get requestNotTakenBack => 'Request not taken back.';

  @override
  String get takeBack => 'Take back';

  @override
  String takeBackOf(Object name) {
    return 'Take back the request for $name';
  }

  @override
  String get today => 'Today';

  @override
  String get cinemaPageFailed => 'I can’t open the cinema’s page';

  @override
  String get event => 'Event';

  @override
  String nameWithOldTimes(Object name) {
    return '$name';
  }

  @override
  String sitesNotAnswering(Object names, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '⚠️ At the last update the websites of $names didn’t answer: their showtimes may have changed.',
      one:
          '⚠️ At the last update the website of $names didn’t answer: its showtimes may have changed.',
    );
    return '$_temp0 Check on the cinema’s website before you go.';
  }

  @override
  String get screen => 'Screen';

  @override
  String showLabel(Object time, Object place) {
    return 'Show at $time, $place';
  }

  @override
  String nameTimesOf(Object name, Object day) {
    return '$name (showtimes from $day)';
  }

  @override
  String showLabelEnds(Object time) {
    return 'ends around $time';
  }

  @override
  String get showLabelOriginal => 'in the original language';

  @override
  String showLabelAge(Object age) {
    return 'from age $age';
  }

  @override
  String get showLabelOpens => ': opens the ticket page';

  @override
  String get crashLabel =>
      'Something went wrong. Restarting the app usually fixes it.';

  @override
  String get crashTitle => 'SOMETHING WENT WRONG';

  @override
  String get crashText => 'Restart the app: that’s usually enough.';

  @override
  String fileFailed(Object err) {
    return 'I can’t prepare the file: $err';
  }

  @override
  String get importedAsk => 'Did you import the file?';

  @override
  String get importedText =>
      'Films marked as imported won’t be in the next Letterboxd file.';

  @override
  String get notYet => 'Not yet';

  @override
  String get yesImported => 'Yes, imported';

  @override
  String get stepDownload => 'Download the CSV file';

  @override
  String get stepImport => 'Import it into Letterboxd';

  @override
  String get stepDoneNote => 'So they won’t be in the next file.';

  @override
  String get importedThem => 'I’ve imported them';

  @override
  String noTmdbMatch(int n, Object titles) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n films without a TMDB match aren’t in the file: $titles. Fix them from CNV on the PC.',
      one:
          '1 film without a TMDB match isn’t in the file: $titles. Fix it from CNV on the PC.',
    );
    return '$_temp0';
  }

  @override
  String get searchTitle => 'Search for a title';

  @override
  String get clear => 'Clear';

  @override
  String get filters => 'Filters';

  @override
  String get tapToClose => 'Tap to close';

  @override
  String get close => 'Close';

  @override
  String get removeVote => 'Remove the vote';

  @override
  String seenOn(Object when) {
    return 'Seen on $when';
  }

  @override
  String seenDot(Object when) {
    return 'Seen · $when';
  }

  @override
  String todayAt(Object times) {
    return 'today $times';
  }

  @override
  String get whereSeenTitle => 'WHERE DID YOU SEE IT?';

  @override
  String whereSeenFilm(Object title) {
    return 'Where did you see $title?';
  }

  @override
  String get whereSeenHint =>
      'Tap the cinema: I’ll save it with today’s date. You can correct everything in Seen.';

  @override
  String get skipCinema => 'Skip, no cinema';

  @override
  String get noneShowing => 'No films showing.';

  @override
  String filmCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n films',
      one: '1 film',
    );
    return '$_temp0';
  }

  @override
  String get allFilms => 'All films';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get vote => 'Vote';

  @override
  String get voteAny => 'All';

  @override
  String get voteNone => 'No vote yet';

  @override
  String get time => 'Time';

  @override
  String get timeAny => 'Any time';

  @override
  String get cinema => 'Cinema';

  @override
  String get allCinemas => 'All cinemas';

  @override
  String get genre => 'Genre';

  @override
  String get allGenres => 'All genres';

  @override
  String get onlyOriginal => 'Original language only';

  @override
  String showFilms(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Show $n films',
      one: 'Show 1 film',
    );
    return '$_temp0';
  }

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get noMoreToday => 'no more shows today';

  @override
  String get noShows => 'no shows';

  @override
  String filmsInCinemas(int n, int cinemas) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n films',
      one: '1 film',
    );
    String _temp1 = intl.Intl.pluralLogic(
      cinemas,
      locale: localeName,
      other: '$cinemas cinemas',
      one: '1 cinema',
    );
    return '$_temp0 in $_temp1';
  }

  @override
  String dayInCinemas(Object when) {
    return '$when in cinemas';
  }

  @override
  String get noneWithFilters => 'No films showing with these filters.';

  @override
  String get comingSoonUpper => 'COMING SOON';

  @override
  String get openFilm => 'Open the film’s page';

  @override
  String inCinemasSince(Object day) {
    return 'In cinemas since $day';
  }

  @override
  String nextShows(Object day) {
    return 'NEXT SHOWS: $day';
  }

  @override
  String alsoComing(Object names) {
    return 'Also coming to: $names';
  }

  @override
  String noLongerShowing(Object n) {
    return 'No longer showing ($n)';
  }

  @override
  String get noLongerText =>
      'Gone from the cinemas’ websites, waiting to be marked as finished';

  @override
  String lastSeenShowing(Object last, Object day) {
    return 'Last seen $last · marked as finished from $day unless it comes back';
  }

  @override
  String fromDayBrackets(Object day) {
    return ' (from $day)';
  }

  @override
  String get announced => 'Films announced by the cinemas';

  @override
  String get noneComing => 'No films coming soon right now.';

  @override
  String get noneComingTitle => 'No upcoming films with this title.';

  @override
  String get dateTbd => 'Date to be announced';

  @override
  String get list => 'List';

  @override
  String get calendar => 'Calendar';

  @override
  String fromDay(Object day) {
    return 'From $day';
  }

  @override
  String get dateTbdSmall => 'date to be announced';

  @override
  String fromDaySmall(Object day, Object month) {
    return 'from $day/$month';
  }

  @override
  String get previousMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String get noneThisMonth => 'No films coming out this month.';

  @override
  String comingFrom(Object day) {
    return 'Coming $day';
  }

  @override
  String get comingTbd => 'Coming soon, date to be announced';

  @override
  String leftOn(Object day) {
    return 'Left cinemas on $day';
  }

  @override
  String get neverArrived => 'Never reached the cinemas';

  @override
  String get notInYours => 'Not in your cinemas';

  @override
  String get director => 'Director';

  @override
  String get castWith => 'With';

  @override
  String get noShowsInYours =>
      'No shows in your cinemas.\nYou choose them in Profile.';

  @override
  String get onCinemaSites => 'On the cinemas’ websites';

  @override
  String get onCinemaSitesText =>
      'The film’s page on the website of each cinema that shows or announces it.';

  @override
  String get film => 'Film';

  @override
  String get share => 'Share';

  @override
  String get tmdbPage => 'TMDB page';

  @override
  String get shows => 'Shows';

  @override
  String get tapTime =>
      'Tap a time to open the ticket page on the cinema’s website.';

  @override
  String get alsoComingTo => 'Also coming to ';

  @override
  String get comingTo => 'Coming to ';

  @override
  String noShowsLeaving(Object day) {
    return 'No shows scheduled.\nIt will be marked as finished on $day unless it comes back.';
  }

  @override
  String get noShowsPlanned => 'No shows scheduled.';

  @override
  String get less => 'Less';

  @override
  String get more => 'More';

  @override
  String get cinemaSite => 'Cinema’s website';

  @override
  String get siteNoShows => 'The cinema’s website has no shows scheduled.';

  @override
  String get tapTimeOpens =>
      'Tap a time: the ticket page opens on the cinema’s website.';

  @override
  String noMoreHere(Object day) {
    return 'No more shows today: here are those for $day.';
  }

  @override
  String get comingHere => 'Coming here';

  @override
  String get comingHereText => 'Films this cinema will show or has announced.';

  @override
  String filmsLeftToday(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more films today',
      one: '1 more film today',
    );
    return '$_temp0';
  }

  @override
  String get cinemaUpper => 'CINEMA';

  @override
  String get chooseShows =>
      'Choose which shows to see. › opens the cinema’s page.';

  @override
  String cinemaCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n cinemas',
      one: '1 cinema',
    );
    return '$_temp0';
  }

  @override
  String get showShows => 'Show the shows';

  @override
  String pageOf(Object name) {
    return '$name’s page';
  }

  @override
  String get watchlistText =>
      'Films that left the cinemas and you wanted to see, to add to your Letterboxd watchlist.';

  @override
  String get watchlistNote => 'no longer in cinemas, not seen yet';

  @override
  String get csvForLetterboxd => 'Download CSV for Letterboxd';

  @override
  String get watchlistImport => 'In your watchlist, with the CSV import.';

  @override
  String get onlyInOff =>
      'They’re only in the cinemas you turned off in Profile.';

  @override
  String alreadyExported(Object n) {
    return 'Already exported ($n)';
  }

  @override
  String exportedOn(Object when) {
    return 'exported $when';
  }

  @override
  String get exportAgain => 'Export again';

  @override
  String get nothingToExport => 'No films to export yet.';

  @override
  String get nothingToExportText =>
      'When a film you want to see, or aren’t sure about, leaves every cinema, it will show up here.';

  @override
  String get toExport => 'To export';

  @override
  String get seenUpper => 'SEEN';

  @override
  String get noneSeen => 'No films seen yet.';

  @override
  String get noneSeenText =>
      'When you see a film at the cinema, mark it with the eye.';

  @override
  String get seenText =>
      'The films you’ve seen, with day and cinema. From here they go to your Letterboxd diary.';

  @override
  String get filmsForDiary => 'films for the diary';

  @override
  String get diaryNote => 'with the day you saw them';

  @override
  String get csvForDiary => 'Download CSV for the diary';

  @override
  String get diaryImport => 'Settings → Import & Export → Import your data.';

  @override
  String get markImported => 'Mark them as imported';

  @override
  String get editHere => 'day and cinema can be edited here';

  @override
  String get whenSeen => 'When did you see it?';

  @override
  String get whereSeen => 'Where did you see it?';

  @override
  String get dayAsk => 'Day?';

  @override
  String get cinemaAsk => 'Cinema?';

  @override
  String get inDiary => 'In your Letterboxd diary';

  @override
  String get inNextFile => 'In the next file for the diary';

  @override
  String get noTmdb => 'No TMDB match';

  @override
  String get filmsSeen => 'films seen';

  @override
  String get thisMonth => 'this month';

  @override
  String get topCinema => 'most visited cinema';

  @override
  String get topGenre => 'Most watched genre';

  @override
  String get statistics => 'Statistics';

  @override
  String get perMonth => 'By month';

  @override
  String get perCinema => 'By cinema';

  @override
  String get perGenre => 'By genre';

  @override
  String somethingWrong(Object err) {
    return 'Something didn’t work: $err';
  }

  @override
  String get signOutAsk => 'Sign out?';

  @override
  String signOutText(Object where, Object unsent) {
    return 'Your votes, the films you’ve seen and what you took to Letterboxd stay in the account and will no longer be $where. You’ll find them when you sign in again.$unsent';
  }

  @override
  String get signOutUnsent =>
      ' The latest changes haven’t arrived yet: I’ll keep them aside and send them when you sign in again from here.';

  @override
  String signOutNotLinked(Object where) {
    return 'Your votes stay $where: they aren’t linked to this account.';
  }

  @override
  String get signOut => 'Sign out';

  @override
  String get deleteAsk => 'Delete the account?';

  @override
  String deleteText(Object votes) {
    return 'I’ll delete from Firebase your votes, the films you’ve seen, the cinemas you asked for, the phones registered for notifications and the account itself. This can’t be undone. $votes';
  }

  @override
  String deleteVotesGone(Object where) {
    return 'Your votes will no longer be $where either: to keep them, save a copy first. You can restore it from Profile, “Copy of your votes”.';
  }

  @override
  String deleteVotesStay(Object where) {
    return 'The votes $where stay: they aren’t linked to this account.';
  }

  @override
  String get saveCopy => 'Save a copy';

  @override
  String get delete => 'Delete';

  @override
  String get accountDeleted => 'Account deleted.';

  @override
  String get confirmWho => 'Confirm it’s you';

  @override
  String get confirm => 'Confirm';

  @override
  String confirmPassword(Object email) {
    return 'For your security, write the password of $email again.';
  }

  @override
  String get password => 'Password';

  @override
  String get showPassword => 'Show the password';

  @override
  String get hidePassword => 'Hide the password';

  @override
  String get noAccount => 'No account';

  @override
  String votesStay(Object where) {
    return 'Your votes stay $where';
  }

  @override
  String signInUnavailableHere(Object where) {
    return 'Signing in isn’t available $where.';
  }

  @override
  String signInWhy(Object why) {
    return '$why CNV works without it too.';
  }

  @override
  String get signInWhyWeb =>
      'With an account your votes are also saved online, and they’re the same as in the app on your phone.';

  @override
  String get signInWhyPhone =>
      'With an account your votes are also saved online, you’ll find them on another phone, and you can get notifications about new films.';

  @override
  String get signInGoogle => 'Sign in with Google';

  @override
  String get signInEmail => 'Sign in with email and password';

  @override
  String confirmEmailSent(Object email) {
    return 'I’ve sent a confirmation email to $email. Open the link in it (check your spam too), then come back here and tap “I’ve confirmed”.';
  }

  @override
  String get emailNotConfirmed => 'The email isn’t confirmed yet.';

  @override
  String get iConfirmed => 'I’ve confirmed';

  @override
  String get emailSentAgain => 'Confirmation email sent again.';

  @override
  String get sendEmailAgain => 'Send the email again';

  @override
  String get checkingAccount => 'Checking the account…';

  @override
  String get accountRefused =>
      'Firebase doesn’t accept this account yet: sign out, sign in again and tap “Try again”.';

  @override
  String get cantCheckAccount =>
      'I can’t check the account. Check your connection and try again.';

  @override
  String get deleteAccount => 'Delete the account';

  @override
  String get badEmail => 'Write a valid email address.';

  @override
  String get shortPassword => 'The password must have at least 6 characters.';

  @override
  String get emailFirst =>
      'Write your email first, then tap “Forgot your password?” again.';

  @override
  String get resetSent => 'I’ve sent you an email to choose a new password.';

  @override
  String get signInTitle => 'Sign in · CNV';

  @override
  String get createAccountUpper => 'CREATE AN ACCOUNT';

  @override
  String get signInUpper => 'SIGN IN';

  @override
  String get createAccount => 'Create an account';

  @override
  String signInIntro(Object device) {
    return 'With an account your votes are also saved online and you’ll find them on another $device.';
  }

  @override
  String get aDevice => 'device';

  @override
  String get aPhone => 'phone';

  @override
  String get orWithEmail => 'or with your email';

  @override
  String get haveAccount => 'I have an account';

  @override
  String get iAmNew => 'I’m new';

  @override
  String get email => 'Email';

  @override
  String get emailHint => 'name@example.com';

  @override
  String get sixCharacters => 'At least 6 characters';

  @override
  String get createTheAccount => 'Create the account';

  @override
  String get confirmEmailNote =>
      'You’ll get a confirmation email: the account only counts once you open its link.';

  @override
  String get forgotPassword => 'Forgot your password?';

  @override
  String get linkingVotes => 'Linking your votes to the account…';

  @override
  String votesSavedOffline(Object where) {
    return 'Votes saved $where: they’ll reach the account as soon as there’s a connection.';
  }

  @override
  String get votesInAccount => 'Your votes are saved in the account too.';

  @override
  String get votesNotArriving => 'Your votes aren’t reaching the account.';

  @override
  String get linkAgain => 'Try linking the votes again';

  @override
  String get notifications => 'Notifications';

  @override
  String get needsAccount => 'Account needed';

  @override
  String get thereIsProblem => 'There’s a problem';

  @override
  String notificationsText(Object V) {
    return 'When new films arrive in the cinemas you follow. With “Only my $V”, just the ones marked $V.';
  }

  @override
  String lastDaysTitle(Object V) {
    return 'Last days of my $V';
  }

  @override
  String lastDaysText(Object V) {
    return 'A notice when a film marked $V is about to leave every cinema.';
  }

  @override
  String get myCinemas => 'My cinemas';

  @override
  String allOf(Object n) {
    return 'All $n';
  }

  @override
  String someOf(Object n, Object total) {
    return '$n of $total';
  }

  @override
  String get keepOrder => 'Keep this order?';

  @override
  String get byDistance => 'By distance';

  @override
  String get alphabetical => 'Alphabetical';

  @override
  String get keepOrderText =>
      'The cinemas are now listed from the nearest to you. If you choose “By distance” you’ll always find them like this: CNV reads your location when you open this page. You can change your mind whenever you like.';

  @override
  String choiceNotSaved(Object where) {
    return 'Choice not saved $where: free up some space and try again.';
  }

  @override
  String get whichCinemasUpper => 'WHICH CINEMAS DO YOU FOLLOW?';

  @override
  String get myCinemasUpper => 'MY CINEMAS';

  @override
  String get whichCinemas => 'Which cinemas do you follow?';

  @override
  String get continueLabel => 'Continue';

  @override
  String get save => 'Save';

  @override
  String get onlyTheirShows =>
      'You’ll only see their shows. Change them whenever you like in Profile.';

  @override
  String get offCinemas =>
      'For the cinemas you turn off you won’t see shows or announcements, or get notifications. Your votes stay. At least one has to be on.';

  @override
  String get mapNotLoading => 'The map doesn’t load: check your connection.';

  @override
  String get youAreFar =>
      'You’re far away: for now CNV covers Cosenza and Rende.';

  @override
  String get nearestFirst =>
      'From the nearest to you, in a straight line. The location is approximate.';

  @override
  String get alphabeticalNote =>
      'In alphabetical order. Distances are approximate and in a straight line.';

  @override
  String get useAlphabetical => 'Use alphabetical order';

  @override
  String get sortByDistance => 'Sort by distance';

  @override
  String get findingPosition => 'Finding your location…';

  @override
  String get useMyPosition => 'Use my location';

  @override
  String get noPosition =>
      'Without your location the cinemas stay in alphabetical order.';

  @override
  String get browserNoPosition =>
      'The browser doesn’t share your location with CNV. You can allow it in the site settings.';

  @override
  String get phoneNoPosition =>
      'CNV doesn’t have permission for your location. You can give it in the phone’s settings.';

  @override
  String get positionOff =>
      'The phone’s location is off. Turn it on and try again.';

  @override
  String get positionUnavailable =>
      'Your location isn’t coming through. Try again shortly, or choose from the list.';

  @override
  String get openSettings => 'Open the settings';

  @override
  String positionWhy(Object where) {
    return 'Only used to sort them by distance. It stays $where.';
  }

  @override
  String privacyNoAccount(Object where) {
    return 'Your votes, the films you’ve seen and what you took to Letterboxd stay only $where. CNV downloads the cinemas’ programmes and the posters (from TMDB), but sends nothing of yours.';
  }

  @override
  String get privacyPositionTitle => 'Location and map';

  @override
  String privacyPosition(Object where) {
    return 'Your location is optional: CNV reads it when you tap “Use my location” and, if you choose the order by distance, when you open “My cinemas”. It does so only with the app open and approximately (about 1 km). It’s used to sort the cinemas by distance. It stays $where, isn’t saved and doesn’t reach CNV. The map images come from OpenStreetMap’s servers, which see your IP address and the area of the map you look at, not your location.';
  }

  @override
  String get privacyAccountTitle => 'With an account';

  @override
  String privacyAccount(Object where, Object where2) {
    return 'The account uses Firebase, a Google service. Saved there are: your email (and your name, if you sign in with Google), your votes, the films you’ve seen with day and cinema, what you already took to Letterboxd, the cinemas you don’t follow, the ones you ask to add, your choice of notifications and a code for each phone where you turned them on, with its language. When you sign out, your votes are no longer $where and stay in the account. Changes that haven’t reached the account yet are kept aside $where2 until you sign in again.';
  }

  @override
  String get privacyWhoTitle => 'Who sees your data';

  @override
  String get privacyWho =>
      'In the app, nobody else: each account reads and writes only its own data. Whoever runs CNV does have access to the Firebase console, where the data could be seen: they don’t look at it, share it or use it for anything else. The exception is the “Missing a cinema?” requests (name, town and link): whoever runs CNV reads them to decide which cinemas to add, without looking at who sent them.';

  @override
  String get privacyNotifications =>
      'If you turn on the notifications about new films, on Android CNV schedules “Out today” for midnight on the day of the first show. To avoid duplicates it saves on Firebase, for each phone, the codes of the films and the dates of the scheduled notices. The program on GitHub reads this data, your choices, your votes and the codes of your phones. It sends you the other news and, if you asked for them, the last days of the films you want to see. It doesn’t save this data anywhere else, and writes neither your email nor your votes in its log.';

  @override
  String get privacyNotTitle => 'What it doesn’t do';

  @override
  String get privacyNot =>
      'No ads, no statistics on how you use the app, no data sold or given to third parties other than Google (Firebase) and GitHub, which make accounts and notifications work, and OpenStreetMap for the map.';

  @override
  String get privacyDeleteTitle => 'Deleting your data';

  @override
  String privacyDelete(
    Object delete,
    Object where,
    Object web,
    Object how,
    Object page,
  ) {
    return 'In Profile, with your account open, “Delete the account” deletes from Firebase your votes, the cinemas you asked for, the registered phones and the account itself; if anything is left behind, the nightly clean-up on GitHub deletes it, usually within a day. You can also ask for deletion without the app, from the page $delete. Deleting the account from here also means its votes are no longer $where; on other devices they stay until you $web. Without an account, just $how. This notice is also on the web: $page.';
  }

  @override
  String get clearOrUninstall => 'clear the site’s data or uninstall the app';

  @override
  String get youUninstall => 'uninstall the app';

  @override
  String get clearSite => 'clear the site’s data';

  @override
  String get uninstall => 'uninstall the app';

  @override
  String get privacyTitle => 'Privacy · CNV';

  @override
  String get privacyUpper => 'PRIVACY';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyIntro => 'What data CNV uses';

  @override
  String get profileUpper => 'PROFILE';

  @override
  String get whatYouFollow => 'What you follow';

  @override
  String cinemasNotInAccount(Object where) {
    return 'The cinemas you chose apply $where, but haven’t reached your account. I’ll try again when you reopen the app.';
  }

  @override
  String get colours => 'Colours';

  @override
  String get lookPhone => 'Automatic';

  @override
  String get lookLight => 'Light';

  @override
  String get lookDark => 'Dark';

  @override
  String get votesCopy => 'Copy of your votes';

  @override
  String votesPrivateAccount(Object where) {
    return 'Only you see your votes: they’re $where and in your account.';
  }

  @override
  String votesPrivate(Object where) {
    return 'Only you see your votes, and they stay $where.';
  }

  @override
  String get copyWhyWeb =>
      'Save a copy now and then: if you change browser or PC, or clear the site’s data, you can restore it from here. A copy made with the app on your phone or with the old web version works too.';

  @override
  String get copyWhyPhone =>
      'Save a copy now and then (on Drive, by email…): if you change phone or reinstall the app, you can restore it from here. A copy made with the web version works too.';

  @override
  String get restore => 'Restore';

  @override
  String cantOpenFiles(Object err) {
    return 'I can’t open the files: $err';
  }

  @override
  String get restoreAsk => 'Restore the copy?';

  @override
  String restoreText(int n, Object now, Object where) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n votes',
      one: '1 vote',
    );
    return 'The copy has $_temp0 and replaces the $now you have now $where.';
  }

  @override
  String restoredNotSaved(Object where) {
    return 'Copy read but not saved $where: free up some space and restore it again.';
  }

  @override
  String restored(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n votes restored.',
      one: '1 vote restored.',
    );
    return '$_temp0';
  }

  @override
  String get iconNoteWeb => 'The icon in the browser tab changes too.';

  @override
  String get iconNotePhone =>
      'CNV’s icon on your phone changes too, when you leave the app.';

  @override
  String coloursOnlyHere(Object where, Object note) {
    return 'They only apply $where. $note';
  }

  @override
  String themeLabel(Object name) {
    return 'Theme $name';
  }

  @override
  String themeName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'sipario': 'Curtain',
      'viola': 'Purple',
      'notte': 'Night',
      'neon': 'Neon',
      'smeraldo': 'Emerald',
      'ghiaccio': 'Ice',
      'ottone': 'Brass',
      'pellicola': 'Film',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get downloadHow =>
      'When the download ends, open the file and tap Update. If Android asks, allow the installation from the browser. Your votes stay.';

  @override
  String cantOpenBrowser(Object page) {
    return 'I can’t open the browser. Download the version from $page';
  }

  @override
  String newVersion(Object version) {
    return 'CNV version $version is out';
  }

  @override
  String get notNow => 'Not now';

  @override
  String get download => 'Download';

  @override
  String get information => 'Information';

  @override
  String downloadVersion(Object version) {
    return 'Download version $version';
  }

  @override
  String get infoSubtitle => 'TMDB, cinema websites, licences';

  @override
  String get independent =>
      'CNV is an independent app: the cinemas don’t run it and haven’t approved it. The showtimes come from their websites: check them there before you go out.';

  @override
  String get tmdbCredit =>
      'Posters, plots and casts come from TMDB. This application uses TMDB and the TMDB APIs but is not endorsed, certified, or otherwise approved by TMDB.';

  @override
  String versionLatest(Object version) {
    return 'Version $version, the latest one';
  }

  @override
  String version(Object version) {
    return 'Version $version';
  }

  @override
  String get checking => 'Checking…';

  @override
  String get checkUpdate => 'Check for a new version';

  @override
  String get licences => 'Licences';

  @override
  String userCode(Object id) {
    return 'User code: $id';
  }

  @override
  String get copyUserCode => 'Copy the user code';

  @override
  String get userCodeCopied => 'User code copied.';

  @override
  String leftVotesStay(Object where) {
    return 'You’re signed out, but the votes stay $where: the latest changes aren’t in the account yet and there’s no space to keep them aside.';
  }

  @override
  String deletedVotesStay(Object where, Object how) {
    return 'Account deleted, but I couldn’t delete the votes $where: free up some space and $how.';
  }

  @override
  String get clearSiteDo => 'clear the site’s data';

  @override
  String get clearAppDo => 'clear CNV’s data in the settings';

  @override
  String get filmsToExport => 'films to export';

  @override
  String get markExported => 'Mark them as exported';

  @override
  String get cancel => 'Cancel';
}
