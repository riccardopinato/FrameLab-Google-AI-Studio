import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

const _english = Locale('en');

/// Resolve persisted language tags without falling back to an unrelated region.
Locale resolveManualLocale(String? code) {
  final tag = (code ?? '').trim().replaceAll('_', '-').toLowerCase();
  final supported = AppLocalizations.supportedLocales;
  for (final locale in supported) {
    if (locale.toLanguageTag().toLowerCase() == tag) return locale;
  }
  final language = tag.split('-').first;
  for (final locale in supported) {
    if (locale.languageCode == language &&
        locale.countryCode == null &&
        locale.scriptCode == null) {
      return locale;
    }
  }
  return _english;
}

/// Preserve OS preference order while excluding unsupported language families.
Locale resolveDeviceLocales(List<Locale>? preferred, Iterable<Locale> supported) {
  final languages = supported.map((locale) => locale.languageCode).toSet();
  final compatible = preferred
          ?.where((locale) => languages.contains(locale.languageCode))
          .toList() ??
      const <Locale>[];
  if (compatible.isEmpty) return _english;
  return basicLocaleListResolution(compatible, supported);
}
