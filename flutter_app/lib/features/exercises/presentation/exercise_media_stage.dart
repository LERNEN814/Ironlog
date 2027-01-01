// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/exercise_template.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../heatmap/domain/ironlog_muscle_mapping.dart';
import '../../heatmap/presentation/gymmane/body_art.dart';
import '../../heatmap/presentation/gymmane/body_map.dart';
import '../data/exercise_catalog.dart';
import '../data/exercise_dataset_loader.dart';
import 'talktofit_player_widget.dart';

/// Unified exercise visual stage:
/// - List / compact cards (`animate == false`): renders the pre-rendered 3D
///   keyframe WebP screenshot (`assets/exercises/thumbs/<clipId>.webp`) so users
///   instantly recognize the movement pattern at a glance, falling back cleanly
///   to [BodyZoneArt] / dumbbell icon for custom user exercises without a 3D clip.
/// - Detail view (`animate == true`): renders the interactive OpenGL ES 3
///   [TalktoFitPlayerWidget] when a 3D clip exists.
class ExerciseMediaStage extends ConsumerWidget {
  const ExerciseMediaStage({
    super.key,
    required this.exercise,
    this.animate = false,
    this.size = 180,
    this.show3dBadge = true,
  });

  final ExerciseTemplate exercise;
  final bool animate;
  final double size;
  final bool show3dBadge;

  /// Computes the square decode extent in physical pixels used by
  /// [ExerciseMediaStage] thumbnails so offscreen capture precaching always
  /// matches the exact [ResizeImage] cache key.
  static int thumbnailCacheExtentPx(double size, double devicePixelRatio) =>
      (size * devicePixelRatio).round().clamp(64, 512);

  /// Builds the exact [ImageProvider] used to display a TalktoFit 3D thumbnail
  /// at [size] logical pixels and [devicePixelRatio].
  static ImageProvider<Object> thumbnailImageProvider(
    String assetPath, {
    required double size,
    required double devicePixelRatio,
  }) {
    final cachePx = thumbnailCacheExtentPx(size, devicePixelRatio);
    return ResizeImage.resizeIfNeeded(
      cachePx,
      cachePx,
      AssetImage(assetPath),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visualPrefs = ref.watch(
      appSettingsProvider.select((asyncSettings) {
        final s = asyncSettings.valueOrNull ?? AppSettings.defaults;
        return (bodyArtSex: s.bodyArtSex, heatmapTone: s.heatmapTone);
      }),
    );
    final clipId = extractTalktoFitClipId(
      exercise,
      legacyAliases: legacyExerciseAliases,
    );

    if (animate && clipId != null) {
      final meta = talktofitExerciseMetaByClipId[clipId];
      return TalktoFitPlayerWidget(
        exercise: exercise,
        clipId: clipId,
        initialSex: visualPrefs.bodyArtSex,
        heatmapTone: visualPrefs.heatmapTone,
        mistakes: meta?.mistakes ?? const <TalktoFitMistake>[],
        height: size < 220 ? 240 : size,
      );
    }

    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final thumbPath = talktofitThumbAssetPath(
      exercise,
      legacyAliases: legacyExerciseAliases,
    );
    final mapped = mapExerciseTargetMuscles(exercise.targetMuscleIds);
    final hasMuscles =
        mapped.primary.isNotEmpty || mapped.secondary.isNotEmpty;
    final radius = BorderRadius.circular(size >= 120 ? 20 : 14);
    final compact = size < 100;

    Widget buildFallback() => Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? 4 : 10),
        child: hasMuscles
            ? FittedBox(
                fit: BoxFit.contain,
                child: BodyZoneArt(
                  muscles: mapped.primary,
                  secondaryMuscles: mapped.secondary,
                  height: size * 0.86,
                  tone: visualPrefs.heatmapTone,
                  art: bodyArtFor(visualPrefs.bodyArtSex),
                ),
              )
            : Icon(
                Icons.fitness_center_rounded,
                size: compact ? 22 : 42,
                color: colors.accent.withValues(alpha: 0.72),
              ),
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101724) : const Color(0xFF162033),
        borderRadius: radius,
        border: Border.all(color: colors.cardBorder, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.08),
            blurRadius: compact ? 6 : 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (thumbPath != null)
              Image(
                image: thumbnailImageProvider(
                  thumbPath,
                  size: size,
                  devicePixelRatio: dpr,
                ),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => buildFallback(),
              )
            else
              buildFallback(),
            if (show3dBadge && clipId != null && size >= 52)
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '3D',
                    style: AppTypography.caption.copyWith(
                      fontSize: compact ? 8.5 : 10,
                      height: 1.1,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
