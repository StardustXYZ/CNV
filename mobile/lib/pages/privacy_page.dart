import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/device_words.dart';
import '../theme.dart';
import '../widgets/bottom_padding.dart';
import '../widgets/wide.dart';

/// "Privacy": what CNV keeps, where, who sees it, and how to delete it. In plain words.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  static const privacyPage = 'stardustxyz.github.io/CNV/privacy.html';
  static const deletePage = 'stardustxyz.github.io/CNV/elimina-account.html';

  static const _sections = [
    (
      'Senza account',
      'I voti, i film visti e quello che hai portato su Letterboxd restano solo $onThisDevice. '
          'CNV scarica i programmi dei cinema e le locandine (da TMDB), ma non manda niente di tuo.'
    ),
    (
      'Posizione e mappa',
      'La posizione è facoltativa: CNV la legge quando tocchi “Usa la mia posizione” e, se scegli '
          'l’ordine per distanza, quando apri “I miei cinema”. Lo fa solo con l’app aperta e in modo approssimativo (circa 1 km). Serve a ordinare i cinema per distanza. Resta '
          '$onThisDevice, non viene salvata e non arriva a CNV. Le immagini della mappa vengono dai server di '
          'OpenStreetMap, che vedono il tuo indirizzo IP e la zona di mappa che guardi, non la tua posizione.'
    ),
    (
      'Con l’account',
      'L’account usa Firebase, un servizio di Google. Lì sono salvati: la tua email (e il nome, se '
          'entri con Google), i tuoi voti, i film visti con giorno e cinema, cosa hai già portato su '
          'Letterboxd, i cinema che non segui, quelli che chiedi di aggiungere, la scelta delle notifiche e un codice per ogni telefono dove le hai attivate. '
          'Quando esci, i voti spariscono $onThisDevice e restano nell’account. Le modifiche non ancora '
          'arrivate all’account restano da parte $onThisDevice, finché non rientri.'
    ),
    (
      'Chi vede i tuoi dati',
      'Nell’app nessun altro: ogni account legge e scrive solo i suoi dati. Chi gestisce CNV ha però '
          'accesso alla console di Firebase, dove i dati si potrebbero vedere: non li guarda, non li '
          'condivide e non li usa per altro. Fanno eccezione le richieste di “Manca un cinema?” (nome, '
          'paese e link): chi gestisce CNV le legge per decidere quali cinema aggiungere, senza guardare chi le ha mandate.'
    ),
    (
      'Notifiche',
      'Se attivi le notifiche dei film nuovi, su Android CNV programma “Esce oggi” per la mezzanotte '
          'del primo spettacolo. Per evitare doppioni salva su Firebase, per ogni telefono, i codici '
          'dei film e le date degli avvisi programmati. Il programma su GitHub legge questi dati, le tue '
          'scelte, i tuoi voti e i codici dei telefoni. Ti manda le altre novità e, se li hai chiesti, '
          'gli ultimi giorni dei film che vuoi vedere. Non salva questi dati altrove e non scrive nel registro né '
          'la tua email né i tuoi voti.'
    ),
    (
      'Cosa non fa',
      'Niente pubblicità, niente statistiche su come usi l’app, niente dati venduti o dati a terzi '
          'oltre a Google (Firebase) e GitHub, che servono per far funzionare account e notifiche, e a '
          'OpenStreetMap per la mappa.'
    ),
    (
      'Cancellare i dati',
      'Nella pagina Profilo, con l’account aperto, “Elimina l’account” cancella da Firebase i tuoi voti, i '
          'cinema chiesti, i telefoni registrati e l’account stesso; se qualcosa resta indietro, la pulizia notturna su GitHub '
          'lo cancella, di solito entro un giorno. Puoi chiedere la cancellazione anche senza l’app, dalla pagina '
          '$deletePage. '
          'Eliminando l’account da qui, i suoi voti spariscono anche $onThisDevice; su altri dispositivi restano '
          'finché non ${kIsWeb ? 'cancelli i dati del sito o ' : ''}disinstalli l’app. Senza account basta '
          '${kIsWeb ? 'cancellare i dati del sito' : 'disinstallare l’app'}. '
          'Questa informativa è anche sul web: $privacyPage.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final side = sideMargin(context, 720);
    return Title(
      title: 'Privacy · CNV',
      color: CnvColors.background,
      child: Scaffold(
        appBar: AppBar(),
        body: ListView(
          padding: EdgeInsets.fromLTRB(side, 8, side, BottomPadding.of(context, minimum: 28)),
          children: [
            Text('PRIVACY', semanticsLabel: 'Privacy', style: CnvText.pageTitle),
            const SizedBox(height: 6),
            Text('Quali dati usa CNV', style: CnvText.body.copyWith(color: CnvColors.textMuted)),
            for (final (title, text) in _sections) ...[
              SectionTitle(title, margin: const EdgeInsets.only(top: 22, bottom: 8)),
              Text(text, style: CnvText.body),
            ],
          ],
        ),
      ),
    );
  }
}
