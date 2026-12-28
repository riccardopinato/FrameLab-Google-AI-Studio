import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/l10n/app_localizations.dart';
import 'package:framelab/l10n/locale_policy.dart';

void main() {
  test('manual locales use exact tag, base language, then English', () {
    const cases = <String?, Locale>{
      'it': Locale('it'),
      'pt': Locale('pt'),
      'pt-BR': Locale('pt', 'BR'),
      'pt-PT': Locale('pt'),
      'en-US': Locale('en'),
      ' PT_br ': Locale('pt', 'BR'),
      'xx-BR': Locale('en'),
      'zz': Locale('en'),
      '': Locale('en'),
      null: Locale('en'),
    };
    for (final entry in cases.entries) {
      expect(resolveManualLocale(entry.key), entry.value, reason: '${entry.key}');
    }
  });

  test('device locales never match a country from an unknown language', () {
    const supported = AppLocalizations.supportedLocales;
    expect(resolveDeviceLocales([const Locale('xx', 'BR')], supported), const Locale('en'));
    expect(resolveDeviceLocales([const Locale('xx', 'BR'), const Locale('it')], supported), const Locale('it'));
    expect(resolveDeviceLocales([const Locale('xx', 'BR'), const Locale('pt', 'BR')], supported), const Locale('pt', 'BR'));
    expect(resolveDeviceLocales([const Locale('pt', 'PT')], supported), const Locale('pt'));
    expect(resolveDeviceLocales([], supported), const Locale('en'));
    expect(resolveDeviceLocales(null, supported), const Locale('en'));
  });
}
