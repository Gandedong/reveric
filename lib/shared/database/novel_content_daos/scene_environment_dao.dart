// 职责: 场景环境资产（时间/地点/季节/天气）与派生图的数据访问。
// 关联文件:
//   lib/shared/database/novel_content_database.dart
//   lib/shared/models/production/scene_environment.dart
import 'package:drift/drift.dart';

import '../novel_content_database.dart';

part 'scene_environment_dao.drift.dart';

@DriftAccessor(tables: [SceneEnvironments, SceneEnvironmentImages])
class SceneEnvironmentDao extends DatabaseAccessor<NovelContentDatabase>
    with _$SceneEnvironmentDaoMixin {
  SceneEnvironmentDao(super.db);

  Future<List<SceneEnvironmentRow>> environments(String sceneId) {
    return (select(sceneEnvironments)
          ..where(
            (t) =>
                t.sceneId.equals(sceneId) &
                t.deletedAt.equals(notDeletedSentinel),
          )
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.createdAt),
          ]))
        .get();
  }

  Future<SceneEnvironmentRow?> environment(String id) {
    return (select(sceneEnvironments)..where(
          (t) => t.id.equals(id) & t.deletedAt.equals(notDeletedSentinel),
        ))
        .getSingleOrNull();
  }

  Future<List<SceneEnvironmentImageRow>> images(String environmentId) {
    return (select(sceneEnvironmentImages)
          ..where(
            (t) =>
                t.environmentId.equals(environmentId) &
                t.deletedAt.equals(notDeletedSentinel),
          )
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.createdAt),
          ]))
        .get();
  }

  Future<SceneEnvironmentImageRow?> image(String id) {
    return (select(sceneEnvironmentImages)..where(
          (t) => t.id.equals(id) & t.deletedAt.equals(notDeletedSentinel),
        ))
        .getSingleOrNull();
  }

  Future<SceneEnvironmentImageRow?> selectedImage(String sceneId) async {
    final query = select(sceneEnvironmentImages).join([
      innerJoin(
        sceneEnvironments,
        sceneEnvironments.id.equalsExp(sceneEnvironmentImages.environmentId),
      ),
    ])
      ..where(
        sceneEnvironments.sceneId.equals(sceneId) &
            sceneEnvironments.deletedAt.equals(notDeletedSentinel) &
            sceneEnvironmentImages.deletedAt.equals(notDeletedSentinel) &
            sceneEnvironmentImages.selected.equals(true),
      )
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row?.readTable(sceneEnvironmentImages);
  }

  Future<String> createEnvironment({
    required String sceneId,
    required String kind,
    required String label,
    String description = '',
    int sortOrder = 0,
  }) async {
    final id = _newId('env');
    await into(sceneEnvironments).insert(
      SceneEnvironmentsCompanion.insert(
        id: id,
        sceneId: sceneId,
        kind: Value(kind),
        label: Value(label),
        description: Value(description),
        sortOrder: Value(sortOrder),
      ),
    );
    return id;
  }

  Future<int> updateEnvironment(
    String id, {
    String? label,
    String? description,
  }) {
    return (update(sceneEnvironments)..where((t) => t.id.equals(id))).write(
      SceneEnvironmentsCompanion(
        label: label == null ? const Value.absent() : Value(label),
        description: description == null
            ? const Value.absent()
            : Value(description),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<String> addImage({
    required String environmentId,
    String? assetId,
    String prompt = '',
    String? parentImageId,
    String lights = '{}',
    bool selected = false,
  }) async {
    final id = _newId('envi');
    final existing = await images(environmentId);
    await transaction(() async {
      if (selected && existing.isNotEmpty) {
        await (update(sceneEnvironmentImages)
              ..where((t) => t.environmentId.equals(environmentId)))
            .write(const SceneEnvironmentImagesCompanion(selected: Value(false)));
      }
      await into(sceneEnvironmentImages).insert(
        SceneEnvironmentImagesCompanion.insert(
          id: id,
          environmentId: environmentId,
          assetId: Value(assetId),
          prompt: Value(prompt),
          parentImageId: Value(parentImageId),
          lights: Value(lights),
          selected: Value(selected || existing.isEmpty),
          sortOrder: Value(existing.length),
        ),
      );
    });
    return id;
  }

  Future<void> selectImage(String id) async {
    final row = await image(id);
    if (row == null) return;
    await transaction(() async {
      await (update(sceneEnvironmentImages)
            ..where((t) => t.environmentId.equals(row.environmentId)))
          .write(const SceneEnvironmentImagesCompanion(selected: Value(false)));
      await (update(sceneEnvironmentImages)..where((t) => t.id.equals(id)))
          .write(
            SceneEnvironmentImagesCompanion(
              selected: const Value(true),
              updatedAt: Value(DateTime.now()),
            ),
          );
    });
  }

  Future<int> updateImage(
    String id, {
    String? lights,
    String? prompt,
  }) {
    return (update(sceneEnvironmentImages)..where((t) => t.id.equals(id)))
        .write(
          SceneEnvironmentImagesCompanion(
            lights: lights == null ? const Value.absent() : Value(lights),
            prompt: prompt == null ? const Value.absent() : Value(prompt),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  Future<int> softDeleteImage(String id) {
    return (update(sceneEnvironmentImages)..where((t) => t.id.equals(id)))
        .write(
          SceneEnvironmentImagesCompanion(
            deletedAt: Value(DateTime.now()),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  String _newId(String prefix) {
    final micros = DateTime.now().microsecondsSinceEpoch;
    return '${prefix}_${micros.toRadixString(36)}';
  }
}
