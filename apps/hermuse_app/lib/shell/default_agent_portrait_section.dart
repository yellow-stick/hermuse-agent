import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hermuse_state/hermuse_state.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../l10n/hermuse_localizations.dart';
import 'agent_avatar.dart' show AgentPortrait, avatarErrorText;

/// Picks the portrait of the instance's default agent, so the bot users see
/// first is not stuck with the artwork it shipped with.
///
/// Lives in Settings → Appearance, right below the theme controls: the
/// choice writes `ui_meta.hermuse.avatar_id` of the default profile and
/// leaves its name and SOUL prompt untouched.
final class DefaultAgentPortraitSection extends ConsumerStatefulWidget {
  const DefaultAgentPortraitSection({required this.instanceId, super.key});

  final String instanceId;

  @override
  ConsumerState<DefaultAgentPortraitSection> createState() =>
      _DefaultAgentPortraitSectionState();
}

final class _DefaultAgentPortraitSectionState
    extends ConsumerState<DefaultAgentPortraitSection> {
  bool _saving = false;
  String? _savedId;
  String? _error;

  Future<void> _choose(AgentProfile agent, AgentAvatar avatar) async {
    if (_saving || agent.avatarId == avatar.id) return;
    setState(() {
      _saving = true;
      _savedId = null;
      _error = null;
    });
    try {
      await ref
          .read(agentProfilesProvider(widget.instanceId).notifier)
          .saveAvatar(agent: agent, avatarId: avatar.id);
      if (mounted) setState(() => _savedId = avatar.id);
    } on Object catch (error) {
      if (mounted) setState(() => _error = avatarErrorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final profiles = ref.watch(agentProfilesProvider(widget.instanceId));
    final agent = profiles.value
        ?.where((item) => item.isDefault || item.profile == 'default')
        .firstOrNull;
    final generated = agent == null
        ? null
        : ref
              .watch(
                agentAvatarProvider(widget.instanceId, profile: agent.profile),
              )
              .value;
    final hasGenerated = generated?.hasPortrait ?? false;
    final muted = YsType.body.flutter.copyWith(
      color: palette.contentMutedColor,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.paperColor,
        borderRadius: BorderRadius.circular(YsRadius.bubble),
        border: Border.all(color: palette.lineColor, width: ysHairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(YsSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Default agent portrait'),
              style: YsType.title.flutter,
            ),
            const SizedBox(height: YsSpace.xs),
            Text(
              context.tr(
                'The portrait the default agent shows across Hermuse.',
              ),
              style: muted,
            ),
            const SizedBox(height: YsSpace.lg),
            if (profiles.isLoading)
              Text(context.tr('Loading agents…'), style: muted)
            else if (profiles.hasError)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Could not load agents: {error} — retry', {
                      'error': '${profiles.error}',
                    }),
                    style: muted,
                  ),
                  const SizedBox(height: YsSpace.sm),
                  YsButton.neutral(
                    label: context.tr('Try again'),
                    onPressed: () => ref.invalidate(
                      agentProfilesProvider(widget.instanceId),
                    ),
                  ),
                ],
              )
            else if (agent == null)
              Text(
                context.tr('No default agent on this instance.'),
                style: muted,
              )
            else ...[
              Row(
                children: [
                  AgentPortrait(
                    instanceId: widget.instanceId,
                    profile: agent.profile,
                    avatarId: agent.avatarId,
                    size: 52,
                    semanticLabel: agent.displayName,
                  ),
                  const SizedBox(width: YsSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          agent.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: YsType.heading.flutter.copyWith(
                            color: palette.contentColor,
                          ),
                        ),
                        const SizedBox(height: YsSpace.xxs),
                        Text(
                          _savedId != null
                              ? context.tr('Portrait saved.')
                              : context.tr('Choose a portrait'),
                          style: YsType.caption.flutter.copyWith(
                            color: _savedId != null
                                ? palette.successColor
                                : palette.contentMutedColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: YsSpace.md),
              AbsorbPointer(
                absorbing: _saving,
                child: Wrap(
                  spacing: YsSpace.sm,
                  runSpacing: YsSpace.sm,
                  children: [
                    for (final avatar in AgentAvatar.available)
                      _PortraitTile(
                        selected: agent.avatarId == avatar.id,
                        onPressed: () => _choose(agent, avatar),
                        semanticLabel: avatar.name,
                        child: YsAvatar(
                          AssetImage('assets/images/${avatar.assetPath}'),
                          size: 48,
                        ),
                      ),
                    if (hasGenerated)
                      _PortraitTile(
                        selected: agent.avatarId == AgentAvatar.customId,
                        onPressed: () => _choose(agent, AgentAvatar.custom),
                        semanticLabel: context.tr('Generated'),
                        child: AgentPortrait(
                          instanceId: widget.instanceId,
                          profile: agent.profile,
                          avatarId: AgentAvatar.customId,
                          size: 48,
                        ),
                      ),
                  ],
                ),
              ),
              if (_saving) ...[
                const SizedBox(height: YsSpace.sm),
                Row(
                  children: [
                    const YsSpinner(),
                    const SizedBox(width: YsSpace.sm),
                    Text(
                      context.tr('Saving portrait…'),
                      style: YsType.caption.flutter.copyWith(
                        color: palette.contentMutedColor,
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: YsSpace.sm),
                Text(
                  context.tr('Could not save the portrait.'),
                  style: YsType.body.flutter.copyWith(
                    color: palette.errorColor,
                  ),
                ),
                Text(
                  _error!,
                  style: YsType.caption.flutter.copyWith(
                    color: palette.contentMutedColor,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// One portrait in the default-agent picker.
final class _PortraitTile extends StatelessWidget {
  const _PortraitTile({
    required this.selected,
    required this.onPressed,
    required this.semanticLabel,
    required this.child,
  });

  final bool selected;
  final VoidCallback onPressed;
  final String semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return YsPressable(
      semanticLabel: selected ? '$semanticLabel, selected' : semanticLabel,
      onPressed: onPressed,
      builder: (context, state) => YsFocusRing(
        visible: state.focused,
        radius: YsRadius.navRow,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: state.hovered ? palette.neutralWashColor : null,
            border: Border.all(
              color: selected ? palette.primaryColor : palette.lineColor,
              width: selected ? ysHairline * 2 : ysHairline,
            ),
            borderRadius: BorderRadius.circular(YsRadius.navRow),
          ),
          child: Padding(
            padding: const EdgeInsets.all(YsSpace.xs),
            child: child,
          ),
        ),
      ),
    );
  }
}
