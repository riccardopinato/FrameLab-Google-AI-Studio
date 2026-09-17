import 'dart:convert';
import 'dart:io';

const _packagePath = 'editorial/catalog/package.json';
const _batchPaths = <String>[
  'editorial/catalog/batches/step_9c_a1_exposure_01.json',
  'editorial/catalog/batches/step_9c_a1_exposure_02.json',
];

const _requiredLocales = <String>{'en', 'it', 'es', 'fr', 'de', 'pt', 'pt-BR'};

const _expectedIds = <String>{
  'editorial-exposure-read-histogram-highlights',
  'editorial-exposure-compensate-backlight',
  'editorial-exposure-protect-important-highlights',
  'editorial-exposure-bracket-static-contrast',
  'editorial-exposure-spot-meter-reference-tone',
  'editorial-exposure-ettr-without-clipping',
  'editorial-exposure-lock-repeatable-comparison',
  'editorial-exposure-manual-panorama-consistency',
};

Never _fail(String message) => throw StateError(message);

Map<String, dynamic> _readObject(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    _fail('Missing file: $path');
  }

  final decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map<String, dynamic>) {
    _fail('$path must contain a JSON object.');
  }
  return decoded;
}

List<Map<String, dynamic>> _objects(Object? value, String path) {
  if (value is! List) {
    _fail('$path must be an array.');
  }

  return value.map((entry) {
    if (entry is! Map<String, dynamic>) {
      _fail('$path contains a non-object entry.');
    }
    return entry;
  }).toList();
}

void _validateCandidate(
  Map<String, dynamic> content,
  Set<String> knownTags,
  Set<String> seenIds,
  Set<String> titles,
  Set<String> bodies,
) {
  final id = content['id'];
  if (id is! String || !_expectedIds.contains(id)) {
    _fail('Unexpected Step 9C/A1 content id: $id');
  }

  if (!seenIds.add(id)) {
    _fail('Duplicate candidate id: $id');
  }

  if (content['editorialStatus'] != 'needsReview') {
    _fail('$id must remain needsReview in the source batch.');
  }

  if (content['version'] != 1) {
    _fail('$id must start at version 1.');
  }

  if (content['category'] != 'exposure') {
    _fail('$id must use exposure category.');
  }

  final tags = (content['tags'] as List? ?? const [])
      .whereType<String>()
      .toList();
  if (tags.length < 2 || tags.length > 4) {
    _fail('$id must contain 2-4 tags.');
  }

  for (final tag in tags) {
    if (!knownTags.contains(tag)) {
      _fail('$id references undeclared tag $tag.');
    }
  }

  final translations = _objects(content['translations'], '$id.translations');

  final locales = translations
      .map((value) => value['locale'])
      .whereType<String>()
      .toSet();

  if (locales.length != _requiredLocales.length ||
      !locales.containsAll(_requiredLocales)) {
    _fail('$id does not contain all seven required locales.');
  }

  for (final translation in translations) {
    final locale = translation['locale'] as String;

    if (translation['status'] != 'needsReview') {
      _fail('$id/$locale must remain needsReview in the source batch.');
    }

    if (translation['sourceVersion'] != content['version']) {
      _fail('$id/$locale has a mismatched sourceVersion.');
    }

    final title = (translation['title'] as String? ?? '').trim();
    final summary = (translation['summary'] as String? ?? '').trim();
    final body = (translation['body'] as String? ?? '').trim();

    if (title.isEmpty || summary.isEmpty || body.isEmpty) {
      _fail('$id/$locale has an empty localized field.');
    }

    if (body.length < 180 || body.length > 1400) {
      _fail('$id/$locale body length ${body.length} is outside 180-1400.');
    }

    if (!titles.add('$locale|${title.toLowerCase()}')) {
      _fail('Duplicate candidate title in $locale: $title');
    }

    if (!bodies.add('$locale|$body')) {
      _fail('Duplicate candidate body in $locale.');
    }

    final searchTerms = (translation['searchTerms'] as List? ?? const [])
        .whereType<String>()
        .where((value) => value.trim().isNotEmpty);

    if (searchTerms.length < 2) {
      _fail('$id/$locale needs at least two search terms.');
    }
  }
}

void main(List<String> args) {
  final validateOnly = args.contains('--validate-only');
  final publishReviewed = args.contains('--publish-reviewed');

  if (validateOnly == publishReviewed) {
    stderr.writeln(
      'Usage: dart run tool/apply_step_9c_a1.dart '
      '--validate-only | --publish-reviewed',
    );
    exitCode = 64;
    return;
  }

  final package = _readObject(_packagePath);
  final packageTags = _objects(package['tags'], r'$.tags');
  final knownTags = packageTags
      .map((value) => value['id'])
      .whereType<String>()
      .toSet();

  final batchRoots = _batchPaths.map(_readObject).toList();

  for (final root in batchRoots) {
    if (root['formatVersion'] != '1.0') {
      _fail('Unsupported batch formatVersion in ${root['batchId']}.');
    }

    for (final tag in _objects(root['tags'], '${root['batchId']}.tags')) {
      final id = tag['id'];
      if (id is! String || id.isEmpty) {
        _fail('Batch tag has an invalid id.');
      }
      knownTags.add(id);
    }
  }

  final seenIds = <String>{};
  final titles = <String>{};
  final bodies = <String>{};
  final candidates = <Map<String, dynamic>>[];

  for (final root in batchRoots) {
    for (final content in _objects(
      root['contents'],
      '${root['batchId']}.contents',
    )) {
      _validateCandidate(content, knownTags, seenIds, titles, bodies);
      candidates.add(content);
    }
  }

  if (seenIds.length != 8 || !seenIds.containsAll(_expectedIds)) {
    _fail('Step 9C/A1 must contain exactly the expected 8 candidate ids.');
  }

  stdout.writeln(
    'Step 9C/A1 candidates valid: '
    '${candidates.length} contents, ${candidates.length * 7} translations.',
  );

  if (validateOnly) {
    stdout.writeln('Validation only: $_packagePath was not modified.');
    return;
  }

  final packageContents = _objects(package['contents'], r'$.contents');
  final existingIds = packageContents
      .map((value) => value['id'])
      .whereType<String>()
      .toSet();

  final alreadyApplied = _expectedIds.every(existingIds.contains);
  if (alreadyApplied) {
    if (package['packageVersion'] != 2) {
      _fail(
        'The A1 ids already exist but packageVersion is '
        '${package['packageVersion']}; manual reconciliation is required.',
      );
    }

    stdout.writeln('Step 9C/A1 is already applied; no changes written.');
    return;
  }

  final collisions = existingIds.intersection(_expectedIds);
  if (collisions.isNotEmpty) {
    _fail('Partial Step 9C/A1 collision detected: ${collisions.join(', ')}');
  }

  if (package['packageVersion'] != 1) {
    _fail(
      'Expected bundled packageVersion 1 before A1, found '
      '${package['packageVersion']}.',
    );
  }

  final existingTagIds = packageTags
      .map((value) => value['id'])
      .whereType<String>()
      .toSet();

  for (final root in batchRoots) {
    for (final tag in _objects(root['tags'], '${root['batchId']}.tags')) {
      final id = tag['id'] as String;
      if (!existingTagIds.add(id)) {
        continue;
      }
      packageTags.add(Map<String, dynamic>.from(tag));
    }
  }

  const reviewedAt = '2026-09-17T11:40:00Z';

  for (final raw in candidates) {
    final content = jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;
    content['editorialStatus'] = 'published';
    content['updatedAt'] = reviewedAt;

    for (final translation in _objects(
      content['translations'],
      '${content['id']}.translations',
    )) {
      translation['status'] = 'published';
      translation['reviewedAt'] = reviewedAt;
    }

    packageContents.add(content);
  }

  package['packageVersion'] = 2;
  package['generatedAt'] = reviewedAt;
  package['tags'] = packageTags;
  package['contents'] = packageContents;

  final encoder = const JsonEncoder.withIndent('  ');
  File(_packagePath).writeAsStringSync('${encoder.convert(package)}\n');

  stdout.writeln(
    'Applied Step 9C/A1: packageVersion=2, '
    'total contents=${packageContents.length}.',
  );
}
