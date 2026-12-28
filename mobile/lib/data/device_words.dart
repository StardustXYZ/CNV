/// The few words that change between the app on the phone and the same app in a browser.
library;

import 'package:flutter/foundation.dart';

import '../l10n/tr.dart';

/// "su questo telefono" / "in questo browser"
String get onThisDevice => kIsWeb ? tr.onThisBrowser : tr.onThisPhone;

/// "sul telefono" / "nel browser"
String get onDevice => kIsWeb ? tr.inBrowser : tr.onPhone;
