// 职责: 场景环境服务的 Riverpod 装配。
// 关联文件:
//   lib/shared/services/production/scene_environment_service.dart
//   lib/shared/providers/novel_providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/production/scene_environment_service.dart';
import 'novel_providers.dart';

final sceneEnvironmentServiceProvider =
    Provider.family<SceneEnvironmentService, ({String path, String novelId})>((
      ref,
      key,
    ) {
      return SceneEnvironmentService(
        ref: ref,
        database: ref.watch(novelContentDatabaseProvider(key.path)),
        appDatabase: ref.watch(appDatabaseProvider),
        novelId: key.novelId,
      );
    });
