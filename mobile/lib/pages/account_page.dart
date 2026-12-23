import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/notifications.dart';
import '../data/personal.dart';
import '../theme.dart';
import '../widgets/bottom_padding.dart';
import '../widgets/page_parts.dart';
import '../widgets/spring_sheet.dart';
import '../widgets/letterboxd_widgets.dart' show say;
import '../widgets/vote_buttons.dart';
import '../data/device_words.dart';

/// Gives the pages the account (and rebuilds them when it changes).
class AccountScope extends InheritedNotifier<AccountStore> {
  const AccountScope({super.key, required AccountStore store, required super.child}) : super(notifier: store);

  static AccountStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AccountScope>()!.notifier!;
}

/// Gives the pages the notifications, when Firebase is there (null otherwise, as in the tests).
class NotificationScope extends InheritedNotifier<NotificationStore> {
  const NotificationScope({super.key, required NotificationStore? store, required super.child}) : super(notifier: store);

  static NotificationStore? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NotificationScope>()?.notifier;
}

/// Runs an account action and shows its error, if any.
Future<bool> _attempt(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } on AccountError catch (err) {
    if (context.mounted) say(context, err.message);
  } catch (err) {
    if (context.mounted) say(context, 'Qualcosa non ha funzionato: $err');
  }
  return false;
}

Future<void> _signOut(BuildContext context, AccountStore account) async {
  final ok = await askConfirm(
    context,
    title: 'Uscire dall’account?',
    text: 'I voti restano $onThisDevice e nell’account. Le modifiche fatte da ora in poi restano solo '
        '$onDevice, finché non rientri. Se entra un altro account, i tuoi voti vengono messi da parte per te.',
    confirm: 'Esci',
  );
  if (ok && context.mounted) await _attempt(context, account.signOut);
}

Future<void> _deleteAccount(BuildContext context, AccountStore account) async {
  final ok = await askConfirm(
    context,
    title: 'Eliminare l’account?',
    text: 'Cancello da Firebase i tuoi voti, i film visti, i telefoni registrati per le notifiche e '
        'l’account stesso. Non si può annullare. I voti $onThisDevice restano.',
    confirm: 'Elimina',
    danger: true,
  );
  if (!ok || !context.mounted) return;
  var deleted = false;
  Future<void> delete() async {
    try {
      await account.deleteAccount();
    } on ReauthNeeded catch (need) {
      // Firebase wants a recent sign-in: Google's window, or the password, then again
      String? password;
      if (!need.google) {
        if (!context.mounted) return;
        password = await _askPassword(context, account.user?.email ?? '');
        if (password == null) return; // closed: nothing deleted
      }
      await account.reauthenticate(password: password);
      await account.deleteAccount();
    }
    deleted = true;
  }

  if (await _attempt(context, delete) && deleted && context.mounted) say(context, 'Account eliminato.');
}

/// The password again, before deleting an e-mail account (null if the window is closed).
Future<String?> _askPassword(BuildContext context, String email) =>
    showDialog<String>(context: context, builder: (_) => _PasswordDialog(email: email));

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.email});

  final String email;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _field = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CnvDialog(
      title: 'Conferma chi sei',
      confirm: 'Conferma',
      onConfirm: () => Navigator.of(context).pop(_field.text),
      children: [
        Text('Per sicurezza scrivi di nuovo la password di ${widget.email}.', style: CnvText.body),
        _LabeledField(
          label: 'Password',
          child: TextField(
            key: const ValueKey('password'),
            controller: _field,
            obscureText: _hidden,
            autofocus: true,
            style: CnvText.body,
            onSubmitted: (v) => Navigator.of(context).pop(v),
            decoration: _fieldDecoration(
              suffix: IconButton(
                tooltip: _hidden ? 'Mostra la password' : 'Nascondi la password',
                icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                onPressed: () => setState(() => _hidden = !_hidden),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The top of the Profilo page, a cinema ticket: who is signed in and, under the tear line, how
/// many films have each vote.
class AccountTicket extends StatelessWidget {
  const AccountTicket({super.key});

  static const _headHeight = 80.0;

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.of(context);
    final personal = PersonalScope.of(context);
    final user = account.user;
    final name = user?.name ?? '';
    // Without a name (an account made with the e-mail) the e-mail is enough
    final title = user == null ? 'Senza account' : name;
    final subtitle = user?.email ?? (account.available ? 'I voti restano $onThisDevice' : "L'accesso non è disponibile $onThisDevice.");
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: CnvColors.surface,
        shape: _TearTicketBorder(tear: _headHeight, side: BorderSide(color: CnvColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _headHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: CnvColors.accent.withValues(alpha: 0.16), shape: BoxShape.circle),
                    child: name.isEmpty
                        ? Icon(Icons.person_outline, size: 26, color: CnvColors.accent)
                        : ExcludeSemantics(
                            child: Text(
                              name.characters.first.toUpperCase(),
                              style: CnvText.number.copyWith(fontSize: 26, color: CnvColors.accent),
                            ),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (title.isNotEmpty)
                          Text(
                            title.toUpperCase(),
                            semanticsLabel: title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CnvText.number.copyWith(fontSize: 26),
                          ),
                        Text(subtitle, maxLines: title.isEmpty ? 2 : 1, overflow: TextOverflow.ellipsis, style: CnvText.secondary),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Row(
              children: [
                for (final v in votes)
                  Expanded(
                    child: _VoteCount(vote: v, count: personal.votesById.values.where((x) => x == v).length),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// How many films have a vote, in the colour of the vote.
class _VoteCount extends StatelessWidget {
  const _VoteCount({required this.vote, required this.count});

  final String vote;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = voteColors[vote]!;
    return Semantics(
      label: '$count ${voteTitles[vote]}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$count', style: CnvText.number.copyWith(fontSize: 34, color: color)),
            const SizedBox(width: 8),
            Icon(voteIcons[vote], size: 22, color: color),
          ],
        ),
      ),
    );
  }
}

/// A ticket with a notch on each side at the tear line, which is dashed.
class _TearTicketBorder extends ShapeBorder {
  const _TearTicketBorder({required this.tear, required this.side});

  static const _notch = 8.0;
  final double tear; // from the top
  final BorderSide side;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(rect.left, rect.top + tear), radius: _notch))
      ..addOval(Rect.fromCircle(center: Offset(rect.right, rect.top + tear), radius: _notch));
    final card = Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(CnvSizes.cardRadius)));
    return Path.combine(PathOperation.difference, card, notches);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final line = side.toPaint();
    canvas.drawPath(getOuterPath(rect), line);
    final y = rect.top + tear;
    for (var x = rect.left + _notch + 6; x < rect.right - _notch - 6; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(x + 5, y), line);
    }
  }

  @override
  ShapeBorder scale(double t) => _TearTicketBorder(tear: tear * t, side: side.scale(t));
}

/// The two ways to sign in, from "Accedi" and from "Notifiche" without an account.
Future<void> openSignIn(BuildContext context) async {
  final account = AccountScope.of(context);
  final google = await showSpringBottomSheet<bool>(
    context: context,
    builder: (sheet) => SheetBody(
      title: 'Accedi',
      children: [
        const Text(
          '${kIsWeb ? "Con l'account i tuoi voti si salvano anche online e sono gli stessi dell’app sul telefono." : "Con l'account i tuoi voti si salvano anche online e li ritrovi su un altro telefono, e puoi ricevere le notifiche dei film nuovi in sala."} '
          'CNV funziona anche senza.',
          style: CnvText.body,
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(sheet).pop(true),
          icon: const Icon(Icons.person_outline),
          label: const Text('Accedi con Google'),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(sheet).pop(false),
          icon: const Icon(Icons.mail_outline),
          label: const Text('Accedi con email e password'),
        ),
      ],
    ),
  );
  if (google == null || !context.mounted) return;
  if (google) {
    await _attempt(context, account.signInWithGoogle);
  } else {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EmailLoginPage(account: account)));
  }
}

/// Under the ticket: "Accedi", or what the account still needs (the e-mail to confirm, votes that
/// do not get there). Nothing when all is well.
class AccountStatus extends StatelessWidget {
  const AccountStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.of(context);
    final personal = PersonalScope.of(context);
    final user = account.user;
    final children = <Widget>[];

    if (user == null) {
      if (account.available) {
        children.add(
          FilledButton(onPressed: account.busy ? null : () => openSignIn(context), child: const Text('Accedi')),
        );
      }
    } else {
      if (!user.verified) {
        children.addAll([
          StatusNote(
            'Ti ho mandato un’email di conferma a ${user.email}. Apri il link che contiene (guarda anche nello spam), '
            'poi torna qui e tocca “Ho confermato”.',
            tone: NoteTone.warn,
          ),
          FilledButton(
            onPressed: account.busy
                ? null
                : () => _attempt(context, () async {
                    if (!await account.reloadVerified() && context.mounted) {
                      say(context, 'L’email non risulta ancora confermata.');
                    }
                  }),
            child: const Text('Ho confermato'),
          ),
          OutlinedButton(
            onPressed: account.busy
                ? null
                : () => _attempt(context, () async {
                    await account.sendVerification();
                    if (context.mounted) say(context, 'Email di conferma mandata di nuovo.');
                  }),
            child: const Text('Rimanda l’email'),
          ),
        ]);
      } else {
        switch (account.admission) {
          case Admission.checking:
          case Admission.none:
            children.add(const StatusNote('Controllo l’account…'));
          case Admission.admitted:
            if (personal.sync == SyncState.error || (personal.sync == SyncState.connected && personal.pending)) {
              children.add(const SyncStatus());
            }
          case Admission.notAdmitted:
            children.add(
              const StatusNote(
                'Firebase non accetta ancora questo account: esci, rientra e tocca “Riprova”.',
                tone: NoteTone.warn,
              ),
            );
          case Admission.error:
            children.add(
              const StatusNote(
                'Non riesco a controllare l’account. Controlla la connessione e riprova.',
                tone: NoteTone.warn,
              ),
            );
        }
        if (account.admission == Admission.notAdmitted || account.admission == Admission.error) {
          children.add(
            OutlinedButton(onPressed: account.busy ? null : account.checkAdmission, child: const Text('Riprova')),
          );
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in children) ...[const SizedBox(height: 12), c],
      ],
    );
  }
}

/// The bottom of the Profilo page: sign out and delete the account.
class AccountActions extends StatelessWidget {
  const AccountActions({super.key});

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.of(context);
    if (!account.available || account.user == null) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        children: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: CnvColors.text,
              minimumSize: const Size(0, CnvSizes.touchTarget),
            ),
            onPressed: account.busy ? null : () => _signOut(context, account),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Esci'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: CnvColors.red,
              minimumSize: const Size(0, CnvSizes.touchTarget),
            ),
            onPressed: account.busy ? null : () => _deleteAccount(context, account),
            child: const Text('Elimina l’account'),
          ),
        ],
      ),
    );
  }
}

/// Sign in or create an account with e-mail and password, or get a new password.
class EmailLoginPage extends StatefulWidget {
  const EmailLoginPage({super.key, required this.account});

  final AccountStore account;

  @override
  State<EmailLoginPage> createState() => _EmailLoginPageState();
}

class _EmailLoginPageState extends State<EmailLoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _hidden = true;
  String? _problem;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim(), password = _password.text;
    setState(() => _problem = !looksLikeEmail(email)
        ? 'Scrivi un indirizzo email valido.'
        : password.length < 6
            ? 'La password deve avere almeno 6 caratteri.'
            : null);
    if (_problem != null) return;
    try {
      await (_register ? widget.account.register(email, password) : widget.account.signInWithEmail(email, password));
      if (mounted) Navigator.of(context).pop();
    } on AccountError catch (err) {
      if (mounted) setState(() => _problem = err.message); // under the fields, where the eyes are
    } catch (err) {
      if (mounted) setState(() => _problem = 'Qualcosa non ha funzionato: $err');
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!looksLikeEmail(email)) {
      setState(() => _problem = 'Scrivi prima la tua email, poi tocca di nuovo “Password dimenticata?”.');
      return;
    }
    final ok = await _attempt(context, () => widget.account.sendPasswordReset(email));
    if (ok && mounted) say(context, 'Ti ho mandato un’email per scegliere una nuova password.');
  }

  Future<void> _google() async {
    if (await _attempt(context, widget.account.signInWithGoogle) && mounted && widget.account.user != null) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.account,
      builder: (context, _) {
        final busy = widget.account.busy;
        const gap = SizedBox(height: 16);
        return Title(
          title: 'Accedi · CNV',
          color: CnvColors.background,
          child: Scaffold(
            appBar: AppBar(),
            body: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 8, CnvSizes.pageMargin, 0)
                  .copyWith(bottom: BottomPadding.of(context, minimum: 24)),
              children: [
                Text(_register ? 'CREA UN ACCOUNT' : 'ACCEDI',
                    semanticsLabel: _register ? 'Crea un account' : 'Accedi', style: CnvText.pageTitle),
                const SizedBox(height: 6),
                Text(
                  'Con l’account i voti si salvano anche online e li ritrovi su un altro '
                  '${kIsWeb ? 'dispositivo' : 'telefono'}.',
                  style: CnvText.body.copyWith(color: CnvColors.textMuted),
                ),
                gap,
                FilledButton.tonalIcon(
                  onPressed: busy ? null : _google,
                  icon: const Icon(Icons.person_outline, size: 19),
                  label: const Text('Accedi con Google'),
                ),
                gap,
                Row(
                  children: [
                    Expanded(child: Divider(height: 1)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text('oppure con email', style: CnvText.secondary),
                    ),
                    Expanded(child: Divider(height: 1)),
                  ],
                ),
                gap,
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    minimumSize: const Size(0, CnvSizes.touchTarget),
                    textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  segments: const [
                    ButtonSegment(value: false, label: Text('Ho già un account')),
                    ButtonSegment(value: true, label: Text('Sono nuovo')),
                  ],
                  selected: {_register},
                  onSelectionChanged: (s) => setState(() {
                    _register = s.first;
                    _problem = null;
                  }),
                ),
                gap,
                _LabeledField(
                  label: 'Email',
                  child: TextField(
                    key: const ValueKey('email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    style: CnvText.body,
                    decoration: _fieldDecoration(hint: 'nome@esempio.it'),
                  ),
                ),
                gap,
                _LabeledField(
                  label: 'Password',
                  child: TextField(
                    key: const ValueKey('password'),
                    controller: _password,
                    obscureText: _hidden,
                    textInputAction: TextInputAction.done,
                    autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                    onSubmitted: (_) => _submit(),
                    style: CnvText.body,
                    decoration: _fieldDecoration(
                      suffix: IconButton(
                        tooltip: _hidden ? 'Mostra la password' : 'Nascondi la password',
                        icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                        onPressed: () => setState(() => _hidden = !_hidden),
                      ),
                    ),
                  ),
                ),
                if (_register) ...[
                  const SizedBox(height: 6),
                  Text('Almeno 6 caratteri', style: CnvText.secondary),
                ],
                if (_problem != null) ...[
                  gap,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.error_outline, size: 18, color: CnvColors.red),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_problem!, style: CnvText.body.copyWith(color: CnvColors.red))),
                    ],
                  ),
                ],
                gap,
                FilledButton(
                  onPressed: busy ? null : _submit,
                  child: Text(busy ? 'Un momento…' : (_register ? 'Crea l’account' : 'Accedi')),
                ),
                if (_register) ...[
                  gap,
                  Text(
                    'Ti arriva un’email di conferma: l’account vale solo dopo aver aperto il suo link.',
                    style: CnvText.secondary,
                  ),
                ] else ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: busy ? null : _reset,
                    style: TextButton.styleFrom(
                      foregroundColor: CnvColors.accent,
                      textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Password dimenticata?'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

InputDecoration _fieldDecoration({String? hint, Widget? suffix}) {
  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(CnvSizes.buttonRadius), borderSide: BorderSide(color: c));
  return InputDecoration(
    hintText: hint,
    hintStyle: CnvText.body.copyWith(color: CnvColors.textMuted),
    filled: true,
    fillColor: CnvColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    suffixIcon: suffix,
    enabledBorder: border(CnvColors.border),
    focusedBorder: border(CnvColors.accent),
    border: border(CnvColors.border),
  );
}

/// A field with its name written above it, as in the Accedi page.
class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Semantics(label: label, child: child),
      ],
    );
  }
}

/// Where the votes stand with the account: being linked, saved, waiting, or a problem.
class SyncStatus extends StatelessWidget {
  const SyncStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final personal = PersonalScope.of(context);
    final (text, tone) = switch (personal.sync) {
      SyncState.off || SyncState.connecting => ('Collego i tuoi voti all’account…', NoteTone.info),
      SyncState.connected when personal.pending => (
        'Voti salvati $onDevice: arrivano all’account appena c’è connessione.',
        NoteTone.warn,
      ),
      SyncState.connected => ('I tuoi voti sono salvati anche nell’account.', NoteTone.ok),
      SyncState.error => (personal.syncError ?? 'I voti non arrivano all’account.', NoteTone.warn),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatusNote(text, tone: tone),
        if (personal.sync == SyncState.error) ...[
          const SizedBox(height: 16),
          OutlinedButton(onPressed: personal.reconnect, child: const Text('Riprova a collegare i voti')),
        ],
      ],
    );
  }
}

/// The row "Notifiche" of Profilo: the choice made, and the sheet to change it.
class NotificationsRow extends StatelessWidget {
  const NotificationsRow({super.key});

  /// The row is there only where notifications can arrive (not in the browser).
  static bool shown(BuildContext context) =>
      NotificationScope.of(context) != null && AccountScope.of(context).available;

  @override
  Widget build(BuildContext context) {
    final store = NotificationScope.of(context)!;
    final account = AccountScope.of(context);
    final signedIn = (account.user?.verified ?? false) && account.admission == Admission.admitted;
    return ProfileRow(
      icon: Icons.notifications_none,
      title: 'Notifiche',
      value: !signedIn
          ? const Text('Serve l’account')
          : store.problem != null
          ? Icon(Icons.warning_amber_rounded, size: 20, color: CnvColors.yellow, semanticLabel: 'C’è un problema')
          : TextWithBookmark(notifyLabels[store.mode]!, textAlign: TextAlign.end),
      onTap: signedIn
          ? () => showSpringBottomSheet<void>(context: context, builder: (_) => const _NotificationsSheet())
          : account.user == null
          ? () => openSignIn(context)
          : null, // signed in but not confirmed yet: the note under the ticket says what to do
    );
  }
}

/// Every film new in theaters, only the ones marked V, or none; and the last days.
class _NotificationsSheet extends StatelessWidget {
  const _NotificationsSheet();

  @override
  Widget build(BuildContext context) {
    final store = NotificationScope.of(context)!;
    final enabled = store.ready && !store.busy;
    return Material(
      type: MaterialType.transparency,
      child: SheetBody(
        title: 'Notifiche',
        children: [
        const TextWithBookmark(
          'Quando arrivano film nuovi nei cinema che segui. Con “Solo i miei {V}” solo quelli segnati {V}.',
          style: CnvText.body,
        ),
        SegmentedButton<String>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            minimumSize: const Size(0, CnvSizes.touchTarget),
            textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600),
          ),
          segments: [
            for (final m in notifyModes)
              ButtonSegment(
                value: m,
                label: TextWithBookmark(notifyLabels[m]!, textAlign: TextAlign.center),
              ),
          ],
          selected: {store.mode},
          onSelectionChanged: enabled ? (s) => store.setMode(s.first) : null,
        ),
        const Divider(height: 1),
        MergeSemantics(
          child: InkWell(
            onTap: enabled ? () => store.setLastDays(!store.lastDays) : null,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWithBookmark('Ultimi giorni dei miei {V}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                      SizedBox(height: 2),
                      TextWithBookmark(
                        'Un avviso quando un film segnato {V} sta per lasciare tutti i cinema.',
                        style: CnvText.secondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Switch(value: store.lastDays, onChanged: enabled ? store.setLastDays : null),
              ],
            ),
          ),
        ),
        if (store.loading || store.busy) const LinearProgressIndicator(minHeight: 2),
        if (store.problem case final p?) StatusNote(p, tone: NoteTone.warn),
        ],
      ),
    );
  }
}
