/// The icon of the app in the colour of the theme: on the home screen (Android) or in the tab (web).
library;

export 'app_icon_io.dart' if (dart.library.js_interop) 'app_icon_web.dart';
