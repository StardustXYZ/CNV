import 'package:web/web.dart' as web;

/// The icon in the browser's tab. The one of the installed web app cannot change.
Future<void> setAppIcon(String theme) async {
  final link = web.document.querySelector('link[rel="icon"]') as web.HTMLLinkElement?;
  link?.href = 'icons/favicon-$theme.png';
}
