import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/notifications.dart';
import '../data/personal.dart';
import '../theme.dart';
import '../widgets/bottom_padding.dart';
import '../widgets/cinema_shapes.dart';
import '../widgets/labeled_field.dart';
import '../widgets/page_parts.dart';
import '../widgets/spring_sheet.dart';
import '../widgets/letterboxd_widgets.dart' show saveVotesCopy, say;
import '../widgets/vote_buttons.dart';
import '../widgets/wide.dart';
import '../data/device_words.dart';
import '../l10n/tr.dart';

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
    if (context.mounted) say(context, tr.somethingWrong(err));
  }
  return false;
}

Future<void> _signOut(BuildContext context, AccountStore account) async {
  final personal = PersonalScope.read(context);
  final user = account.user;
  final inAccount = user != null && personal.belongsTo(user.uid);
  final ok = await askConfirm(
    context,
    title: tr.signOutAsk,
    text: inAccount
        ? tr.signOutText(onThisDevice, personal.unsent ? tr.signOutUnsent : '')
        : tr.signOutNotLinked(onThisDevice),
    confirm: tr.signOut,
  );
  if (ok && context.mounted) await _attempt(context, account.signOut);
}

Future<void> _deleteAccount(BuildContext context, AccountStore account) async {
  final user = account.user; // the one of the question: it may change while the windows are open
  if (user == null) return;
  final personal = PersonalScope.read(context);
  final inAccount = personal.belongsTo(user.uid);
  final ok = await askConfirm(
    context,
    title: tr.deleteAsk,
    text: tr.deleteText(inAccount ? tr.deleteVotesGone(onThisDevice) : tr.deleteVotesStay(onThisDevice)),
    extra: !inAccount
        ? null
        : Builder(
            builder: (dialog) => FilledButton.tonalIcon(
              onPressed: () => saveVotesCopy(dialog, personal, DateTime.now()),
              icon: const Icon(Icons.save_outlined, size: 19),
              label: Text(tr.saveCopy),
            ),
          ),
    confirm: tr.delete,
    danger: true,
  );
  if (!ok || !context.mounted) return;
  var deleted = false;
  Future<void> delete() async {
    try {
      await account.deleteAccount(user.uid);
    } on ReauthNeeded catch (need) {
      // Firebase wants a recent sign-in: Google's window, or the password, then again
      String? password;
      if (!need.google) {
        if (!context.mounted) return;
        password = await _askPassword(context, user.email);
        if (password == null) return; // closed: nothing deleted
      }
      await account.reauthenticate(user.uid, password: password);
      await account.deleteAccount(user.uid);
    }
    deleted = true;
  }

  if (await _attempt(context, delete) && deleted && context.mounted) say(context, tr.accountDeleted);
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
      title: tr.confirmWho,
      confirm: tr.confirm,
      onConfirm: () => Navigator.of(context).pop(_field.text),
      children: [
        Text(tr.confirmPassword(widget.email), style: CnvText.body),
        LabeledField(
          label: tr.password,
          child: TextField(
            key: const ValueKey('password'),
            controller: _field,
            obscureText: _hidden,
            autofocus: true,
            style: CnvText.body,
            onSubmitted: (v) => Navigator.of(context).pop(v),
            decoration: fieldDecoration(
              suffix: IconButton(
                tooltip: _hidden ? tr.showPassword : tr.hidePassword,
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
    final title = user == null ? tr.noAccount : name;
    final subtitle = user?.email ?? (account.available ? tr.votesStay(onThisDevice) : tr.signInUnavailableHere(onThisDevice));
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
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      const TicketBorder(radius: CnvSizes.cardRadius, notch: _notch).outline(rect, rect.top + tear);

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
      title: tr.signIn,
      children: [
        Text(
          tr.signInWhy(kIsWeb ? tr.signInWhyWeb : tr.signInWhyPhone),
          style: CnvText.body,
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(sheet).pop(true),
          icon: const Icon(Icons.person_outline),
          label: Text(tr.signInGoogle),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(sheet).pop(false),
          icon: const Icon(Icons.mail_outline),
          label: Text(tr.signInEmail),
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
          FilledButton(onPressed: account.busy ? null : () => openSignIn(context), child: Text(tr.signIn)),
        );
      }
    } else {
      if (!user.verified) {
        children.addAll([
          StatusNote(
            tr.confirmEmailSent(user.email),
            tone: NoteTone.warn,
          ),
          FilledButton(
            onPressed: account.busy
                ? null
                : () => _attempt(context, () async {
                    if (!await account.reloadVerified() && context.mounted) {
                      say(context, tr.emailNotConfirmed);
                    }
                  }),
            child: Text(tr.iConfirmed),
          ),
          OutlinedButton(
            onPressed: account.busy
                ? null
                : () => _attempt(context, () async {
                    await account.sendVerification();
                    if (context.mounted) say(context, tr.emailSentAgain);
                  }),
            child: Text(tr.sendEmailAgain),
          ),
        ]);
      } else {
        switch (account.admission) {
          case Admission.checking:
          case Admission.none:
            children.add(StatusNote(tr.checkingAccount));
          case Admission.admitted:
            if (personal.sync == SyncState.error || (personal.sync == SyncState.connected && personal.pending)) {
              children.add(const SyncStatus());
            }
          case Admission.notAdmitted:
            children.add(
              StatusNote(
                tr.accountRefused,
                tone: NoteTone.warn,
              ),
            );
          case Admission.error:
            children.add(
              StatusNote(
                tr.cantCheckAccount,
                tone: NoteTone.warn,
              ),
            );
        }
        if (account.admission == Admission.notAdmitted || account.admission == Admission.error) {
          children.add(
            OutlinedButton(onPressed: account.busy ? null : account.checkAdmission, child: Text(tr.retry)),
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
            label: Text(tr.signOut),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: CnvColors.red,
              minimumSize: const Size(0, CnvSizes.touchTarget),
            ),
            onPressed: account.busy ? null : () => _deleteAccount(context, account),
            child: Text(tr.deleteAccount),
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
        ? tr.badEmail
        : password.length < 6
            ? tr.shortPassword
            : null);
    if (_problem != null) return;
    try {
      await (_register ? widget.account.register(email, password) : widget.account.signInWithEmail(email, password));
      if (mounted) Navigator.of(context).pop();
    } on AccountError catch (err) {
      if (mounted) setState(() => _problem = err.message); // under the fields, where the eyes are
    } catch (err) {
      if (mounted) setState(() => _problem = tr.somethingWrong(err));
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!looksLikeEmail(email)) {
      setState(() => _problem = tr.emailFirst);
      return;
    }
    final ok = await _attempt(context, () => widget.account.sendPasswordReset(email));
    if (ok && mounted) say(context, tr.resetSent);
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
        final side = sideMargin(context, 440);
        return Title(
          title: tr.signInTitle,
          color: CnvColors.background,
          child: Scaffold(
            appBar: AppBar(),
            body: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(side, 8, side, BottomPadding.of(context, minimum: 24)),
              children: [
                Text(_register ? tr.createAccountUpper : tr.signInUpper,
                    semanticsLabel: _register ? tr.createAccount : tr.signIn, style: CnvText.pageTitle),
                const SizedBox(height: 6),
                Text(
                  tr.signInIntro(kIsWeb ? tr.aDevice : tr.aPhone),
                  style: CnvText.body.copyWith(color: CnvColors.textMuted),
                ),
                gap,
                FilledButton.tonalIcon(
                  onPressed: busy ? null : _google,
                  icon: const Icon(Icons.person_outline, size: 19),
                  label: Text(tr.signInGoogle),
                ),
                gap,
                Row(
                  children: [
                    Expanded(child: Divider(height: 1)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(tr.orWithEmail, style: CnvText.secondary),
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
                  segments: [
                    ButtonSegment(value: false, label: Text(tr.haveAccount)),
                    ButtonSegment(value: true, label: Text(tr.iAmNew)),
                  ],
                  selected: {_register},
                  onSelectionChanged: (s) => setState(() {
                    _register = s.first;
                    _problem = null;
                  }),
                ),
                gap,
                LabeledField(
                  label: tr.email,
                  child: TextField(
                    key: const ValueKey('email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    style: CnvText.body,
                    decoration: fieldDecoration(hint: tr.emailHint),
                  ),
                ),
                gap,
                LabeledField(
                  label: tr.password,
                  child: TextField(
                    key: const ValueKey('password'),
                    controller: _password,
                    obscureText: _hidden,
                    textInputAction: TextInputAction.done,
                    autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                    onSubmitted: (_) => _submit(),
                    style: CnvText.body,
                    decoration: fieldDecoration(
                      suffix: IconButton(
                        tooltip: _hidden ? tr.showPassword : tr.hidePassword,
                        icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                        onPressed: () => setState(() => _hidden = !_hidden),
                      ),
                    ),
                  ),
                ),
                if (_register) ...[
                  const SizedBox(height: 6),
                  Text(tr.sixCharacters, style: CnvText.secondary),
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
                  child: Text(busy ? tr.oneMoment : (_register ? tr.createTheAccount : tr.signIn)),
                ),
                if (_register) ...[
                  gap,
                  Text(
                    tr.confirmEmailNote,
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
                    child: Text(tr.forgotPassword),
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

/// Where the votes stand with the account: being linked, saved, waiting, or a problem.
class SyncStatus extends StatelessWidget {
  const SyncStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final personal = PersonalScope.of(context);
    final (text, tone) = switch (personal.sync) {
      SyncState.off || SyncState.connecting => (tr.linkingVotes, NoteTone.info),
      SyncState.connected when personal.pending => (
        tr.votesSavedOffline(onDevice),
        NoteTone.warn,
      ),
      SyncState.connected => (tr.votesInAccount, NoteTone.ok),
      SyncState.error => (personal.syncError ?? tr.votesNotArriving, NoteTone.warn),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatusNote(text, tone: tone),
        if (personal.sync == SyncState.error) ...[
          const SizedBox(height: 16),
          OutlinedButton(onPressed: personal.reconnect, child: Text(tr.linkAgain)),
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
      title: tr.notifications,
      value: !signedIn
          ? Text(tr.needsAccount)
          : store.problem != null
          ? Icon(Icons.warning_amber_rounded, size: 20, color: CnvColors.yellow, semanticLabel: tr.thereIsProblem)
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
        title: tr.notifications,
        children: [
        TextWithBookmark(
          tr.notificationsText('{V}'),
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
                      TextWithBookmark(tr.lastDaysTitle('{V}'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                      SizedBox(height: 2),
                      TextWithBookmark(
                        tr.lastDaysText('{V}'),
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
