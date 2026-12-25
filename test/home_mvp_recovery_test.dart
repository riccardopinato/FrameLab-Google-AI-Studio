import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framelab/features/catalog/domain/catalog_models.dart';
import 'package:framelab/features/catalog/domain/catalog_repository.dart';
import 'package:framelab/features/catalog/presentation/catalog_scope.dart';
import 'package:framelab/features/home/presentation/home_page.dart';
import 'package:framelab/features/home/presentation/recommendation_card.dart';
import 'package:framelab/features/profile/domain/profile_repository.dart';
import 'package:framelab/features/profile/domain/user_profile.dart';
import 'package:framelab/features/profile/presentation/profile_scope.dart';
import 'package:framelab/l10n/app_localizations.dart';

void main() {
  testWidgets('Home recovers a failed catalog query once and omits empty carousel', (tester) async {
    var attempts = 0;
    final catalog = _Catalog((_) {
      if (++attempts == 1) throw StateError('synthetic read failure');
      return Future.value(const <LocalizedContent>[]);
    });
    final profiles = _Profiles();
    await _pumpHome(tester, catalog, profiles);
    await tester.pumpAndSettle();
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'Try again');
    final stale = tester.widget<FilledButton>(button).onPressed!;
    stale();
    stale();
    await tester.pumpAndSettle();
    expect(catalog.calls, [const LocaleCode('en'), const LocaleCode('en')]);
    expect(find.text('The offline catalog is currently empty.'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-ideas-carousel')), findsNothing);
    expect(find.text('Ideas to improve'), findsNothing);
    expect(find.text('Open the full catalog'), findsOneWidget);
    expect(profiles.reads, 0);
  });

  testWidgets('profile changes reorder Home without rereading the catalog', (tester) async {
    final catalog = _Catalog((_) async => [_content('a', 'urban'), _content('b', 'landscape')]);
    final profiles = _Profiles();
    await _pumpHome(tester, catalog, profiles, profile: _profile('street'));
    await tester.pumpAndSettle();
    expect(_hero(tester), 'a');
    await _pumpHome(tester, catalog, profiles, profile: _profile('landscape'));
    await tester.pumpAndSettle();
    expect(_hero(tester), 'b');
    expect(catalog.calls, [const LocaleCode('en')]);
    expect(profiles.reads, 0);
  });

  testWidgets('locale replaces the catalog request and ignores its stale completion', (tester) async {
    final en = Completer<List<LocalizedContent>>();
    final it = Completer<List<LocalizedContent>>();
    final catalog = _Catalog((locale) => locale == const LocaleCode('en') ? en.future : it.future);
    final profiles = _Profiles();
    await _pumpHome(tester, catalog, profiles);
    await tester.pump();
    await _pumpHome(tester, catalog, profiles, locale: const Locale('it'));
    await tester.pump();
    it.complete([_content('new', 'urban', locale: const LocaleCode('it'))]);
    await tester.pumpAndSettle();
    expect(_hero(tester), 'new');
    en.complete([_content('obsolete', 'urban')]);
    await tester.pumpAndSettle();
    expect(_hero(tester), 'new');
    expect(catalog.calls, [const LocaleCode('en'), const LocaleCode('it')]);
    expect(find.byKey(const ValueKey('home-ideas-carousel')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

String _hero(WidgetTester tester) => tester.widgetList<RecommendationCard>(find.byType(RecommendationCard)).singleWhere((card) => card.hero).recommendation.content.item.id;

Future<void> _pumpHome(WidgetTester tester, _Catalog catalog, _Profiles profiles, {UserProfile? profile, Locale locale = const Locale('en')}) => tester.pumpWidget(MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: CatalogScope(repository: catalog, child: ProfileScope(repository: profiles, profile: profile, child: const HomePage())),
));

UserProfile _profile(String topic) => UserProfile(id: 'p', skillLevel: SkillLevel.beginner, languageMode: LanguageMode.device, themePreference: ThemePreference.system, preferredTopics: [topic], createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025));

LocalizedContent _content(String id, String topic, {LocaleCode locale = const LocaleCode('en')}) => LocalizedContent(
  item: ContentItem(id: id, type: ContentType.idea, primaryCategory: topic, difficulty: Difficulty.beginner, premium: false, canonicalLocale: const LocaleCode('en'), editorialStatus: EditorialStatus.published, version: 1, createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025)),
  translation: ContentTranslation(id: 't$id', contentId: id, locale: locale, title: id, summary: 'Summary', body: 'Body', status: TranslationStatus.published, method: TranslationMethod.human, sourceVersion: 1, createdAt: DateTime.utc(2025), updatedAt: DateTime.utc(2025)),
  tags: [Tag(id: topic, code: topic)],
);

class _Profiles implements ProfileRepository {
  int reads = 0;
  @override Future<UserProfile?> get() async { reads++; return null; }
  @override Future<void> save(UserProfile profile) async {}
  @override Stream<UserProfile?> watch() { reads++; return Stream.value(null); }
}

class _Catalog implements CatalogRepository {
  _Catalog(this.read);
  final Future<List<LocalizedContent>> Function(LocaleCode locale) read;
  final calls = <LocaleCode>[];
  @override Future<List<LocalizedContent>> getPublished({required LocaleCode locale, CatalogFilter filter = const CatalogFilter()}) { calls.add(locale); return read(locale); }
  @override Future<CatalogPage> getPage({required LocaleCode locale, String query = '', CatalogFilter filter = const CatalogFilter(), int limit = 20, int offset = 0}) async => const CatalogPage(items: [], hasMore: false);
  @override Future<LocalizedContent?> getPublishedById(String id, {required LocaleCode locale}) async => null;
  @override Future<CatalogDetail?> getPublishedDetailById(String id, {required LocaleCode locale}) async => null;
  @override Stream<List<LocalizedContent>> watchPublished({required LocaleCode locale, CatalogFilter filter = const CatalogFilter()}) => const Stream.empty();
}
