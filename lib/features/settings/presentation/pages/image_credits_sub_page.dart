import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_scaffold.dart';

class ImageCreditsSubPage extends StatefulWidget {
  const ImageCreditsSubPage({super.key});

  @override
  State<ImageCreditsSubPage> createState() => _ImageCreditsSubPageState();
}

class _ImageCreditsSubPageState extends State<ImageCreditsSubPage> {
  late final Future<List<Map<String, dynamic>>> _creditsFuture = _loadCredits();

  Future<List<Map<String, dynamic>>> _loadCredits() async {
    try {
      final raw = await rootBundle.loadString('assets/image_credits.json');
      final list = jsonDecode(raw) as List<dynamic>;
      return list.cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return AppPageScaffold(
      title: 'Image credits',
      subtitle: 'Wikimedia Commons & Wikipedia attributions',
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _creditsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data ?? const [];
          if (items.isEmpty) {
            return Center(
              child: Text(
                'No bundled image credits found.',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            );
          }

          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final item = items[index];
              final name = (item['name'] as String?) ?? '';
              final author = (item['author'] as String?) ?? '';
              final license = (item['license'] as String?) ?? '';
              final sourcePage = (item['sourcePage'] as String?) ?? '';
              final assetPath = (item['assetPath'] as String?) ?? '';

              return AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (assetPath.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Image.asset(
                          assetPath,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(
                            Icons.restaurant_rounded,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Author: $author',
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            'Licence: $license',
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (sourcePage.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () => launchUrl(
                                Uri.parse(sourcePage),
                                mode: LaunchMode.externalApplication,
                              ),
                              child: Text(
                                sourcePage,
                                style: text.labelSmall?.copyWith(
                                  color: AppColors.orangeDark,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
