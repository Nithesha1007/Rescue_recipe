import 'dart:convert';
import 'dart:io';

const String _userAgent =
    'RescueRecipe/1.0 (https://github.com/rescuerecipe; contact@rescuerecipe.app)';

const Map<String, ({String name, String wikiTitle})> _ingredientTargets = {
  // Vegetables
  'tomato': (name: 'Tomato', wikiTitle: 'Tomato'),
  'onion': (name: 'Onion', wikiTitle: 'Onion'),
  'potato': (name: 'Potato', wikiTitle: 'Potato'),
  'spinach': (name: 'Spinach', wikiTitle: 'Spinach'),
  'carrot': (name: 'Carrot', wikiTitle: 'Carrot'),
  'garlic': (name: 'Garlic', wikiTitle: 'Garlic'),
  'ginger': (name: 'Ginger', wikiTitle: 'Ginger'),
  'bell_pepper': (name: 'Bell pepper', wikiTitle: 'Bell_pepper'),
  'broccoli': (name: 'Broccoli', wikiTitle: 'Broccoli'),
  'cucumber': (name: 'Cucumber', wikiTitle: 'Cucumber'),
  'cabbage': (name: 'Cabbage', wikiTitle: 'Cabbage'),
  'cauliflower': (name: 'Cauliflower', wikiTitle: 'Cauliflower'),
  'eggplant': (name: 'Eggplant', wikiTitle: 'Eggplant'),
  'green_chili': (name: 'Green chili', wikiTitle: 'Chili_pepper'),
  'beetroot': (name: 'Beetroot', wikiTitle: 'Beetroot'),
  'radish': (name: 'Radish', wikiTitle: 'Radish'),
  'mushroom': (name: 'Mushroom', wikiTitle: 'Mushroom'),
  'sweet_potato': (name: 'Sweet potato', wikiTitle: 'Sweet_potato'),
  'green_peas': (name: 'Green peas', wikiTitle: 'Pea'),

  // Fruits
  'apple': (name: 'Apple', wikiTitle: 'Apple'),
  'banana': (name: 'Banana', wikiTitle: 'Banana'),
  'lemon': (name: 'Lemon', wikiTitle: 'Lemon'),
  'orange': (name: 'Orange', wikiTitle: 'Orange_(fruit)'),
  'mango': (name: 'Mango', wikiTitle: 'Mango'),
  'watermelon': (name: 'Watermelon', wikiTitle: 'Watermelon'),
  'avocado': (name: 'Avocado', wikiTitle: 'Avocado'),
  'coconut': (name: 'Coconut', wikiTitle: 'Coconut'),

  // Dairy & Eggs
  'milk': (name: 'Milk', wikiTitle: 'Milk'),
  'curd': (name: 'Curd', wikiTitle: 'Dahi_(curd)'),
  'yogurt': (name: 'Yogurt', wikiTitle: 'Yogurt'),
  'paneer': (name: 'Paneer', wikiTitle: 'Paneer'),
  'cheese': (name: 'Cheese', wikiTitle: 'Cheese'),
  'butter': (name: 'Butter', wikiTitle: 'Butter'),
  'ghee': (name: 'Ghee', wikiTitle: 'Ghee'),
  'egg': (name: 'Egg', wikiTitle: 'Egg_as_food'),

  // Grains & Pulses
  'rice': (name: 'Rice', wikiTitle: 'Rice'),
  'toor_dal': (name: 'Toor dal', wikiTitle: 'Pigeon_pea'),
  'moong_dal': (name: 'Moong dal', wikiTitle: 'Mung_bean'),
  'urad_dal': (name: 'Urad dal', wikiTitle: 'Vigna_mungo'),
  'chana_dal': (name: 'Chana dal', wikiTitle: 'Chickpea'),
  'flour': (name: 'Flour', wikiTitle: 'Flour'),
  'atta': (name: 'Atta', wikiTitle: 'Atta_flour'),
  'poha': (name: 'Poha', wikiTitle: 'Flattened_rice'),
  'oats': (name: 'Oats', wikiTitle: 'Oat'),
  'pasta': (name: 'Pasta', wikiTitle: 'Pasta'),

  // Meat & Fish
  'chicken': (name: 'Chicken', wikiTitle: 'Chicken_as_food'),
  'fish': (name: 'Fish', wikiTitle: 'Fish_as_food'),
  'mutton': (name: 'Mutton', wikiTitle: 'Lamb_and_mutton'),
  'prawns': (name: 'Prawns', wikiTitle: 'Shrimp_and_prawn_as_food'),

  // Spices & Staples
  'cooking_oil': (name: 'Cooking oil', wikiTitle: 'Cooking_oil'),
  'oil': (name: 'Oil', wikiTitle: 'Vegetable_oil'),
  'mustard_seeds': (name: 'Mustard seeds', wikiTitle: 'Mustard_seed'),
  'cumin': (name: 'Cumin', wikiTitle: 'Cumin'),
  'turmeric': (name: 'Turmeric', wikiTitle: 'Turmeric'),
  'chili_powder': (name: 'Chili powder', wikiTitle: 'Chili_powder'),
  'coriander_powder': (name: 'Coriander powder', wikiTitle: 'Coriander'),
  'garam_masala': (name: 'Garam masala', wikiTitle: 'Garam_masala'),
  'salt': (name: 'Salt', wikiTitle: 'Salt'),
  'sugar': (name: 'Sugar', wikiTitle: 'Sugar'),
  'tamarind': (name: 'Tamarind', wikiTitle: 'Tamarind'),
};

const Map<String, ({String name, String wikiTitle})> _recipeTargets = {
  'offline_1': (name: 'Tomato Spinach Scramble', wikiTitle: 'Scrambled_eggs'),
  'offline_2': (name: 'Potato Onion Hash', wikiTitle: 'Hash_browns'),
  'offline_3': (name: 'Rustic Tomato Onion Soup', wikiTitle: 'Tomato_soup'),
  'offline_4': (name: 'South Indian Tomato Rice', wikiTitle: 'Tomato_rice'),
  'offline_5': (name: 'Quick Pepper Rasam', wikiTitle: 'Rasam_(dish)'),
  'offline_6': (name: 'Quick Onion Tomato Chutney', wikiTitle: 'Tomato_chutney'),
  'offline_7': (name: 'Spiced Potato Poriyal', wikiTitle: 'Poriyal'),
  'offline_8': (name: 'Homestyle Vegetable Upma', wikiTitle: 'Upma'),
  'offline_9': (
    name: 'Garlic Olive Oil Pasta',
    wikiTitle: 'Spaghetti_aglio_e_olio'
  ),
  'offline_10': (name: 'Quick Vegetable Stir-Fry Rice', wikiTitle: 'Fried_rice'),
  'offline_11': (name: 'Spiced Paneer Bhurji', wikiTitle: 'Paneer_bhurji'),
  'offline_12': (name: 'Quick Masala Egg Roast', wikiTitle: 'Egg_roast'),
};

Future<void> main() async {
  final client = HttpClient()..userAgent = _userAgent;
  final ingredientsDir = Directory('assets/ingredients')..createSync(recursive: true);
  final recipesDir = Directory('assets/recipes')..createSync(recursive: true);

  final credits = <Map<String, dynamic>>[];
  final failures = <String>[];

  stdout.writeln('Downloading ingredient images...');
  for (final entry in _ingredientTargets.entries) {
    final res = await _downloadOne(
      client: client,
      id: entry.key,
      name: entry.value.name,
      wikiTitle: entry.value.wikiTitle,
      category: 'ingredient',
      outDir: ingredientsDir,
    );
    if (res.credit != null) {
      credits.add(res.credit!);
    } else {
      failures.add('ingredient/${entry.key} (${entry.value.wikiTitle}): ${res.error}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }

  stdout.writeln('Downloading recipe images...');
  for (final entry in _recipeTargets.entries) {
    final res = await _downloadOne(
      client: client,
      id: entry.key,
      name: entry.value.name,
      wikiTitle: entry.value.wikiTitle,
      category: 'recipe',
      outDir: recipesDir,
    );
    if (res.credit != null) {
      credits.add(res.credit!);
    } else {
      failures.add('recipe/${entry.key} (${entry.value.wikiTitle}): ${res.error}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }

  client.close();

  // Save credits JSON
  final creditsFile = File('assets/image_credits.json');
  await creditsFile.writeAsString(
    const JsonEncoder.withIndent('  ').convert(credits),
  );

  // Generate HTML preview page
  await _writePreviewHtml(credits, failures);

  stdout.writeln('\n=== DOWNLOAD SUMMARY ===');
  stdout.writeln('Succeeded: ${credits.length}');
  stdout.writeln('Failed: ${failures.length}');
  if (failures.isNotEmpty) {
    stdout.writeln('\nMissing / Failed items:');
    for (final f in failures) {
      stdout.writeln(' - $f');
    }
  }
  stdout.writeln('\nSaved credits to assets/image_credits.json');
  stdout.writeln('Saved preview to tool/preview_images.html');
}

Future<({Map<String, dynamic>? credit, String? error})> _downloadOne({
  required HttpClient client,
  required String id,
  required String name,
  required String wikiTitle,
  required String category,
  required Directory outDir,
}) async {
  try {
    final summaryUri = Uri.parse(
      'https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(wikiTitle)}',
    );
    final summaryRes = await _getJson(client, summaryUri);
    if (summaryRes.statusCode != 200) {
      return (credit: null, error: 'Summary HTTP ${summaryRes.statusCode}');
    }

    final summary = summaryRes.json!;
    final thumb = summary['thumbnail'] as Map<String, dynamic>?;
    final orig = summary['originalimage'] as Map<String, dynamic>?;
    final imgUrl =
        (thumb?['source'] as String?) ?? (orig?['source'] as String?);
    if (imgUrl == null || imgUrl.isEmpty) {
      return (credit: null, error: 'No thumbnail in Wikipedia summary');
    }

    final contentUrls = summary['content_urls'] as Map<String, dynamic>?;
    final desktop = contentUrls?['desktop'] as Map<String, dynamic>?;
    final wikiPage = (desktop?['page'] as String?) ??
        'https://en.wikipedia.org/wiki/$wikiTitle';

    // Download image bytes
    final imgUri = Uri.parse(imgUrl);
    final imgReq = await client.getUrl(imgUri);
    imgReq.headers.set(HttpHeaders.userAgentHeader, _userAgent);
    final imgRes = await imgReq.close().timeout(const Duration(seconds: 12));
    if (imgRes.statusCode != 200) {
      return (credit: null, error: 'Image HTTP ${imgRes.statusCode}');
    }

    final bytes = <int>[];
    await for (final chunk in imgRes) {
      bytes.addAll(chunk);
    }
    if (bytes.isEmpty) {
      return (credit: null, error: 'Empty image bytes');
    }

    final ext = _resolveExtension(
      imgUrl,
      imgRes.headers.contentType?.mimeType,
    );
    final outPath = '${outDir.path}/$id.$ext';
    await File(outPath).writeAsBytes(bytes, flush: true);

    // Fetch Wikimedia Commons metadata (author, license, sourcePage)
    final commons = await _fetchCommonsMetadata(client, imgUrl);

    final assetPath =
        'assets/${category == 'ingredient' ? 'ingredients' : 'recipes'}/$id.$ext';

    stdout.writeln(' [OK] $assetPath <- $wikiTitle');

    return (
      credit: {
        'id': id,
        'name': name,
        'category': category,
        'assetPath': assetPath,
        'sourcePage': commons.sourcePage ?? wikiPage,
        'author': commons.author ?? 'Wikimedia Commons contributors',
        'license': commons.license ?? 'CC BY-SA',
      },
      error: null,
    );
  } catch (e) {
    return (credit: null, error: e.toString());
  }
}

Future<({int statusCode, Map<String, dynamic>? json})> _getJson(
  HttpClient client,
  Uri uri,
) async {
  final req = await client.getUrl(uri);
  req.headers.set(HttpHeaders.userAgentHeader, _userAgent);
  req.headers.set(HttpHeaders.acceptHeader, 'application/json');
  final res = await req.close().timeout(const Duration(seconds: 10));
  final body = await utf8.decoder.bind(res).join();
  if (res.statusCode != 200) {
    return (statusCode: res.statusCode, json: null);
  }
  return (
    statusCode: res.statusCode,
    json: jsonDecode(body) as Map<String, dynamic>,
  );
}

Future<({String? sourcePage, String? author, String? license})>
    _fetchCommonsMetadata(HttpClient client, String imgUrl) async {
  try {
    final segments = Uri.parse(imgUrl).pathSegments;
    // Wikimedia thumb URLs look like .../thumb/a/ab/Filename.jpg/320px-Filename.jpg
    String? fileName;
    final thumbIdx = segments.indexOf('thumb');
    if (thumbIdx >= 0 && thumbIdx + 3 < segments.length) {
      fileName = segments[thumbIdx + 3];
    } else if (segments.isNotEmpty) {
      fileName = segments.last;
    }
    if (fileName == null || fileName.isEmpty) {
      return (sourcePage: null, author: null, license: null);
    }

    final commonsUri = Uri.parse(
      'https://commons.wikimedia.org/w/api.php?action=query&titles=${Uri.encodeComponent('File:$fileName')}&prop=imageinfo&iiprop=extmetadata|url&format=json',
    );
    final res = await _getJson(client, commonsUri);
    if (res.statusCode != 200 || res.json == null) {
      return (sourcePage: null, author: null, license: null);
    }
    final query = res.json!['query'] as Map<String, dynamic>?;
    final pages = query?['pages'] as Map<String, dynamic>?;
    if (pages == null || pages.isEmpty) {
      return (sourcePage: null, author: null, license: null);
    }
    final firstPage = pages.values.first as Map<String, dynamic>;
    final imageInfoList = firstPage['imageinfo'] as List<dynamic>?;
    if (imageInfoList == null || imageInfoList.isEmpty) {
      return (sourcePage: null, author: null, license: null);
    }
    final info = imageInfoList.first as Map<String, dynamic>;
    final descUrl = info['descriptionurl'] as String?;
    final meta = info['extmetadata'] as Map<String, dynamic>?;
    final rawArtist = (meta?['Artist'] as Map<String, dynamic>?)?['value'] as String?;
    final rawLicense =
        (meta?['LicenseShortName'] as Map<String, dynamic>?)?['value'] as String?;

    return (
      sourcePage: descUrl,
      author: rawArtist != null ? _stripHtml(rawArtist) : null,
      license: rawLicense != null ? _stripHtml(rawLicense) : null,
    );
  } catch (_) {
    return (sourcePage: null, author: null, license: null);
  }
}

String _stripHtml(String input) {
  return input
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _resolveExtension(String url, String? mimeType) {
  final lower = url.toLowerCase();
  if (lower.endsWith('.png') || mimeType == 'image/png') return 'png';
  if (lower.endsWith('.webp') || mimeType == 'image/webp') return 'webp';
  return 'jpg';
}

Future<void> _writePreviewHtml(
  List<Map<String, dynamic>> credits,
  List<String> failures,
) async {
  final buf = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="en"><head><meta charset="utf-8">')
    ..writeln('<title>RescueRecipe Image Preview</title>')
    ..writeln('<style>')
    ..writeln('body{font-family:system-ui,sans-serif;background:#FFF8EC;color:#1B1B1B;padding:24px;}')
    ..writeln('.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:16px;}')
    ..writeln('.card{background:#fff;border:1px solid #ddd;border-radius:14px;padding:12px;}')
    ..writeln('.card img{width:100%;height:120px;object-fit:cover;border-radius:10px;background:#f3f3f3;}')
    ..writeln('.meta{font-size:12px;color:#555;margin-top:4px;}')
    ..writeln('</style></head><body>')
    ..writeln('<h1>RescueRecipe Bundled Images (${credits.length} downloaded, ${failures.length} failed)</h1>')
    ..writeln('<div class="grid">');

  for (final c in credits) {
    buf.writeln('<div class="card">');
    buf.writeln('<img src="../${c['assetPath']}" alt="${c['name']}">');
    buf.writeln('<div><strong>${c['name']}</strong> (${c['id']})</div>');
    buf.writeln('<div class="meta">${c['license']} · ${c['author']}</div>');
    buf.writeln('</div>');
  }

  buf.writeln('</div>');
  if (failures.isNotEmpty) {
    buf.writeln('<h2>Failed (${failures.length})</h2><ul>');
    for (final f in failures) {
      buf.writeln('<li>$f</li>');
    }
    buf.writeln('</ul>');
  }
  buf.writeln('</body></html>');

  await File('tool/preview_images.html').writeAsString(buf.toString());
}
