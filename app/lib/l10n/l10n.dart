import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// The app's languages: German, French, Italian (national languages) and English.
const supportedLanguages = ['de', 'fr', 'it', 'en'];

AppLocalizations _t = lookupAppLocalizations(const Locale('en'));

/// Texts in the current language. Also usable outside widgets (error messages in the data layer);
/// the app sets it whenever the language changes, see [setLocalizations].
AppLocalizations get t => _t;

void setLocalizations(AppLocalizations l) => _t = l;

/// The language to ask the real-time API for: the device language if the app supports it.
String apiLanguage(Locale locale) => supportedLanguages.contains(locale.languageCode) ? locale.languageCode : 'en';
