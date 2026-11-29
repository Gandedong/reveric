// dart format width=80
// ignore_for_file: type=lint
part of 'scene_environment_dao.dart';

mixin _$SceneEnvironmentDaoMixin on DatabaseAccessor<NovelContentDatabase> {
  $SceneEnvironmentsTable get sceneEnvironments =>
      attachedDatabase.sceneEnvironments;
  $SceneEnvironmentImagesTable get sceneEnvironmentImages =>
      attachedDatabase.sceneEnvironmentImages;
  SceneEnvironmentDaoManager get managers => SceneEnvironmentDaoManager(this);
}

class SceneEnvironmentDaoManager {
  final _$SceneEnvironmentDaoMixin _db;
  SceneEnvironmentDaoManager(this._db);
  $$SceneEnvironmentsTableTableManager get sceneEnvironments =>
      $$SceneEnvironmentsTableTableManager(
        _db.attachedDatabase,
        _db.sceneEnvironments,
      );
  $$SceneEnvironmentImagesTableTableManager get sceneEnvironmentImages =>
      $$SceneEnvironmentImagesTableTableManager(
        _db.attachedDatabase,
        _db.sceneEnvironmentImages,
      );
}
