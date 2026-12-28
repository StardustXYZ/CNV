import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'data/account.dart';
import 'data/android_releases.dart';
import 'data/device_words.dart';
import 'data/firebase_account.dart';
import 'data/firebase_push.dart';
import 'data/firebase_web.dart';
import 'data/first_run.dart';
import 'data/my_cinemas.dart';
import 'data/notifications.dart';
import 'data/personal.dart';
import 'data/repository.dart';
import 'data/storage.dart';
import 'data/sync.dart';
import 'data/theme_choice.dart';
import 'data/updates.dart';
import 'home.dart';
import 'l10n/app_localizations.dart';
import 'pages/account_page.dart';
import 'pages/my_cinemas_page.dart';
import 'pages/update_widgets.dart';
import 'theme.dart';
import 'widgets/cinema_motion.dart';
import 'widgets/friendly_error_view.dart';
import 'widgets/page_parts.dart';
import 'widgets/wide.dart';
import 'l10n/tr.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  useLanguage(PlatformDispatcher.instance.locales); // before the account, that writes e-mails in it
  // A widget that breaks shows a friendly message instead of an empty grey box
  ErrorWidget.builder = (details) => FriendlyErrorView(details: details);
  AccountBackend? backend;
  PushBackend? push;
  try {
    // On the phone from android/app/google-services.json, in the browser from firebase_web.dart
    await Firebase.initializeApp(options: kIsWeb ? webFirebaseOptions : null);
    backend = FirebaseAccountBackend();
    push = FirebasePushBackend();
  } catch (err) {
    debugPrint('Firebase non avviato: $err'); // CNV works anyway, without the account
  }
  final account = AccountStore(backend);
  UpdateStore? updates;
  // In the browser the page is always the latest version, and notifications arrive on the phone
  if (updatesFromGitHub) {
    try {
      final info = await PackageInfo.fromPlatform();
      updates = UpdateStore(currentVersion: info.version, build: info.buildNumber);
    } catch (err) {
      debugPrint('Versione non letta: $err');
    }
  }
  final theme = ThemeChoice();
  await theme.load(); // before the first frame: no flash of the default colours
  runApp(
    CnvApp(
      theme: theme,
      updates: updates,
      account: account,
      notifications: !kIsWeb && backend != null && push != null
          ? NotificationStore(account, backend, push,
              alarms: defaultTargetPlatform == TargetPlatform.android ? AndroidReleaseAlarms() : null)
          : null,
      foreground: kIsWeb ? null : push?.foreground(),
      followPhone: true,
    ),
  );
}

/// The widest the app gets: in a browser on a PC it stays this wide, in the middle.
const phoneWidth = 600.0;

/// CNV (Chi Ni Vidimu): the films in the cinemas of Cosenza and Rende, on the phone and in the browser.
class CnvApp extends StatefulWidget {
  const CnvApp({
    super.key,
    this.store,
    this.personal,
    this.account,
    this.notifications,
    this.foreground,
    this.updates,
    this.theme,
    this.firstRun,
    this.followPhone = false,
  });

  final DataStore? store; // given by the tests; otherwise the app downloads the real data
  final PersonalStore? personal; // given by the tests; otherwise the votes saved on the phone
  final AccountStore? account; // without it, no account (as in the tests)
  final NotificationStore? notifications; // without it, no notifications
  final Stream<String>? foreground; // notifications arrived with the app open
  final UpdateStore? updates; // newer versions on GitHub (none in the tests)
  final ThemeChoice? theme; // the colours picked in Profilo (the first theme in the tests)
  final bool followPhone; // words and colours change with the settings of the phone (in the tests Italian and dark)
  final FirstRun? firstRun; // given by the tests; with their data and without it, nothing is asked

  @override
  State<CnvApp> createState() => _CnvAppState();
}

class _CnvAppState extends State<CnvApp> {
  late final DataStore _store = widget.store ?? DataStore(DataRepository(), cinemas: MyCinemas());
  late final PersonalStore _personal = widget.personal ?? PersonalStore();
  late final AccountStore _account = widget.account ?? AccountStore(null);
  late final ThemeChoice _theme = widget.theme ?? ThemeChoice(storage: MemoryStorage());
  late final FirstRun? _firstRun = widget.firstRun ?? (widget.store == null ? FirstRun() : null);
  VoteSync? _sync;
  StreamSubscription<String>? _foreground;
  bool _curtain = true; // closed when the app starts, not again after a change of theme
  String? _notice; // the notification arrived with the app open, shown at the top
  Timer? _noticeTimer;
  Timer? _updateCheck;
  Timer? _midnight;
  late final AppLifecycleListener _lifecycle;
  late final _phone = _PhoneObserver(onLanguage: () => setState(() {}), onBrightness: () => _theme.phoneChanged());

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      _refreshTime();
      unawaited(_store.myCinemas.retry()); // the connection may be back
    });
    if (widget.followPhone) WidgetsBinding.instance.addObserver(_phone);
    _waitForMidnight();
    _store.addListener(_applyMerges);
    _personal.addListener(_checkSaved);
    _theme.addListener(_themeChanged);
    HomeShell.openPage = 0; // a new start opens In sala
    if (widget.personal == null) {
      // The votes saved on the phone first, then the account: they are merged, not replaced
      _personal.load().then((_) async {
        await _store.myCinemas.load();
        _applyMerges();
        if (mounted) _connectPersonal();
      });
    } else {
      _connectPersonal();
    }
    if (widget.store == null) _start();
    // A few seconds after opening, without slowing the start
    if (widget.updates != null) _updateCheck = Timer(const Duration(seconds: 3), () => widget.updates?.check());
    // With the app open Android does not show them: a box at the top instead, for 8 seconds
    _foreground = widget.foreground?.listen(_showNotice);
  }

  /// A new install is recognised before the download leaves its copy.
  Future<void> _start() async {
    await _firstRun?.load();
    if (mounted) await _store.start();
  }

  void _connectPersonal() {
    _sync = VoteSync(_account, _personal, cinemas: _store.myCinemas);
    widget.notifications?.watchReleases(_store, _personal);
  }

  void _waitForMidnight() {
    _midnight?.cancel();
    final now = _store.now;
    final tomorrow = now.isUtc ? DateTime.utc(now.year, now.month, now.day + 1) : DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), _refreshTime);
  }

  void _refreshTime() {
    _store.refreshTime();
    _waitForMidnight();
  }

  // Every page reads the colours when it is built: all of the app is built again, on the same page
  void _themeChanged() => setState(() {});

  void _showNotice(String? text) {
    _noticeTimer?.cancel();
    if (text != null) _noticeTimer = Timer(const Duration(seconds: 8), () => _showNotice(null));
    setState(() => _notice = text);
  }

  bool _saveFailed = false;

  /// A vote that could not be written would be gone at the next start: better to know now.
  void _checkSaved() {
    if (_personal.saveFailed == _saveFailed) return;
    _saveFailed = _personal.saveFailed;
    if (_saveFailed) _showNotice(tr.votesNotSaved(onThisDevice));
  }

  /// Votes given to a duplicate that the sync merged move to the film that absorbed it.
  void _applyMerges() {
    final merged = _store.data?.merged;
    if (merged != null && merged.isNotEmpty) _personal.applyMerges(merged);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    WidgetsBinding.instance.removeObserver(_phone);
    _midnight?.cancel();
    _store.removeListener(_applyMerges);
    _personal.removeListener(_checkSaved);
    _theme.removeListener(_themeChanged);
    widget.notifications?.stopWatchingReleases();
    _sync?.dispose();
    _foreground?.cancel();
    _noticeTimer?.cancel();
    _updateCheck?.cancel();
    if (widget.store == null) _store.dispose();
    if (widget.personal == null) _personal.dispose();
    if (widget.account == null) _account.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Above the navigator: the film and cinema pages opened on top see the votes too
    return ThemeScope(
      store: _theme,
      child: UpdateScope(
      store: widget.updates,
      child: NotificationScope(
        store: widget.notifications,
        child: AccountScope(
          store: _account,
          child: PersonalScope(
            store: _personal,
            child: MaterialApp(
              key: ValueKey((_theme.palette.id, CnvColors.light, tr.localeName)), // a new theme or language: everything built again
              title: 'CNV',
              debugShowCheckedModeBanner: false,
              theme: cnvTheme(),
              scrollBehavior: const CnvScrollBehavior(), // scrollbar on the vertical lists of the phone
              locale: Locale(tr.localeName),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              // On a wide screen (the browser on a PC) the app keeps a phone's width, centered.
              // The system text size is followed only up to x1.3, so the layouts do not break
              builder: (context, child) => MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: ColoredBox(
                  color: CnvColors.light ? CnvColors.surface2 : Colors.black,
                  child: Center(
                    child: ConstrainedBox(
                      // A wide screen uses all of it, with the layout made for it (widgets/wide.dart)
                      constraints: BoxConstraints(maxWidth: isWide(context) ? double.infinity : phoneWidth),
                      child: Stack(
                        children: [
                          child!,
                          Positioned(
                            top: MediaQuery.paddingOf(context).top + 8,
                            left: 16,
                            right: 16,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              transitionBuilder: (box, animation) => SlideTransition(
                                position: Tween(begin: const Offset(0, -1.2), end: Offset.zero).animate(animation),
                                child: FadeTransition(opacity: animation, child: box),
                              ),
                              child: _notice == null
                                  ? const SizedBox.shrink()
                                  : NotificationNotice(
                                      key: ValueKey(_notice),
                                      text: _notice!,
                                      onClose: () => _showNotice(null),
                                    ),
                            ),
                          ),
                          if (_curtain)
                            Positioned.fill(child: OpeningCurtain(onOpen: () => setState(() => _curtain = false))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              home: ListenableBuilder(
                listenable: Listenable.merge([_store, _firstRun]),
                builder: (context, _) => (_firstRun?.asking ?? false) && (_store.data?.cinemas.isNotEmpty ?? false)
                    ? MyCinemasPage(store: _store, first: true, onDone: (saved) => _firstRun!.finish(saved: saved))
                    : HomeShell(store: _store),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Changing the language or the dark theme in the settings, with the app open, changes it at once.
class _PhoneObserver with WidgetsBindingObserver {
  _PhoneObserver({required this.onLanguage, required this.onBrightness});

  final VoidCallback onLanguage;
  final VoidCallback onBrightness;

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (locales != null && useLanguage(locales)) onLanguage();
  }

  @override
  void didChangePlatformBrightness() => onBrightness();
}
