import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/exercise_template.dart';
import '../../../core/providers/repository_providers.dart';
import '../data/exercise_dataset_loader.dart';
import 'exercise_localization.dart';
import 'exercise_media_thumbnail.dart';

class ExerciseExplorerPage extends ConsumerStatefulWidget {
  const ExerciseExplorerPage({super.key});

  @override
  ConsumerState<ExerciseExplorerPage> createState() =>
      _ExerciseExplorerPageState();
}

class _ExerciseExplorerPageState extends ConsumerState<ExerciseExplorerPage> {
  String _query = '';
  String? _bodyPart;

  @override
  Widget build(BuildContext context) {
    final datasetState = ref.watch(exerciseDatasetProvider);
    final saved =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];

    return Scaffold(
      appBar: AppBar(title: const Text('动作探索')),
      body: SafeArea(
        child: datasetState.when(
          data: (dataset) => _buildCatalog(context, dataset, saved),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('动作库加载失败'),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => ref.invalidate(exerciseDatasetProvider),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCatalog(
    BuildContext context,
    List<ExerciseTemplate> dataset,
    List<ExerciseTemplate> saved,
  ) {
    final byId = <String, ExerciseTemplate>{
      for (final exercise in dataset) exercise.id: exercise,
      for (final exercise in saved) exercise.id: exercise,
    };
    final exercises = byId.values.toList()
      ..sort(
        (a, b) =>
            localizedExerciseName(a.name)
                .compareTo(localizedExerciseName(b.name)),
      );
    final bodyParts =
        exercises
            .map((exercise) => exercise.bodyPart?.trim().toLowerCase())
            .whereType<String>()
            .where((part) => part.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final selectedBodyPart = bodyParts.contains(_bodyPart) ? _bodyPart : null;
    final query = _query.trim().toLowerCase();
    final filtered = exercises
        .where((exercise) {
          final part = exercise.bodyPart?.trim().toLowerCase();
          if (selectedBodyPart != null && part != selectedBodyPart) {
            return false;
          }
          if (query.isEmpty) {
            return true;
          }
          final searchText = [
            localizedExerciseSearchText(exercise.name),
            if (part != null) localizedBodyPartName(part),
            localizedEquipment(exercise.equipment),
            localizedMuscleNames(exercise.targetMuscleIds),
            exercise.targetMuscleIds.join(' '),
          ].join(' ').toLowerCase();
          return searchText.contains(query);
        })
        .toList(growable: false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: '搜索动作名称或部位',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: DropdownButtonFormField<String?>(
            initialValue: selectedBodyPart,
            decoration: const InputDecoration(
              labelText: '训练部位',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('全部部位')),
              ...bodyParts.map(
                (part) => DropdownMenuItem<String?>(
                  value: part,
                  child: Text(localizedBodyPartName(part)),
                ),
              ),
            ],
            onChanged: (value) => setState(() => _bodyPart = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('共 ${filtered.length} 个动作'),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('没有符合条件的动作'))
              : ListView.builder(
                  itemCount: filtered.length,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemBuilder: (context, index) =>
                      _ExerciseCard(exercise: filtered[index]),
                ),
        ),
      ],
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.exercise});

  final ExerciseTemplate exercise;

  @override
  Widget build(BuildContext context) {
    final equipment = localizedEquipment(exercise.equipment);
    final bodyPart = exercise.bodyPart?.trim().isNotEmpty == true
        ? localizedBodyPartName(exercise.bodyPart!)
        : null;
    final muscles = localizedMuscleNames(exercise.targetMuscleIds);
    final hasMedia =
        exercise.mediaGifPath?.trim().isNotEmpty == true ||
        exercise.mediaImagePath?.trim().isNotEmpty == true;
    final attribution = exercise.attribution?.trim();
    final attributionLabel = hasMedia && attribution?.isNotEmpty == true
        ? Text(
            attribution!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          )
        : null;
    final expandedAttribution = hasMedia && attribution?.isNotEmpty == true
        ? <Widget>[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                attribution!,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ]
        : null;
    final mediaPreview = hasMedia
        ? AspectRatio(
            aspectRatio: 1.5,
            child: ExerciseMediaThumbnail(
              exercise: exercise,
              animate: true,
              fit: BoxFit.contain,
            ),
          )
        : null;
    final details = [
      ?bodyPart,
      equipment,
      if (muscles.isNotEmpty) muscles,
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey(exercise.id),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        leading: SizedBox(
          width: 64,
          height: 64,
          child: ExerciseMediaThumbnail(exercise: exercise, animate: true),
        ),
        title: Text(
          localizedExerciseName(exercise.name),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
            ?attributionLabel,
          ],
        ),
        children: [
          ?mediaPreview,
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(details, style: Theme.of(context).textTheme.bodyMedium),
          ),
          ...?expandedAttribution,
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('动作说明', style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: 4),
          if (exercise.instructionSteps.isEmpty)
            const Align(alignment: Alignment.centerLeft, child: Text('暂无动作说明'))
          else
            for (
              var index = 0;
              index < exercise.instructionSteps.length;
              index++
            )
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${index + 1}. '),
                    Expanded(child: Text(exercise.instructionSteps[index])),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
