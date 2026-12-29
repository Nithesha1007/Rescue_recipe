import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class WeeklyBarChartItem {
  final String dayLabel;
  final int rescuedCount;
  final int usedCount;
  final int discardedCount;
  final DateTime date;

  const WeeklyBarChartItem({
    required this.dayLabel,
    required this.rescuedCount,
    required this.usedCount,
    required this.discardedCount,
    required this.date,
  });

  int get total => rescuedCount + usedCount + discardedCount;
}

class WeeklyBarChart extends StatefulWidget {
  final List<WeeklyBarChartItem> items;
  final double height;
  final bool isPreview;

  const WeeklyBarChart({
    super.key,
    required this.items,
    this.height = 160,
    this.isPreview = false,
  });

  @override
  State<WeeklyBarChart> createState() => _WeeklyBarChartState();
}

class _WeeklyBarChartState extends State<WeeklyBarChart>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  late AnimationController _scanController;
  int _scanLoops = 0;
  bool _showTable = false;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDurations.normal,
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _scanController.addStatusListener((status) {
      if (status == AnimationStatus.completed && _scanLoops < 1 && mounted) {
        _scanLoops++;
        _scanController.forward(from: 0);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.value = 1.0;
      _scanController.stop();
    } else {
      if (_controller.status == AnimationStatus.dismissed) {
        _controller.forward();
      }
      if (widget.isPreview &&
          _scanController.status == AnimationStatus.dismissed) {
        _scanController.forward();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final selected = (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < widget.items.length)
        ? widget.items[_selectedIndex!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.isPreview)
          Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: TextButton.icon(
                icon: Icon(
                  _showTable ? Icons.bar_chart_rounded : Icons.table_chart_outlined,
                  size: AppSizes.iconSm,
                ),
                label: Text(_showTable ? 'Show as chart' : 'Show as table', maxLines: 1),
                onPressed: () {
                  setState(() {
                    _showTable = !_showTable;
                  });
                },
              ),
            ),
          ),
        if (selected != null && !_showTable && !widget.isPreview) ...[
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: context.tokens.hairline),
            ),
            child: Text(
              '${selected.dayLabel}: ${selected.rescuedCount} rescued, ${selected.usedCount} used, ${selected.discardedCount} discarded',
              style: text.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xs),
        if (_showTable && !widget.isPreview)
          _buildTableView(context)
        else
          _buildChartView(context),
        const SizedBox(height: AppSpacing.md),
        if (!widget.isPreview) _buildLegend(context, text),
      ],
    );
  }

  Widget _buildChartView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: widget.isPreview
          ? 'Weekly activity chart preview.'
          : '7-day food usage stacked bar chart. Tap a bar for details or toggle table view.',
      child: AnimatedBuilder(
        animation: Listenable.merge([_animation, _scanController]),
        builder: (context, child) {
          return LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: widget.isPreview || widget.items.isEmpty
                    ? null
                    : (details) {
                        final colWidth = constraints.maxWidth / widget.items.length;
                        final idx = (details.localPosition.dx / colWidth)
                            .floor()
                            .clamp(0, widget.items.length - 1);
                        setState(() {
                          _selectedIndex = _selectedIndex == idx ? null : idx;
                        });
                      },
                child: SizedBox(
                  height: widget.height,
                  width: double.infinity,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _BarChartPainter(
                        items: widget.items,
                        animationProgress: _animation.value,
                        scanProgress: widget.isPreview && !disableAnimations
                            ? _scanController.value
                            : -1.0,
                        isPreview: widget.isPreview,
                        selectedIndex: _selectedIndex,
                        rescuedColor: AppColors.lime,
                        usedColor: AppColors.orange,
                        discardedColor: AppColors.critical,
                        previewColor: scheme.outlineVariant.withValues(alpha: 0.45),
                        scanLineColor: AppColors.white.withValues(alpha: 0.7),
                        gridColor: scheme.outlineVariant.withValues(alpha: 0.3),
                        textColor: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTableView(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: AppSpacing.md,
        columns: [
          DataColumn(label: Text('Day', style: text.labelMedium)),
          DataColumn(label: Text('Rescued', style: text.labelMedium?.copyWith(color: AppColors.low))),
          DataColumn(label: Text('Used', style: text.labelMedium?.copyWith(color: AppColors.orangeDark))),
          DataColumn(label: Text('Discarded', style: text.labelMedium?.copyWith(color: AppColors.critical))),
          DataColumn(label: Text('Total', style: text.labelMedium)),
        ],
        rows: widget.items.map((item) {
          return DataRow(cells: [
            DataCell(Text(item.dayLabel)),
            DataCell(Text('${item.rescuedCount}')),
            DataCell(Text('${item.usedCount}')),
            DataCell(Text('${item.discardedCount}')),
            DataCell(Text('${item.total}', style: const TextStyle(fontWeight: FontWeight.bold))),
          ]);
        }).toList(),
      ),
    );
  }

  Widget _buildLegend(BuildContext context, TextTheme text) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      children: [
        _legendItem(AppColors.lime, 'Rescued', _LegendPattern.solid, text),
        _legendItem(AppColors.orange, 'Used', _LegendPattern.striped, text),
        _legendItem(AppColors.critical, 'Discarded', _LegendPattern.dotted, text),
      ],
    );
  }

  Widget _legendItem(
    Color color,
    String label,
    _LegendPattern pattern,
    TextTheme text,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 12,
          height: 12,
          child: CustomPaint(
            painter: _LegendPatternPainter(color: color, pattern: pattern),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: text.labelSmall,
        ),
      ],
    );
  }
}

enum _LegendPattern { solid, striped, dotted }

class _LegendPatternPainter extends CustomPainter {
  const _LegendPatternPainter({required this.color, required this.pattern});
  final Color color;
  final _LegendPattern pattern;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(3),
    );
    canvas.clipRRect(rrect);
    final fill = Paint()..color = color;
    canvas.drawRect(Offset.zero & size, fill);

    if (pattern == _LegendPattern.striped) {
      final stripe = Paint()
        ..color = AppColors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.6;
      for (double x = -size.height; x < size.width + size.height; x += 4.5) {
        canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
      }
    } else if (pattern == _LegendPattern.dotted) {
      final dot = Paint()..color = AppColors.white.withValues(alpha: 0.7);
      canvas.drawCircle(Offset(size.width * 0.3, size.height * 0.35), 1.3, dot);
      canvas.drawCircle(Offset(size.width * 0.7, size.height * 0.65), 1.3, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _LegendPatternPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pattern != pattern;
}

class _BarChartPainter extends CustomPainter {
  final List<WeeklyBarChartItem> items;
  final double animationProgress;
  final double scanProgress;
  final bool isPreview;
  final int? selectedIndex;
  final Color rescuedColor;
  final Color usedColor;
  final Color discardedColor;
  final Color previewColor;
  final Color scanLineColor;
  final Color gridColor;
  final Color textColor;

  _BarChartPainter({
    required this.items,
    required this.animationProgress,
    required this.scanProgress,
    required this.isPreview,
    required this.selectedIndex,
    required this.rescuedColor,
    required this.usedColor,
    required this.discardedColor,
    required this.previewColor,
    required this.scanLineColor,
    required this.gridColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (items.isEmpty) return;

    const double bottomPadding = 24.0;
    const double topPadding = 12.0;
    final double availableHeight = size.height - bottomPadding - topPadding;
    final double width = size.width;

    int maxVal = 5;
    for (final item in items) {
      if (item.total > maxVal) {
        maxVal = item.total;
      }
    }

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 3; i++) {
      final y = topPadding + (availableHeight * (1 - i / 3));
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    final double colWidth = width / items.length;
    final double barWidth = (colWidth * 0.48).clamp(10.0, 28.0);

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final centerX = (i * colWidth) + (colWidth / 2);

      if (selectedIndex == i && !isPreview) {
        final highlightPaint = Paint()
          ..color = rescuedColor.withValues(alpha: 0.12);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(i * colWidth + 2, topPadding, colWidth - 4, availableHeight),
            const Radius.circular(8),
          ),
          highlightPaint,
        );
      }

      final double rH = (item.rescuedCount / maxVal) * availableHeight * animationProgress;
      final double uH = (item.usedCount / maxVal) * availableHeight * animationProgress;
      final double dH = (item.discardedCount / maxVal) * availableHeight * animationProgress;

      double currentY = topPadding + availableHeight;
      final bool rIsTop = uH == 0 && dH == 0;
      final bool uIsTop = dH == 0;

      if (rH > 0) {
        final rect = Rect.fromLTWH(centerX - barWidth / 2, currentY - rH, barWidth, rH);
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isPreview
                ? [previewColor, previewColor.withValues(alpha: 0.6)]
                : [rescuedColor, AppColors.low],
          ).createShader(rect);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: rIsTop ? const Radius.circular(6) : Radius.zero,
            topRight: rIsTop ? const Radius.circular(6) : Radius.zero,
            bottomLeft: const Radius.circular(2),
            bottomRight: const Radius.circular(2),
          ),
          paint,
        );
        currentY -= rH;
      }

      if (uH > 0) {
        final rect = Rect.fromLTWH(centerX - barWidth / 2, currentY - uH, barWidth, uH);
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isPreview
                ? [previewColor, previewColor.withValues(alpha: 0.6)]
                : [AppColors.amber, usedColor],
          ).createShader(rect);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: uIsTop ? const Radius.circular(6) : Radius.zero,
            topRight: uIsTop ? const Radius.circular(6) : Radius.zero,
          ),
          paint,
        );
        currentY -= uH;
      }

      if (dH > 0) {
        final rect = Rect.fromLTWH(centerX - barWidth / 2, currentY - dH, barWidth, dH);
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isPreview
                ? [previewColor, previewColor.withValues(alpha: 0.6)]
                : [discardedColor, AppColors.expired],
          ).createShader(rect);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: const Radius.circular(6),
            topRight: const Radius.circular(6),
          ),
          paint,
        );
      }

      final textSpan = TextSpan(
        text: item.dayLabel,
        style: TextStyle(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        Offset(centerX - textPainter.width / 2, size.height - bottomPadding + 6),
      );
    }

    if (isPreview && scanProgress >= 0.0 && scanProgress <= 1.0) {
      final scanX = width * scanProgress;
      final scanRect = Rect.fromLTWH(scanX - 18, topPadding, 36, availableHeight);
      final scanPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            scanLineColor.withValues(alpha: 0),
            scanLineColor,
            scanLineColor.withValues(alpha: 0),
          ],
        ).createShader(scanRect);
      canvas.drawRect(scanRect, scanPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.animationProgress != animationProgress ||
        oldDelegate.scanProgress != scanProgress ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.isPreview != isPreview ||
        oldDelegate.items != items;
  }
}
