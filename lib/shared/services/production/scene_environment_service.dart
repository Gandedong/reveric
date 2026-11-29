// 职责: 场景环境资产的读取、时间预设创建、AI 派生图与镜头引用绑定。
// 关联文件:
//   lib/shared/database/novel_content_daos/scene_environment_dao.dart
//   lib/shared/models/production/scene_environment.dart
//   lib/shared/providers/ai_providers.dart
//   lib/shared/providers/scene_environment_providers.dart
// 遵循的 Rules:
//   .agents/rules/service-naming.md
//   .agents/rules/ai-calling.md
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../database/novel_content_database.dart';
import '../../database/novel_content_daos/scene_environment_dao.dart';
import '../../models/production/input.dart';
import '../../models/production/scene_environment.dart';
import '../../models/video/request.dart';
import '../../providers/ai_providers.dart';
import '../../utils/storage_paths.dart';
import '../ai/image.dart';

class SceneEnvironmentBundle {
  const SceneEnvironmentBundle(this.environment, this.images);
  final SceneEnvironmentRow environment;
  final List<SceneEnvironmentImageRow> images;
}

class SceneEnvironmentService {
  SceneEnvironmentService({
    required this.ref,
    required this.database,
    required this.appDatabase,
    required this.novelId,
  });

  final Ref ref;
  final NovelContentDatabase database;
  final AppDatabase appDatabase;
  final String novelId;

  SceneEnvironmentDao get _dao => database.sceneEnvironmentDao;

  Future<List<SceneEnvironmentBundle>> load(String sceneId) async {
    final environments = await _dao.environments(sceneId);
    return [
      for (final environment in environments)
        SceneEnvironmentBundle(
          environment,
          await _dao.images(environment.id),
        ),
    ];
  }

  Future<SceneEnvironmentRow> ensurePreset(
    String sceneId,
    SceneEnvironmentPreset preset,
    int order,
  ) async {
    final existing = await _dao.environments(sceneId);
    for (final row in existing) {
      if (row.kind == 'time' && row.label == preset.label) return row;
    }
    final id = await _dao.createEnvironment(
      sceneId: sceneId,
      kind: 'time',
      label: preset.label,
      description: preset.prompt,
      sortOrder: order,
    );
    return (await _dao.environment(id))!;
  }

  Future<List<SceneEnvironmentImageRow>> generate({
    required String environmentId,
    required String prompt,
    SceneLighting lighting = const SceneLighting(),
    String? referenceAssetId,
    String? referenceImageId,
  }) async {
    final fullPrompt = '$prompt。${lighting.describeForPrompt()}。';
    final options = ImageInvocationOptions(preferredRatio: '16:9');
    final AiImageGenerationResult result;
    if (referenceAssetId != null && referenceAssetId.isNotEmpty) {
      final callback = ref.read(imageEditCallbackProvider(novelId));
      if (callback == null) {
        throw StateError('image_model_not_configured');
      }
      final path = await _assetPath(referenceAssetId);
      result = await callback(fullPrompt, imageData: path, options: options);
    } else {
      final callback = ref.read(imageGenerationCallbackProvider(novelId));
      if (callback == null) {
        throw StateError('image_model_not_configured');
      }
      result = await callback(fullPrompt, options: options);
    }
    final created = <SceneEnvironmentImageRow>[];
    final images = result.images;
    for (var i = 0; i < images.length; i += 1) {
      final assetId = images[i].assetId;
      if (assetId == null || assetId.isEmpty) continue;
      final id = await _dao.addImage(
        environmentId: environmentId,
        assetId: assetId,
        prompt: fullPrompt,
        parentImageId: referenceImageId,
        lights: _encode(lighting),
        selected: i == 0,
      );
      final row = await _dao.image(id);
      if (row != null) created.add(row);
    }
    return created;
  }

  Future<void> updateLighting(
    String imageId,
    SceneLighting lighting,
  ) async {
    await _dao.updateImage(imageId, lights: _encode(lighting));
  }

  Future<void> applyToClip({
    required String clipId,
    required String imageId,
  }) async {
    final image = await _dao.image(imageId);
    final assetId = image?.assetId;
    if (assetId == null || assetId.isEmpty) {
      throw StateError('environment_image_asset_missing');
    }
    final clip = await (database.select(database.productionClips)
          ..where((t) => t.id.equals(clipId)))
        .getSingleOrNull();
    if (clip == null) throw StateError('clip_missing');
    final inputs = <ProductionInput>[
      ...clip.inputs.where(
        (input) =>
            !(input.refType == ProductionInputType.asset &&
                input.refId == assetId),
      ),
      ProductionInput.asset(assetId, VideoInputRole.reference_image),
    ];
    await (database.update(database.productionClips)
          ..where((t) => t.id.equals(clipId)))
        .write(
          ProductionClipsCompanion(
            inputs: Value(inputs),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  String _encode(SceneLighting lighting) =>
      jsonEncode(lighting.toJson());

  Future<String> _assetPath(String assetId) async {
    final row = await (appDatabase.select(appDatabase.assets)
          ..where((t) => t.id.equals(assetId)))
        .getSingleOrNull();
    final stored = row?.path;
    final resolved = RevericPaths.resolveStored(stored);
    if (resolved == null) throw StateError('asset_file_missing');
    return resolved;
  }
}
