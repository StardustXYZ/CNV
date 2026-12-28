import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/cinema_requests.dart';
import '../pages/account_page.dart' show AccountScope, openSignIn;
import '../theme.dart';
import 'labeled_field.dart';
import 'page_parts.dart';
import 'spring_sheet.dart';
import '../l10n/tr.dart';

/// "Manca un cinema?": the sheet to ask for one. "Accedi" closes it, and it comes back once
/// signed in.
Future<void> openCinemaRequests(BuildContext context) async {
  final account = AccountScope.of(context);
  final signIn = await showSpringBottomSheet<bool>(context: context, builder: (_) => const CinemaRequestSheet());
  if (signIn != true || !context.mounted) return;
  await openSignIn(context);
  if (context.mounted && account.user != null) await openCinemaRequests(context);
}

class CinemaRequestSheet extends StatefulWidget {
  const CinemaRequestSheet({super.key});

  @override
  State<CinemaRequestSheet> createState() => _CinemaRequestSheetState();
}

class _CinemaRequestSheetState extends State<CinemaRequestSheet> {
  final _name = TextEditingController(), _town = TextEditingController(), _link = TextEditingController();
  RequestRemote? _remote;
  String? _uid;
  List<CinemaRequest>? _sent; // null: not read yet
  bool _busy = false, _unread = false;
  (String, NoteTone)? _note;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final account = AccountScope.of(context);
    final uid = account.user?.verified ?? false ? account.user!.uid : null;
    if (uid == _uid) return;
    _uid = uid;
    _remote = uid == null ? null : account.requestsFor(uid);
    _sent = null;
    _note = null;
    _busy = _unread = false;
    _clear(); // what another account was writing
    if (_remote != null) _read();
  }

  void _clear() {
    for (final field in [_name, _town, _link]) {
      field.clear();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _town.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final remote = _remote;
    if (_unread) setState(() => _unread = false);
    List<CinemaRequest>? sent;
    try {
      sent = await remote!.fetch();
    } catch (err) {
      debugPrint('Richieste non lette: $err');
    }
    if (!mounted || remote != _remote) return; // another account meanwhile
    setState(() {
      _sent = sent;
      _unread = sent == null;
      if (_unread) _note = null;
    });
  }

  /// Runs [action], then reads the list again. After an error the list decides ([arrived]):
  /// the answer may have been lost with the change already made. If not even the list comes,
  /// it is not known, and the page asks to try again with the texts still there.
  Future<void> _do(
    Future<void> Function(RequestRemote remote) action, {
    required bool Function(List<CinemaRequest> sent) arrived,
    required String done,
    required String failed,
    VoidCallback? onDone,
  }) async {
    final remote = _remote!;
    setState(() {
      _busy = true;
      _note = null;
    });
    String? problem;
    try {
      await action(remote);
    } on AccountError catch (err) {
      problem = err.message;
    } catch (err) {
      debugPrint('$failed $err');
      problem = tr.checkConnection(failed);
    }
    if (!mounted || remote != _remote) return; // another account meanwhile: the sheet started again
    await _read();
    if (!mounted || remote != _remote) return;
    final sent = _sent;
    if (problem != null && sent != null && arrived(sent)) problem = null;
    if (problem == null) onDone?.call();
    setState(() {
      _busy = false;
      if (sent != null) _note = problem == null ? (done, NoteTone.ok) : (problem, NoteTone.warn);
    });
  }

  void _send() {
    final name = cleanRequestText(_name.text), town = cleanRequestText(_town.text), typed = _link.text.trim();
    final link = typed.isEmpty ? null : requestLink(typed);
    final problem = name.length < 2
        ? tr.requestNeedsName
        : town.length < 2
            ? tr.requestNeedsTown
            : typed.isNotEmpty && link == null
                ? tr.requestBadLink
                : null;
    if (problem != null) return setState(() => _note = (problem, NoteTone.warn));
    final id = freeRequestId([for (final r in _sent!) r.id])!; // with none free there is no button
    FocusScope.of(context).unfocus();
    _do(
      (remote) => remote.send(CinemaRequest(id: id, name: name, town: town, url: link)),
      arrived: (sent) => sent.any((r) => r.id == id && r.name == name && r.town == town && r.url == link),
      onDone: _clear,
      done: tr.requestSent,
      failed: tr.requestNotSent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.of(context);
    final sent = _sent;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), // above the keyboard
      child: SheetBody(
        title: tr.missingCinema,
        children: [
          Text(tr.requestIntro, style: CnvText.body),
          if (!account.available)
            StatusNote(tr.requestAccountOff, tone: NoteTone.warn)
          else if (account.user == null) ...[
            StatusNote(tr.requestNeedsAccount),
            FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(tr.signIn)),
          ] else if (_uid == null)
            StatusNote(tr.requestConfirmEmail, tone: NoteTone.warn)
          else if (_unread) ...[
            StatusNote(tr.requestsNotLoaded, tone: NoteTone.warn),
            OutlinedButton(onPressed: _read, child: Text(tr.retry)),
          ] else if (sent == null)
            StatusNote(tr.requestsLoading)
          else ...[
            if (sent.length < maxRequests)
              ..._form()
            else
              StatusNote(tr.requestsFull(maxRequests)),
            if (_note case (final text, final tone)) Semantics(liveRegion: true, child: StatusNote(text, tone: tone)),
            if (sent.isNotEmpty) _list(sent),
          ],
        ],
      ),
    );
  }

  List<Widget> _form() => [
        _field(tr.fieldName, _name, maxRequestName, hint: tr.fieldNameHint),
        _field(tr.fieldTown, _town, maxRequestTown),
        _field(tr.fieldLink, _link, maxRequestUrl, hint: 'https://', link: true),
        FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? tr.oneMoment : tr.sendRequest)),
        Text(tr.requestWhoReads, style: CnvText.secondary),
      ];

  Widget _field(String label, TextEditingController text, int max, {String? hint, bool link = false}) => LabeledField(
        label: label,
        child: TextField(
          key: ValueKey(label),
          controller: text,
          enabled: !_busy,
          maxLength: max,
          keyboardType: link ? TextInputType.url : null,
          autocorrect: false,
          textCapitalization: link ? TextCapitalization.none : TextCapitalization.words,
          textInputAction: link ? TextInputAction.done : TextInputAction.next,
          onSubmitted: link ? (_) => _send() : null,
          style: CnvText.body,
          decoration: fieldDecoration(hint: hint).copyWith(counterText: ''),
        ),
      );

  Widget _list(List<CinemaRequest> sent) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr.yourRequests, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          for (final r in sent)
            Row(
              children: [
                Expanded(child: Text('${r.name} · ${r.town}', style: CnvText.body)),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _do((remote) => remote.withdraw(r),
                          arrived: (sent) => !sent.any((other) => other.id == r.id),
                          done: tr.requestTakenBack, failed: tr.requestNotTakenBack),
                  child: Text(tr.takeBack, semanticsLabel: tr.takeBackOf(r.name)),
                ),
              ],
            ),
        ],
      );
}
