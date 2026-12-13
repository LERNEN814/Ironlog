// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/ironlog_muscle_mapping.dart';
import '../../domain/muscle_region.dart';
import '../gymmane/body_art.dart';
import '../gymmane/body_map.dart';
import '../gymmane/calendar_heatmap.dart';
import '../gymmane/heat_palette.dart';
import '../gymmane/kit_colors_bridge.dart';
import '../gymmane/svg_path.dart';

/// Unified single-geometry anatomical heatmap and muscle selector powered by
/// GymMane's `535x462` SVG-path [BodyPainter].
///
/// Visual fills, selection outlines, and tap hit-testing execute against the
/// exact same scaled `CustomPainter` coordinates so aspect ratio changes or
/// compact container heights can never introduce alignment drift.
class MuscleHeatmap extends StatelessWidget {
  const MuscleHeatmap({
    super.key,
    required this.scores,
    this.activeView = MuscleView.front,
    this.selectedRegionId,
    this.selectedMuscleIds = const <String>{},
    this.onRegionTap,
    this.pickerMode = false,
    this.bodyArtSex = 'male',
    this.tone,
    this.showViewLabels = true,
    this.showLegend = false,
    this.showReferenceRaster = false,
  });

  /// Normalized per-muscle scores (`0.0..1.0`) keyed by IronLog muscle IDs.
  final Map<String, double> scores;

  /// Active front/back spotlight cue kept for shell/tab state compatibility;
  /// both front and back anatomy halves remain visible and interactive.
  final MuscleView activeView;

  /// Selected IronLog canonical muscle ID, legacy region ID, or GymMane key.
  final String? selectedRegionId;

  /// Optional multi-select muscle IDs highlighted in [pickerMode].
  final Set<String> selectedMuscleIds;

  /// Callback fired with the resolved [MuscleRegion] when a muscle is tapped.
  final ValueChanged<MuscleRegion>? onRegionTap;

  /// When true, renders neutral anatomy silhouettes and lights up selected
  /// muscle groups for filter/picker screens (`WorkoutSetupPage`, Explorer).
  final bool pickerMode;

  /// `'male'` or `'female'` anatomy art variant.
  final String bodyArtSex;

  /// Heat palette tone (`ember`, `green`, `blue`, `mono`).
  final String? tone;

  /// Shows subtle `"正面"` / `"背面"` pills beneath the left and right figures.
  final bool showViewLabels;

  /// Shows the 5-swatch heat intensity legend row beneath the anatomy canvas.
  final bool showLegend;

  /// Retained strictly for test source compatibility; never painted.
  final bool showReferenceRaster;

  void _handleGymManeTap(String gymManeId, BodyArt art) {
    final region = muscleRegionForGymManeId(gymManeId, art: art);
    if (region == null) return;
    HapticFeedback.selectionClick();
    onRegionTap?.call(region);
  }

  @override
  Widget build(BuildContext context) {
    final appColors = AppColors.of(context);
    final gc = HeatmapKitColors.of(context);
    final art = bodyArtFor(bodyArtSex);
    final resolvedTone = tone ?? heatTone;
    final mappedScores = mapIronLogScoresToGymMane(scores);

    final singleSelected = toGymManeMuscleId(selectedRegionId);
    final selectedGymIds = <String>{
      ?singleSelected,
      for (final raw in selectedMuscleIds) ?toGymManeMuscleId(raw),
    };

    final focusOutline = selectedGymIds.length == 1
        ? selectedGymIds.first
        : singleSelected;

    final bodyWidget = pickerMode
        ? BodyMap(
            selected: selectedGymIds,
            tone: resolvedTone,
            art: art,
            onToggle: (id) => _handleGymManeTap(id, art),
          )
        : BodyHeatMap(
            intensity: mappedScores,
            focus: focusOutline,
            tone: resolvedTone,
            art: art,
            onTap: (id) => _handleGymManeTap(id, art),
          );

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '前后视肌肉训练热力图，点击独立肌群查看训练详情',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gc.border.withValues(alpha: 0.65)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final hasBoundedHeight = constraints.hasBoundedHeight;
              return Column(
                mainAxisSize: hasBoundedHeight
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                children: [
                  if (hasBoundedHeight)
                    Expanded(child: bodyWidget)
                  else
                    bodyWidget,
                  if (showViewLabels || showLegend) const SizedBox(height: 8),
                  if (showViewLabels)
                    Row(
                      children: [
                        Expanded(
                          child: Center(
                            child: _ViewLabelPill(
                              label: '正面',
                              highlighted: activeView == MuscleView.front,
                              colors: appColors,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: _ViewLabelPill(
                              label: '背面',
                              highlighted: activeView == MuscleView.back,
                              colors: appColors,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (showLegend && !pickerMode) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: HeatmapLegend(
                        tone: resolvedTone,
                        lowLabel: '低',
                        highLabel: '高',
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ViewLabelPill extends StatelessWidget {
  const _ViewLabelPill({
    required this.label,
    required this.highlighted,
    required this.colors,
  });

  final String label;
  final bool highlighted;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: highlighted
            ? colors.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.label.copyWith(
          color: highlighted ? colors.accent : colors.textSecondary,
          fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}

/// Stable muscle SVG ID lookup exposed for domain and asset tests.
@visibleForTesting
class MuscleHeatmapColorMapping {
  const MuscleHeatmapColorMapping._();

  static String? groupForSvgId(String? id) {
    final gymId = toGymManeMuscleId(id);
    if (gymId != null) return toIronLogMuscleId(gymId);
    if (id == null) return null;
    if (id.contains('pectoralis')) return 'pectorals';
    if (id.contains('deltoid')) return 'deltoids';
    if (id.contains('biceps_brachii')) return 'biceps';
    if (id.contains('triceps_brachii')) return 'triceps';
    if (id.contains('external_oblique')) return 'obliques';
    if (id.contains('rectus_abdominis')) return 'abs';
    if (id.contains('rectus_femoris') ||
        id.contains('vastus_') ||
        id.contains('sartori') ||
        id.contains('adductor') ||
        id.contains('pectineus') ||
        id.contains('gracilis')) {
      return 'quadriceps';
    }
    if (id.contains('trapezius')) return 'trapezius';
    if (id.contains('latissimus')) return 'lats';
    if (id.contains('gluteus')) return 'glutes';
    if (id.contains('hamstring') ||
        id.contains('biceps_femoris') ||
        id.contains('semitendinosus') ||
        id.contains('semimembranosus') ||
        id.contains('iliotibial')) {
      return 'hamstrings';
    }
    if (id.contains('gastrocnemius') ||
        id.contains('tibialis') ||
        id.contains('fibularis')) {
      return 'calves';
    }
    return null;
  }

  /// Exposes cached parsed path count for diagnostics.
  static int get parsedPathCacheSize => svgPathCacheSize;
}
