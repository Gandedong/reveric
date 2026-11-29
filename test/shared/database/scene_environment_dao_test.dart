// 职责: 验证场景环境条目与派生图的创建、选中切换和光影持久化。
// 关联文件:
//   lib/shared/database/novel_content_daos/scene_environment_dao.dart
//   lib/shared/database/novel_content_database.dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveric/shared/database/novel_content_database.dart';

void main() {
  test('scene environments keep one selected image per environment', () async {
    final db = NovelContentDatabase.forTest(NativeDatabase.memory());
    addTearDown(db.close);
    final dao = db.sceneEnvironmentDao;

    final environmentId = await dao.createEnvironment(
      sceneId: 'scene-1',
      kind: 'time',
      label: '清晨',
      description: '清晨，冷调晨光',
      sortOrder: 0,
    );
    final first = await dao.addImage(
      environmentId: environmentId,
      assetId: 'asset-a',
      prompt: 'first',
      lights: '{"keyLight":0.8}',
    );
    final second = await dao.addImage(
      environmentId: environmentId,
      assetId: 'asset-b',
      prompt: 'second',
      lights: '{"keyLight":0.3}',
      selected: true,
    );

    expect((await dao.environment(environmentId))!.label, '清晨');
    expect(await dao.images(environmentId), hasLength(2));
    expect((await dao.image(first))!.selected, isFalse);
    expect((await dao.image(second))!.selected, isTrue);
    expect((await dao.selectedImage('scene-1'))!.id, second);

    await dao.selectImage(first);
    expect((await dao.image(first))!.selected, isTrue);
    expect((await dao.image(second))!.selected, isFalse);
    expect((await dao.selectedImage('scene-1'))!.id, first);

    await dao.updateImage(first, lights: '{"keyLight":0.55}');
    expect((await dao.image(first))!.lights, '{"keyLight":0.55}');
  });
}
