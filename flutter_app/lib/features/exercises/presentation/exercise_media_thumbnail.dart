// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/models/exercise_template.dart';

/// Uses the bundled still image for catalog scrolling. The GIF remains
/// available on the active workout page, while thumbnails keep the 1324-item
/// picker lightweight and deterministic.
class ExerciseMediaThumbnail extends StatelessWidget {
  const ExerciseMediaThumbnail({
    super.key,
    required this.exercise,
    this.animate = false,
    this.fit = BoxFit.cover,
  });

  final ExerciseTemplate exercise;
  final bool animate;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final gifPath = exercise.mediaGifPath;
    final imagePath = exercise.mediaImagePath;
    final mediaPath = animate && gifPath?.trim().isNotEmpty == true
        ? gifPath
        : imagePath?.trim().isNotEmpty == true
        ? imagePath
        : gifPath?.trim().isNotEmpty == true
        ? gifPath
        : null;
    if (mediaPath == null) {
      return const _FallbackThumbnail();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.asset(
        mediaPath,
        fit: fit,
        errorBuilder: (_, _, _) => const _FallbackThumbnail(),
      ),
    );
  }
}

class _FallbackThumbnail extends StatelessWidget {
  const _FallbackThumbnail();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(
      Icons.fitness_center_rounded,
      color: Theme.of(context).colorScheme.onSecondaryContainer,
    ),
  );
}
