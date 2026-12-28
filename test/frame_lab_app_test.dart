import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:framelab/app/frame_lab_app.dart';
import 'package:framelab/app/router/app_router.dart';
import 'package:framelab/app/router/app_routes.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/profile/domain/profile_repository.dart';
import 'package:framelab/features/profile/domain/user_profile.dart';
import 'package:framelab/features/profile/presentation/profile_editor.dart';
import 'package:framelab/l10n/app_localizations.dart';

void main() {
  setUp(() => appRouter.go(AppDestination.home.path));

  testWidgets('starts with the localized Home state', (tester) async {
    await tester.pumpWidget(
      FrameLabApp(profileRepository: _ProfileRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsAtLeastNWidgets(1));
    expect(find.text('Your photography, at your pace'), findsOneWidget);
  });

  testWidgets('shows onboarding before a local profile exists', (tester) async {
    await tester.pumpWidget(
      FrameLabApp(profileRepository: _EmptyProfileRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Set up your photography profile'), findsOneWidget);
  });

  testWidgets(
    'waits for the profile stream before deciding to show onboarding',
    (tester) async {
      final repository = _ControlledProfileRepository();
      addTearDown(repository.dispose);
      await tester.pumpWidget(FrameLabApp(profileRepository: repository));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Set up your photography profile'), findsNothing);

      repository.emit(null);
      await tester.pumpAndSettle();
      expect(find.text('Set up your photography profile'), findsOneWidget);
    },
  );

  testWidgets('profile read failure never opens onboarding and retry recovers', (
    tester,
  ) async {
    final repository = _RecoveringProfileRepository();
    await tester.pumpWidget(FrameLabApp(profileRepository: repository));
    await tester.pumpAndSettle();
    expect(find.text('Set up your photography profile'), findsNothing);
    expect(find.text('Your photography, at your pace'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Try again'), findsOneWidget);
    expect(repository.saves, 0);

    final retry = find.widgetWithText(FilledButton, 'Try again');
    final staleCallback = tester.widget<FilledButton>(retry).onPressed!;
    staleCallback();
    staleCallback(); // Two taps before the old error view is rebuilt.
    await tester.pumpAndSettle();
    expect(repository.attempts, 2);
    expect(retry, findsOneWidget);
    expect(find.text('Set up your photography profile'), findsNothing);
    expect(repository.saves, 0);

    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('Your photography, at your pace'), findsOneWidget);
    expect(find.text('Set up your photography profile'), findsNothing);
    expect(repository.saves, 0);
    expect(repository.attempts, 3);
  });

  testWidgets('profile stream error after loaded data never opens onboarding', (
    tester,
  ) async {
    final repository = _ControlledProfileRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(FrameLabApp(profileRepository: repository));
    repository.emit(_profile());
    await tester.pumpAndSettle();
    expect(find.text('Your photography, at your pace'), findsOneWidget);

    repository.emitError(StateError('synthetic read failure'));
    await tester.pumpAndSettle();
    expect(find.text('Set up your photography profile'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Try again'), findsOneWidget);

    repository.emit(_profile());
    await tester.pumpAndSettle();
    expect(find.text('Your photography, at your pace'), findsOneWidget);
    expect(find.text('Set up your photography profile'), findsNothing);
  });

  testWidgets('uses a saved manual locale and returns to the device locale', (
    tester,
  ) async {
    final repository = _ControlledProfileRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(FrameLabApp(profileRepository: repository));
    repository.emit(_profile(languageMode: LanguageMode.manual, locale: 'it'));
    await tester.pumpAndSettle();
    expect(find.text('Esplora'), findsOneWidget);

    repository.emit(_profile(languageMode: LanguageMode.device));
    await tester.pumpAndSettle();
    expect(find.text('Explore'), findsOneWidget);
  });

  testWidgets('normalizes unsupported and regional saved manual locales', (tester) async {
    final repository = _ControlledProfileRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(FrameLabApp(profileRepository: repository));
    repository.emit(_profile(languageMode: LanguageMode.manual, locale: 'xx-BR'));
    await tester.pumpAndSettle();
    expect(find.text('Explore'), findsOneWidget);
    repository.emit(_profile(languageMode: LanguageMode.manual, locale: 'pt-PT'));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold).first);
    expect(Localizations.localeOf(context), const Locale('pt'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual editor normalizes legacy language and saves European Portuguese', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    UserProfile? saved;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ProfileEditor(
        profile: _profile(languageMode: LanguageMode.manual, locale: 'xx-BR'),
        onSave: (profile) async { saved = profile; },
      )),
    ));
    await tester.pumpAndSettle();
    final dropdown = find.byType(DropdownButtonFormField<LocaleCode>);
    await tester.scrollUntilVisible(dropdown, 180);
    expect(tester.widget<DropdownButtonFormField<LocaleCode>>(dropdown).initialValue, const LocaleCode('en'));
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Português (Portugal)').last);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save changes');
    await tester.scrollUntilVisible(save, 180);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved?.selectedLocale, const LocaleCode('pt'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the editor usable and reports a failed atomic save', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ProfileEditor(
            profile: _profile(),
            onSave: (_) async => throw StateError('database unavailable'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final save = find.ancestor(
      of: find.text('Save changes'),
      matching: find.byType(FilledButton),
    );
    await tester.scrollUntilVisible(save, 180);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Your preferences could not be saved. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('onboarding save reserves the action and freezes preferences', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pending = Completer<void>();
    final saves = <UserProfile>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ProfileEditor(
            profile: null,
            onSave: (profile) {
              saves.add(profile);
              return pending.future;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final chip = find.widgetWithText(FilterChip, 'Mirrorless camera');
    final button = find.widgetWithText(FilledButton, 'Save preferences');
    final staleSave = tester.widget<FilledButton>(button).onPressed!;
    final staleEdit = tester.widget<FilterChip>(chip).onSelected!;
    staleSave();
    staleSave();
    staleEdit(true);
    await tester.pump();
    expect(saves, hasLength(1));
    expect(saves.single.cameraBodies, isEmpty);
    expect(tester.widget<FilterChip>(chip).selected, isFalse);
    expect(tester.widget<FilterChip>(chip).onSelected, isNull);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    pending.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(chip).onSelected, isNotNull);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });

  testWidgets('saves selected equipment preferences from the editor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    UserProfile? savedProfile;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ProfileEditor(
            profile: null,
            onSave: (profile) async => savedProfile = profile,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final mirrorless = find.text('Mirrorless camera');
    final primeLens = find.text('Prime lens');
    final androidPhone = find.text('Android phone');
    final savePreferences = find.text('Save preferences');
    await tester.tap(mirrorless);
    await tester.tap(primeLens);
    await tester.tap(androidPhone);
    await tester.tap(savePreferences);
    await tester.pumpAndSettle();

    expect(savedProfile?.cameraBodies, ['mirrorless']);
    expect(savedProfile?.lenses, ['prime']);
    expect(savedProfile?.smartphones, ['android']);
  });

  testWidgets('shows and navigates between all five destinations', (
    tester,
  ) async {
    await tester.pumpWidget(
      FrameLabApp(profileRepository: _ProfileRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDestination), findsNWidgets(5));

    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Explore catalog'), findsOneWidget);

    await tester.tap(find.text('Ideas'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ideas-list')), findsOneWidget);
    expect(find.text('Ideas to improve'), findsOneWidget);
    expect(find.text('No catalog items yet'), findsOneWidget);
    expect(find.text('Ideas are coming soon'), findsNothing);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('No saved content yet'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Your profile'), findsOneWidget);
  });

  testWidgets('uses the dark theme when the system requests it', (
    tester,
  ) async {
    tester.view.platformDispatcher.platformBrightnessTestValue =
        Brightness.dark;
    addTearDown(
      tester.view.platformDispatcher.clearPlatformBrightnessTestValue,
    );

    await tester.pumpWidget(
      FrameLabApp(profileRepository: _ProfileRepository()),
    );
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('uses a navigation rail on wide layouts', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      FrameLabApp(profileRepository: _ProfileRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('loads Italian strings without overflowing at large text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(
          tester.view,
        ).copyWith(textScaler: const TextScaler.linear(2)),
        child: FrameLabApp(
          locale: const Locale('it'),
          profileRepository: _ProfileRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Esplora'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('privacy information is accessible in every locale without saving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var saves = 0;
    for (final locale in AppLocalizations.supportedLocales) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(locale.toLanguageTag()),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: ProfileEditor(
              profile: _profile(),
              onSave: (_) async {
                saves++;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final entry = find.byKey(const ValueKey('profile-privacy-info'));
      if (entry.evaluate().isEmpty) {
        await tester.scrollUntilVisible(entry, 120);
      }
      await tester.ensureVisible(entry);
      final l10n = AppLocalizations.of(tester.element(entry))!;
      await tester.tap(entry);
      await tester.pumpAndSettle();
      final dialog = find.byKey(const ValueKey('profile-privacy-dialog'));
      expect(dialog, findsOneWidget);
      expect(tester.widget<AlertDialog>(dialog).scrollable, isTrue);
      expect(
        find.descendant(
          of: dialog,
          matching: find.text([
            l10n.profilePrivacyLocalData,
            l10n.profilePrivacyBackup,
            l10n.profilePrivacyControls,
            l10n.profilePrivacyNotice,
          ].join('\n\n')),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('profile-privacy-close')));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(saves, 0);
    }
  });

  test('supports the planned locales', () {
    expect(
      AppLocalizations.supportedLocales,
      containsAll(const [
        Locale('en'),
        Locale('it'),
        Locale('es'),
        Locale('fr'),
        Locale('de'),
        Locale('pt', 'BR'),
      ]),
    );
  });
}

class _ProfileRepository implements ProfileRepository {
  final UserProfile _profile = UserProfile(
    id: 'profile',
    skillLevel: SkillLevel.beginner,
    languageMode: LanguageMode.device,
    themePreference: ThemePreference.system,
    createdAt: DateTime.utc(2025),
    updatedAt: DateTime.utc(2025),
  );
  @override
  Future<UserProfile?> get() async => _profile;
  @override
  Future<void> save(UserProfile profile) async {}
  @override
  Stream<UserProfile?> watch() => Stream.value(_profile);
}

class _EmptyProfileRepository implements ProfileRepository {
  @override
  Future<UserProfile?> get() async => null;
  @override
  Future<void> save(UserProfile profile) async {}
  @override
  Stream<UserProfile?> watch() => Stream.value(null);
}

UserProfile _profile({
  LanguageMode languageMode = LanguageMode.device,
  String? locale,
}) => UserProfile(
  id: 'profile',
  skillLevel: SkillLevel.beginner,
  languageMode: languageMode,
  selectedLocale: locale == null ? null : LocaleCode(locale),
  themePreference: ThemePreference.system,
  createdAt: DateTime.utc(2025),
  updatedAt: DateTime.utc(2025),
);

class _ControlledProfileRepository implements ProfileRepository {
  final _controller = StreamController<UserProfile?>.broadcast();

  void emit(UserProfile? profile) => _controller.add(profile);
  void emitError(Object error) => _controller.addError(error);
  Future<void> dispose() => _controller.close();

  @override
  Future<UserProfile?> get() async => null;

  @override
  Future<void> save(UserProfile profile) async => emit(profile);

  @override
  Stream<UserProfile?> watch() => _controller.stream;
}

class _RecoveringProfileRepository implements ProfileRepository {
  int attempts = 0;
  int saves = 0;

  @override
  Future<UserProfile?> get() async => _profile();

  @override
  Future<void> save(UserProfile profile) async {
    saves++;
  }

  @override
  Stream<UserProfile?> watch() {
    attempts++;
    if (attempts == 1) {
      return Stream<UserProfile?>.error(StateError('synthetic read failure'));
    }
    if (attempts == 2) throw StateError('synthetic synchronous read failure');
    return Stream<UserProfile?>.value(_profile());
  }
}
