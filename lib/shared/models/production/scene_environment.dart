// 职责: 场景环境（时间/地点/季节/天气）与人物光影的模型和提示词描述。
// 关联文件:
//   lib/shared/database/novel_content_daos/scene_environment_dao.dart

/// 时间预设：先只做时间，地点/季节/天气沿用同一结构。
class SceneEnvironmentPreset {
  const SceneEnvironmentPreset(this.key, this.label, this.prompt);
  final String key;
  final String label;
  final String prompt;
}

const sceneTimePresets = <SceneEnvironmentPreset>[
  SceneEnvironmentPreset('dawn', '清晨', '清晨，低角度冷调晨光，薄雾，阴影偏长，空气清透'),
  SceneEnvironmentPreset('morning', '上午', '上午，明亮柔和的白日光，阴影清晰但不过硬'),
  SceneEnvironmentPreset('noon', '正午', '正午，顶光，短而硬的阴影，环境明亮'),
  SceneEnvironmentPreset('afternoon', '午后', '午后，暖调侧光，光线偏斜，阴影拉长'),
  SceneEnvironmentPreset('dusk', '黄昏', '黄昏，低角度暖橙光，长阴影，天空偏暖'),
  SceneEnvironmentPreset('night', '夜晚', '夜晚，低照度，冷蓝环境光，局部暖色光源，暗部深'),
];

/// 环境光与人物光分开保存，避免调人物光时把场景时间也改掉。
class SceneLighting {
  const SceneLighting({
    this.environmentIntensity = 0.7,
    this.environmentTemperature = 5600,
    this.keyLight = 0.8,
    this.fillLight = 0.35,
    this.rimLight = 0.25,
    this.characterTemperature = 5200,
  });

  final double environmentIntensity;
  final double environmentTemperature;
  final double keyLight;
  final double fillLight;
  final double rimLight;
  final double characterTemperature;

  SceneLighting copyWith({
    double? environmentIntensity,
    double? environmentTemperature,
    double? keyLight,
    double? fillLight,
    double? rimLight,
    double? characterTemperature,
  }) {
    return SceneLighting(
      environmentIntensity: environmentIntensity ?? this.environmentIntensity,
      environmentTemperature:
          environmentTemperature ?? this.environmentTemperature,
      keyLight: keyLight ?? this.keyLight,
      fillLight: fillLight ?? this.fillLight,
      rimLight: rimLight ?? this.rimLight,
      characterTemperature:
          characterTemperature ?? this.characterTemperature,
    );
  }

  Map<String, dynamic> toJson() => {
    'environmentIntensity': environmentIntensity,
    'environmentTemperature': environmentTemperature,
    'keyLight': keyLight,
    'fillLight': fillLight,
    'rimLight': rimLight,
    'characterTemperature': characterTemperature,
  };

  factory SceneLighting.fromJson(Map<String, dynamic>? json) {
    double read(String key, double fallback) {
      final value = json?[key];
      return value is num ? value.toDouble() : fallback;
    }

    return SceneLighting(
      environmentIntensity: read('environmentIntensity', 0.7),
      environmentTemperature: read('environmentTemperature', 5600),
      keyLight: read('keyLight', 0.8),
      fillLight: read('fillLight', 0.35),
      rimLight: read('rimLight', 0.25),
      characterTemperature: read('characterTemperature', 5200),
    );
  }

  /// 拼进生图提示词；环境光只描述场景，人物光只描述人物。
  String describeForPrompt() {
    final env = environmentIntensity < 0.35
        ? '环境光很暗'
        : environmentIntensity > 0.8
        ? '环境光很亮'
        : '环境光适中';
    final key = keyLight < 0.35
        ? '人物主光弱'
        : keyLight > 0.75
        ? '人物主光强'
        : '人物主光适中';
    return '$env，色温 ${environmentTemperature.round()}K；'
        '$key，补光 ${(fillLight * 100).round()}%，'
        '轮廓光 ${(rimLight * 100).round()}%，'
        '人物色温 ${characterTemperature.round()}K';
  }
}
