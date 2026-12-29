// Optional dev script: downloads square ingredient photos from Pexels
// into assets/ingredients/<slug>.webp and writes assets/ingredients/CREDITS.md.
//
// Usage:
//   dart run tool/fetch_ingredient_images.dart <PEXELS_API_KEY>
//
// Requires `cwebp` on PATH if converting to .webp (otherwise saves .jpg).
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

const List<String> _ingredients = [
  'tomato', 'onion', 'potato', 'spinach', 'carrot', 'garlic', 'ginger',
  'bell pepper', 'broccoli', 'cucumber', 'cabbage', 'cauliflower', 'eggplant',
  'green chili', 'beetroot', 'radish', 'mushroom', 'sweet potato', 'green peas',
  'apple', 'banana', 'lemon', 'orange', 'mango', 'watermelon', 'avocado',
  'coconut', 'milk', 'curd', 'yogurt', 'paneer', 'cheese', 'butter', 'ghee',
  'egg', 'rice', 'toor dal', 'moong dal', 'urad dal', 'chana dal', 'flour',
  'oats', 'pasta', 'chicken', 'fish', 'mutton', 'prawns',
];

Future<void> main(List<String> args) async {
  final apiKey = args.isNotEmpty
      ? args.first.trim()
      : (Platform.environment['PEXELS_API_KEY'] ?? '').trim();
  if (apiKey.isEmpty) {
    stderr.writeln('Usage: dart run tool/fetch_ingredient_images.dart <PEXELS_API_KEY>');
    exitCode = 1;
    return;
  }

  final outDir = Directory('assets/ingredients');
  if (!await outDir.exists()) {
    await outDir.create(recursive: true);
  }

  final credits = StringBuffer('# Ingredient Photo Credits (Pexels)\n\n');
  final client = http.Client();

  try {
    for (final name in _ingredients) {
      final slug = name.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
      final query = '$name isolated white background';
      final uri = Uri.parse(
        'https://api.pexels.com/v1/search?query=${Uri.encodeComponent(query)}&orientation=square&per_page=5',
      );

      final res = await client.get(uri, headers: {'Authorization': apiKey});
      if (res.statusCode != 200) {
        stdout.writeln('SKIP $name (HTTP ${res.statusCode})');
        continue;
      }

      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final photos = (json['photos'] as List<dynamic>?) ?? const [];
      Map<String, dynamic>? match;
      for (final p in photos.cast<Map<String, dynamic>>()) {
        final alt = ((p['alt'] as String?) ?? '').toLowerCase();
        if (alt.contains(name.toLowerCase())) {
          match = p;
          break;
        }
      }

      if (match == null) {
        stdout.writeln('SKIP $name (no alt containing "$name")');
        continue;
      }

      final src = match['src'] as Map<String, dynamic>?;
      final imgUrl = (src?['medium'] as String?) ?? (src?['small'] as String?);
      if (imgUrl == null || imgUrl.isEmpty) continue;

      final imgRes = await client.get(Uri.parse(imgUrl));
      if (imgRes.statusCode != 200) continue;

      final jpgFile = File('${outDir.path}/$slug.jpg');
      await jpgFile.writeAsBytes(imgRes.bodyBytes);

      final webpPath = '${outDir.path}/$slug.webp';
      final conv = await Process.run('cwebp', ['-resize', '256', '256', jpgFile.path, '-o', webpPath]);
      if (conv.exitCode == 0) {
        await jpgFile.delete();
        stdout.writeln('SAVED $webpPath');
      } else {
        stdout.writeln('SAVED ${jpgFile.path} (cwebp not found)');
      }

      final photographer = match['photographer'] ?? 'Unknown';
      final pexelsUrl = match['url'] ?? '';
      credits.writeln('- `$slug`: Photo by $photographer on Pexels ($pexelsUrl)');
    }

    await File('${outDir.path}/CREDITS.md').writeAsString(credits.toString());
  } finally {
    client.close();
  }
}
