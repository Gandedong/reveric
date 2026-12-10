// 职责: 剪辑页左侧「光影」面板：按场景管理时间环境、生成/选用环境图、调整人物光并应用到镜头。
// 关联文件:
//   lib/shared/providers/scene_environment_providers.dart
//   lib/shared/services/production/scene_environment_service.dart
//   lib/desktop/features/editing/region.dart
// 遵循的 Rules:
//   .agents/rules/design-system.md
//   .agents/rules/hooks.md
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../shared/components/reveric_button.dart';
import '../../../shared/components/reveric_icon_button.dart';
import '../../../shared/database/novel_content_database.dart';
import '../../../shared/localization/app_localization.dart';
import '../../../shared/localization/locale_keys.dart';
import '../../../shared/models/production/scene_environment.dart';
import '../../../shared/providers/production_media.dart';
import '../../../shared/providers/scene_environment_providers.dart';
import '../../../shared/providers/storyboard.dart';
import '../../../shared/services/production/scene_environment_service.dart';
import '../../../shared/theme/theme.dart';
import 'controller.dart';
import 'inspector.dart';

class EditingLightPanel extends HookConsumerWidget {
  const EditingLightPanel({
    super.key,
    required this.controller,
    required this.novelId,
    required this.path,
    required this.episodeId,
    required this.onClose,
  });

  final EditingController controller;
  final String novelId;
  final String path;
  final String? episodeId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = RevericTheme.colorsOf(context);
    final typo = RevericTheme.typographyOf(context);
    final shots = episodeId == null
        ? const <ProductionClipRow>[]
        : ref.watch(storyboardShotsProvider(path, episodeId!)).value ??
              const <ProductionClipRow>[];
    final selectedClipId = controller.session.selected?.origin?.id;
    final selectedClip = shots.firstWhereOrNull((s) => s.id == selectedClipId);
    final sceneId = selectedClip?.sceneId ?? shots.firstWhereOrNull((s) => s.sceneId != null)?.sceneId;
    final service = ref.watch(
      sceneEnvironmentServiceProvider((path: path, novelId: novelId)),
    );
    final assets = ref.watch(mediaAssetsProvider).value ?? const [];
    final assetById = {for (final asset in assets) asset.id: asset};
    final library = controller.session.projects.library;

    final bundles = useState<List<SceneEnvironmentBundle>>(const []);
    final selectedEnvironmentId = useState<String?>(null);
    final selectedImageId = useState<String?>(null);
    final prompt = useTextEditingController();
    final busy = useState(false);
    final revision = useState(0);
    final lighting = useState(const SceneLighting());

    useEffect(() {
      if (sceneId == null) {
        bundles.value = const [];
        return null;
      }
      final currentSceneId = sceneId;
      var cancelled = false;
      service.load(currentSceneId).then((value) {
        if (cancelled) return;
        bundles.value = value;
        if (selectedEnvironmentId.value == null && value.isNotEmpty) {
          selectedEnvironmentId.value = value.first.environment.id;
        }
      });
      return () => cancelled = true;
    }, [sceneId, revision.value]);

    final selectedEnvironment = bundles.value.firstWhereOrNull(
      (b) => b.environment.id == selectedEnvironmentId.value,
    );
    final selectedImage = selectedEnvironment?.images.firstWhereOrNull(
      (i) => i.id == selectedImageId.value,
    );
    final currentClipId = selectedClip?.id;

    useEffect(() {
      if (selectedImage == null) return null;
      final raw = selectedImage.lights;
      try {
        final decoded = jsonDecode(raw);
        lighting.value = SceneLighting.fromJson(
          decoded is Map<String, dynamic> ? decoded : null,
        );
      } catch (_) {
        lighting.value = const SceneLighting();
      }
      return null;
    }, [selectedImage?.id]);

    Future<void> run(Future<void> Function() action) async {
      if (busy.value) return;
      busy.value = true;
      try {
        await action();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.t(LocaleKeys.editingLightingFailed))),
          );
        }
      } finally {
        if (context.mounted) busy.value = false;
      }
    }

    Future<void> choosePreset(SceneEnvironmentPreset preset, int index) async {
      final currentSceneId = sceneId;
      if (currentSceneId == null) return;
      await run(() async {
        final environment = await service.ensurePreset(
          currentSceneId,
          preset,
          index,
        );
        selectedEnvironmentId.value = environment.id;
        selectedImageId.value = null;
        revision.value += 1;
      });
    }

    Future<void> generate() async {
      final environment = selectedEnvironment;
      if (environment == null) return;
      await run(() async {
        final extra = prompt.text.trim();
        final base = environment.environment.description.isEmpty
            ? sceneTimePresets
                  .firstWhereOrNull(
                    (p) => p.label == environment.environment.label,
                  )
                  ?.prompt ??
              ''
            : environment.environment.description;
        final text = [base, if (extra.isNotEmpty) extra].join('。');
        final created = await service.generate(
          environmentId: environment.environment.id,
          prompt: text,
          lighting: lighting.value,
          referenceAssetId: selectedImage?.assetId,
          referenceImageId: selectedImage?.id,
        );
        selectedImageId.value = created.firstOrNull?.id;
        revision.value += 1;
      });
    }

    Future<void> saveLighting() async {
      final image = selectedImage;
      if (image == null) return;
      await run(() async {
        await service.updateLighting(image.id, lighting.value);
        revision.value += 1;
      });
    }

    Future<void> applyToClip() async {
      final image = selectedImage;
      if (image == null || currentClipId == null) return;
      await run(() async {
        await service.applyToClip(clipId: currentClipId, imageId: image.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.t(LocaleKeys.editingLightingApplied)),
            ),
          );
        }
      });
    }

    return Container(
      width: 300,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(right: BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              RevericSpacing.lg,
              RevericSpacing.sm,
              RevericSpacing.sm,
              RevericSpacing.xs,
            ),
            child: Row(
              children: [
                RevericIcon(
                  RevericIcons.light_mode_outlined,
                  size: 16,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: RevericSpacing.xs),
                Expanded(
                  child: Text(
                    context.t(LocaleKeys.editingLighting),
                    style: typo.uiMedium.copyWith(color: colors.textPrimary),
                  ),
                ),
                RevericIconButton(
                  icon: RevericIcons.close,
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: onClose,
                ),
              ],
            ),
          ),
          Expanded(
            child: sceneId == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(RevericSpacing.lg),
                      child: Text(
                        context.t(LocaleKeys.editingLightingNoScene),
                        textAlign: TextAlign.center,
                        style: typo.uiSmall.copyWith(color: colors.textMuted),
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      RevericSpacing.lg,
                      0,
                      RevericSpacing.lg,
                      RevericSpacing.lg,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.t(LocaleKeys.editingLightingTime),
                          style: typo.uiSmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: RevericSpacing.xs),
                        Wrap(
                          spacing: RevericSpacing.xs,
                          runSpacing: RevericSpacing.xs,
                          children: [
                            for (final (index, preset)
                                in sceneTimePresets.indexed)
                              ChoiceChip(
                                label: Text(preset.label),
                                selected:
                                    selectedEnvironment
                                        ?.environment
                                        .label ==
                                    preset.label,
                                onSelected: busy.value
                                    ? null
                                    : (_) => choosePreset(preset, index),
                              ),
                          ],
                        ),
                        if (selectedEnvironment != null) ...[
                          const SizedBox(height: RevericSpacing.md),
                          TextField(
                            controller: prompt,
                            minLines: 2,
                            maxLines: 3,
                            decoration: InputDecoration(
                              labelText: context.t(
                                LocaleKeys.editingLightingPrompt,
                              ),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: RevericSpacing.sm),
                          RevericButton.primary(
                            icon: RevericIcons.auto_awesome,
                            label: context.t(
                              LocaleKeys.editingLightingGenerate,
                            ),
                            size: RevericButtonSize.compact,
                            onPressed: busy.value ? null : generate,
                          ),
                          const SizedBox(height: RevericSpacing.md),
                          if (selectedEnvironment.images.isEmpty)
                            Text(
                              context.t(LocaleKeys.editingLightingEmpty),
                              style: typo.uiSmall.copyWith(
                                color: colors.textMuted,
                              ),
                            )
                          else
                            GridView.count(
                              crossAxisCount: 2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              mainAxisSpacing: RevericSpacing.xs,
                              crossAxisSpacing: RevericSpacing.xs,
                              childAspectRatio: 16 / 10,
                              children: [
                                for (final image
                                    in selectedEnvironment.images)
                                  _EnvironmentTile(
                                    image: image,
                                    path: image.assetId == null
                                        ? null
                                        : assetById[image.assetId!]?.path == null
                                        ? null
                                        : library.resolvePath(
                                            assetById[image.assetId!]!.path!,
                                          ),
                                    selected:
                                        image.id == selectedImageId.value,
                                    onTap: () {
                                      selectedImageId.value = image.id;
                                    },
                                  ),
                              ],
                            ),
                          if (selectedImage != null) ...[
                            const SizedBox(height: RevericSpacing.md),
                            _LightSlider(
                              label: context.t(LocaleKeys.editingLightingKey),
                              value: lighting.value.keyLight,
                              onChanged: (v) => lighting.value = lighting
                                  .value
                                  .copyWith(keyLight: v),
                            ),
                            _LightSlider(
                              label: context.t(LocaleKeys.editingLightingFill),
                              value: lighting.value.fillLight,
                              onChanged: (v) => lighting.value = lighting
                                  .value
                                  .copyWith(fillLight: v),
                            ),
                            _LightSlider(
                              label: context.t(LocaleKeys.editingLightingRim),
                              value: lighting.value.rimLight,
                              onChanged: (v) => lighting.value = lighting
                                  .value
                                  .copyWith(rimLight: v),
                            ),
                            _LightSlider(
                              label: context.t(
                                LocaleKeys.editingLightingEnvTemp,
                              ),
                              value:
                                  (lighting.value.environmentTemperature -
                                      2000) /
                                  6000,
                              onChanged: (v) => lighting.value = lighting
                                  .value
                                  .copyWith(
                                    environmentTemperature:
                                        2000 + v * 6000,
                                  ),
                            ),
                            _LightSlider(
                              label: context.t(
                                LocaleKeys.editingLightingCharacterTemp,
                              ),
                              value:
                                  (lighting.value.characterTemperature - 2000) /
                                  6000,
                              onChanged: (v) => lighting.value = lighting
                                  .value
                                  .copyWith(
                                    characterTemperature: 2000 + v * 6000,
                                  ),
                            ),
                            const SizedBox(height: RevericSpacing.xs),
                            Row(
                              children: [
                                Expanded(
                                  child: RevericButton.text(
                                    label: context.t(
                                      LocaleKeys.editingLightingSave,
                                    ),
                                    size: RevericButtonSize.compact,
                                    onPressed: busy.value
                                        ? null
                                        : saveLighting,
                                  ),
                                ),
                                Expanded(
                                  child: RevericButton.primary(
                                    label: context.t(
                                      LocaleKeys.editingLightingApply,
                                    ),
                                    size: RevericButtonSize.compact,
                                    onPressed:
                                        busy.value || currentClipId == null
                                        ? null
                                        : applyToClip,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _EnvironmentTile extends StatelessWidget {
  const _EnvironmentTile({
    required this.image,
    required this.path,
    required this.selected,
    required this.onTap,
  });
  final SceneEnvironmentImageRow image;
  final String? path;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = RevericTheme.colorsOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RevericRadius.medium),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(RevericRadius.medium),
          border: Border.all(
            color: selected ? colors.accent : colors.border,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            EditingMediaThumb(path: path, type: 'image', size: const Size(150, 94)),
            if (selected)
              Positioned(
                right: 4,
                top: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: BorderRadius.circular(RevericRadius.small),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    child: Text(
                      context.t(LocaleKeys.editingLightingSelected),
                      style: RevericTheme.typographyOf(
                        context,
                      ).uiTiny.copyWith(color: colors.onAccent),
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

class _LightSlider extends StatelessWidget {
  const _LightSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = RevericTheme.colorsOf(context);
    final typo = RevericTheme.typographyOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: typo.uiTiny.copyWith(color: colors.textSecondary),
              ),
            ),
            Text(
              '${(value * 100).round()}%',
              style: typo.uiTiny.copyWith(color: colors.textMuted),
            ),
          ],
        ),
        Slider(value: value.clamp(0, 1), onChanged: onChanged),
      ],
    );
  }
}
