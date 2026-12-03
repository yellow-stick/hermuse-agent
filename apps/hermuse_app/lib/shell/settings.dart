import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hermuse_state/hermuse_state.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../l10n/hermuse_localizations.dart';
import 'agent_avatar.dart' show avatarErrorText;
import 'default_agent_portrait_section.dart';

/// A part of Settings another surface can open directly.
enum SettingsSection { imageGeneration }

/// Opens Settings from anywhere under the shell (e.g. the agent editor's
/// "Open Settings" when no image service is set up).
final class SettingsLauncher extends InheritedWidget {
  const SettingsLauncher({required this.open, required super.child, super.key});

  final void Function([SettingsSection? section]) open;

  static void Function([SettingsSection? section])? maybeOf(
    BuildContext context,
  ) => context.dependOnInheritedWidgetOfExactType<SettingsLauncher>()?.open;

  @override
  bool updateShouldNotify(SettingsLauncher oldWidget) => open != oldWidget.open;
}

/// The same preferences menu on the rail and compact navigation.
final class SettingsMenu extends StatelessWidget {
  const SettingsMenu({
    required this.onSettings,
    required this.builder,
    this.onInstances,
    super.key,
  });

  final VoidCallback onSettings;
  final VoidCallback? onInstances;
  final Widget Function(BuildContext, YsMenuController) builder;

  @override
  Widget build(BuildContext context) => YsMenuAnchor(
    semanticLabel: context.tr('Settings menu'),
    items: [
      YsMenuItem(
        label: context.tr('Settings'),
        icon: YsIcon.menu,
        onSelected: onSettings,
      ),
      if (onInstances case final open?)
        YsMenuItem(
          label: context.tr('Instances'),
          icon: YsIcon.monitor,
          onSelected: open,
        ),
    ],
    builder: builder,
  );
}

/// Device appearance, the open agent's permissions, connectors, the
/// server's image generation and the upcoming Yellow Stick account.
final class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    required this.onClose,
    this.instanceId = '',
    this.profile = 'default',
    this.agentName = '',
    this.section,
    super.key,
  });

  final VoidCallback onClose;

  /// Hermes instance and profile of the open chat: its permissions show
  /// ('' when no agent is open).
  final String instanceId;
  final String profile;
  final String agentName;

  /// Scrolled into view on open.
  final SettingsSection? section;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

final class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _saving = false;
  bool _savingLanguage = false;
  bool _savingScheme = false;
  String? _saveError;
  String? _languageError;
  String? _schemeError;
  final _imageGeneration = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.section == SettingsSection.imageGeneration) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _imageGeneration.currentContext;
        if (target != null && target.mounted) {
          unawaited(Scrollable.ensureVisible(target));
        }
      });
    }
  }

  Future<void> _select(YsThemeMode mode) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref.read(appThemeProvider.notifier).setMode(mode);
    } catch (_) {
      if (mounted) {
        setState(
          () => _saveError = context.tr(
            'Appearance could not be saved. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _selectScheme(YsThemeScheme scheme) async {
    if (_savingScheme) return;
    setState(() {
      _savingScheme = true;
      _schemeError = null;
    });
    try {
      await ref.read(appThemeSchemeProvider.notifier).setScheme(scheme);
    } catch (_) {
      if (mounted) {
        setState(
          () => _schemeError = context.tr(
            'Appearance could not be saved. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingScheme = false);
    }
  }

  Future<void> _selectLanguage(AppLanguage language) async {
    if (_savingLanguage) return;
    setState(() {
      _savingLanguage = true;
      _languageError = null;
    });
    try {
      await ref.read(appLanguageProvider.notifier).setLanguage(language);
    } catch (_) {
      if (mounted) {
        setState(
          () => _languageError = context.tr(
            'Appearance could not be saved. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingLanguage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final preference = ref.watch(appThemeProvider);
    final mode = preference.value ?? YsThemeMode.dark;
    final language = ref.watch(appLanguageProvider);
    final schemePreference = ref.watch(appThemeSchemeProvider);
    final scheme = schemePreference.value ?? YsThemeScheme.yellow;
    final busy = _saving || preference.isLoading;
    return ColoredBox(
      color: palette.canvasColor,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(YsSpace.md),
              child: Align(
                alignment: Alignment.centerRight,
                child: YsButton.icon(
                  icon: YsIcon.close,
                  onPressed: widget.onClose,
                  semanticLabel: context.tr('Close settings'),
                  tooltip: context.tr('Close settings'),
                  autofocus: true,
                  size: 44,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  YsSpace.xl,
                  YsSpace.sm,
                  YsSpace.xl,
                  YsSpace.xxl,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: YsLayout.listWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.tr('Settings'),
                          style: YsType.display.flutter,
                        ),
                        const SizedBox(height: YsSpace.sm),
                        Text(
                          context.tr('Make Hermuse feel like home.'),
                          style: YsType.body.flutter.copyWith(
                            color: palette.contentMutedColor,
                          ),
                        ),
                        const SizedBox(height: YsSpace.xxl),
                        _SectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                context.tr('Appearance'),
                                style: YsType.title.flutter,
                              ),
                              const SizedBox(height: YsSpace.sm),
                              Text(
                                context.tr(
                                  'Choose how Hermuse looks on this device.',
                                ),
                                style: YsType.body.flutter.copyWith(
                                  color: palette.contentMutedColor,
                                ),
                              ),
                              const SizedBox(height: YsSpace.lg),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final cards = [
                                    for (final choice in YsThemeMode.values)
                                      _AppearanceChoice(
                                        mode: choice,
                                        selected: mode == choice,
                                        onPressed: busy || preference.hasError
                                            ? null
                                            : () => _select(choice),
                                      ),
                                  ];
                                  if (constraints.maxWidth <
                                      YsLayout.dialogNarrow) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (
                                          var i = 0;
                                          i < cards.length;
                                          i++
                                        ) ...[
                                          if (i > 0)
                                            const SizedBox(height: YsSpace.sm),
                                          cards[i],
                                        ],
                                      ],
                                    );
                                  }
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (
                                        var i = 0;
                                        i < cards.length;
                                        i++
                                      ) ...[
                                        if (i > 0)
                                          const SizedBox(width: YsSpace.sm),
                                        Expanded(child: cards[i]),
                                      ],
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: YsSpace.lg),
                              Text(
                                context.tr('Color scheme'),
                                style: YsType.label.flutter.copyWith(
                                  color: palette.contentColor,
                                ),
                              ),
                              const SizedBox(height: YsSpace.xs),
                              Text(
                                context.tr(
                                  'Choose an accent and surface palette.',
                                ),
                                style: YsType.caption.flutter.copyWith(
                                  color: palette.contentMutedColor,
                                ),
                              ),
                              const SizedBox(height: YsSpace.md),
                              Wrap(
                                spacing: YsSpace.sm,
                                runSpacing: YsSpace.sm,
                                children: [
                                  for (final choice in YsThemeScheme.values)
                                    _SchemeChoice(
                                      scheme: choice,
                                      label: _schemeLabel(context, choice),
                                      dark:
                                          mode == YsThemeMode.dark ||
                                          (mode == YsThemeMode.system &&
                                              MediaQuery.platformBrightnessOf(
                                                    context,
                                                  ) ==
                                                  Brightness.dark),
                                      selected: scheme == choice,
                                      onPressed:
                                          _savingScheme ||
                                              schemePreference.hasError
                                          ? null
                                          : () => _selectScheme(choice),
                                    ),
                                ],
                              ),
                              if (_savingScheme) ...[
                                const SizedBox(height: YsSpace.sm),
                                Text(
                                  context.tr('Saving…'),
                                  style: YsType.caption.flutter,
                                ),
                              ],
                              if (_schemeError != null ||
                                  schemePreference.hasError) ...[
                                const SizedBox(height: YsSpace.sm),
                                Text(
                                  _schemeError ??
                                      context.tr(
                                        'Appearance could not be loaded.',
                                      ),
                                  style: YsType.body.flutter.copyWith(
                                    color: palette.errorColor,
                                  ),
                                ),
                                if (schemePreference.hasError) ...[
                                  const SizedBox(height: YsSpace.xs),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: YsButton.neutral(
                                      label: context.tr('Try again'),
                                      onPressed: () => ref.invalidate(
                                        appThemeSchemeProvider,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                              const SizedBox(height: YsSpace.lg),
                              Text(
                                context.tr('Interface language'),
                                style: YsType.label.flutter.copyWith(
                                  color: palette.contentColor,
                                ),
                              ),
                              const SizedBox(height: YsSpace.xs),
                              Text(
                                context.tr(
                                  'Choose the language Hermuse uses on this device.',
                                ),
                                style: YsType.caption.flutter.copyWith(
                                  color: palette.contentMutedColor,
                                ),
                              ),
                              const SizedBox(height: YsSpace.md),
                              Wrap(
                                spacing: YsSpace.sm,
                                runSpacing: YsSpace.sm,
                                children: [
                                  for (final choice in AppLanguage.values)
                                    _LanguageChoice(
                                      label: _languageLabel(context, choice),
                                      selected:
                                          (language.value ??
                                              AppLanguage.system) ==
                                          choice,
                                      onPressed:
                                          _savingLanguage || language.hasError
                                          ? null
                                          : () => _selectLanguage(choice),
                                    ),
                                ],
                              ),
                              if (_savingLanguage) ...[
                                const SizedBox(height: YsSpace.sm),
                                Text(
                                  context.tr('Saving…'),
                                  style: YsType.caption.flutter,
                                ),
                              ],
                              if (_languageError != null ||
                                  language.hasError) ...[
                                const SizedBox(height: YsSpace.sm),
                                Text(
                                  _languageError ??
                                      context.tr(
                                        'Appearance could not be loaded.',
                                      ),
                                  style: YsType.body.flutter.copyWith(
                                    color: palette.errorColor,
                                  ),
                                ),
                                if (language.hasError) ...[
                                  const SizedBox(height: YsSpace.xs),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: YsButton.neutral(
                                      label: context.tr('Try again'),
                                      onPressed: () =>
                                          ref.invalidate(appLanguageProvider),
                                    ),
                                  ),
                                ],
                              ],
                              if (busy) ...[
                                const SizedBox(height: YsSpace.md),
                                Text(
                                  _saving
                                      ? context.tr('Saving appearance…')
                                      : context.tr('Loading appearance…'),
                                  style: YsType.caption.flutter,
                                ),
                              ],
                              if (_saveError != null ||
                                  preference.hasError) ...[
                                const SizedBox(height: YsSpace.md),
                                Text(
                                  _saveError ??
                                      context.tr(
                                        'Appearance could not be loaded.',
                                      ),
                                  style: YsType.body.flutter.copyWith(
                                    color: palette.errorColor,
                                  ),
                                ),
                                if (preference.hasError) ...[
                                  const SizedBox(height: YsSpace.sm),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: YsButton.neutral(
                                      label: context.tr('Try again'),
                                      onPressed: () =>
                                          ref.invalidate(appThemeProvider),
                                    ),
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),
                        if (widget.instanceId.isNotEmpty) ...[
                          const SizedBox(height: YsSpace.lg),
                          DefaultAgentPortraitSection(
                            instanceId: widget.instanceId,
                          ),
                        ],
                        if (widget.instanceId.isNotEmpty) ...[
                          const SizedBox(height: YsSpace.lg),
                          _PermissionsSection(
                            instanceId: widget.instanceId,
                            profile: widget.profile,
                            agentName: widget.agentName,
                          ),
                        ],
                        const SizedBox(height: YsSpace.lg),
                        const _ConnectorsSection(),
                        if (widget.instanceId.isNotEmpty) ...[
                          const SizedBox(height: YsSpace.lg),
                          _ImageGenerationSection(
                            key: _imageGeneration,
                            instanceId: widget.instanceId,
                          ),
                        ],
                        const SizedBox(height: YsSpace.lg),
                        _SectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: YsSpace.md,
                                runSpacing: YsSpace.sm,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    context.tr('Yellow Stick account'),
                                    style: YsType.title.flutter,
                                  ),
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: palette.primaryMutedColor,
                                      borderRadius: BorderRadius.circular(
                                        YsRadius.pill,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: YsSpace.md,
                                        vertical: YsSpace.sm,
                                      ),
                                      child: Text(
                                        context.tr('Work in progress'),
                                        style: YsType.caption.flutter.copyWith(
                                          color: palette.contentColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: YsSpace.lg),
                              YsIconWidget(
                                YsIcon.user,
                                size: 32,
                                color: palette.contentMutedColor,
                              ),
                              const SizedBox(height: YsSpace.md),
                              Text(
                                context.tr('A place for your account.'),
                                style: YsType.heading.flutter,
                              ),
                              const SizedBox(height: YsSpace.sm),
                              Text(
                                context.tr(
                                  'Yellow Stick sign-in is not available yet. You can keep using Hermuse and manage your instances without an account.',
                                ),
                                style: YsType.body.flutter.copyWith(
                                  color: palette.contentMutedColor,
                                ),
                              ),
                              const SizedBox(height: YsSpace.lg),
                              YsButton.primary(
                                label: context.tr('Sign in with Yellow Stick'),
                                icon: YsIcon.user,
                                onPressed: null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

final class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.paperColor,
        borderRadius: BorderRadius.circular(YsRadius.bubble),
        border: Border.all(color: palette.lineColor, width: ysHairline),
      ),
      child: Padding(padding: const EdgeInsets.all(YsSpace.lg), child: child),
    );
  }
}

/// What each approvals mode means, in one line.
String approvalsModeHelp(
  BuildContext context,
  ApprovalsMode mode,
) => switch (mode) {
  ApprovalsMode.smart => context.tr(
    'Your agent judges which commands are risky and asks you only for those.',
  ),
  ApprovalsMode.manual => context.tr(
    'Your agent asks before every command that could change or delete '
    'something.',
  ),
  ApprovalsMode.off => context.tr(
    'Your agent runs every command without asking. Use only on a server '
    'you can rebuild.',
  ),
};

/// Settings → Permissions: when the open agent asks before risky commands.
final class _PermissionsSection extends ConsumerStatefulWidget {
  const _PermissionsSection({
    required this.instanceId,
    required this.profile,
    required this.agentName,
  });

  final String instanceId;
  final String profile;
  final String agentName;

  @override
  ConsumerState<_PermissionsSection> createState() =>
      _PermissionsSectionState();
}

final class _PermissionsSectionState
    extends ConsumerState<_PermissionsSection> {
  ApprovalsMode? _saving;
  String? _error;

  Future<void> _select(ApprovalsMode mode) async {
    setState(() {
      _saving = mode;
      _error = null;
    });
    try {
      await ref
          .read(
            approvalsModeProvider(
              widget.instanceId,
              profile: widget.profile,
            ).notifier,
          )
          .set(mode);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = context.tr('Not saved: {error}', {'error': '$error'}),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final provider = approvalsModeProvider(
      widget.instanceId,
      profile: widget.profile,
    );
    final setting = ref.watch(provider);
    final current = setting.value;
    final muted = YsType.body.flutter.copyWith(
      color: palette.contentMutedColor,
    );
    final who = widget.agentName.isEmpty
        ? context.tr('your agent')
        : widget.agentName;
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('Permissions'), style: YsType.title.flutter),
          const SizedBox(height: YsSpace.sm),
          Text(
            context.tr('When {who} asks before running risky commands.', {
              'who': who,
            }),
            style: muted,
          ),
          const SizedBox(height: YsSpace.lg),
          if (current == null && setting.hasError) ...[
            Text(
              context.tr('Permissions could not be loaded: {error}', {
                'error': '${setting.error}',
              }),
              style: YsType.body.flutter.copyWith(color: palette.errorColor),
            ),
            const SizedBox(height: YsSpace.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: YsButton.neutral(
                label: context.tr('Try again'),
                onPressed: () => ref.invalidate(provider),
              ),
            ),
          ] else if (current == null)
            Text(
              context.tr('Loading permissions…'),
              style: YsType.caption.flutter,
            )
          else
            Semantics(
              label: context.tr('Approvals'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final mode in ApprovalsMode.values)
                    _RadioRow(
                      label: context.tr(mode.label),
                      help: approvalsModeHelp(context, mode),
                      selected: (_saving ?? current) == mode,
                      onPressed: _saving == null && mode != current
                          ? () => _select(mode)
                          : null,
                    ),
                ],
              ),
            ),
          if (_saving != null) ...[
            const SizedBox(height: YsSpace.sm),
            Text(context.tr('Saving…'), style: YsType.caption.flutter),
          ],
          if (_error case final error?) ...[
            const SizedBox(height: YsSpace.sm),
            Text(
              error,
              style: YsType.body.flutter.copyWith(color: palette.errorColor),
            ),
          ],
        ],
      ),
    );
  }
}

/// One choice of a radio group (or, with [checkbox], an on/off option):
/// ring, label and a line of help.
final class _RadioRow extends StatelessWidget {
  const _RadioRow({
    required this.label,
    required this.help,
    required this.selected,
    required this.onPressed,
    this.checkbox = false,
  });

  final String label;
  final String help;
  final bool selected;
  final VoidCallback? onPressed;

  /// Toggles on its own: a filled ring with a tick when on.
  final bool checkbox;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return YsPressable(
      onPressed: onPressed,
      // Inside the pressable: the radio state joins the button's own node.
      builder: (context, state) => Semantics(
        inMutuallyExclusiveGroup: !checkbox,
        checked: selected,
        child: YsFocusRing(
          visible: state.focused,
          radius: YsRadius.row,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: state.hovered && !selected
                  ? palette.neutralWashColor
                  : const Color(0x00000000),
              borderRadius: BorderRadius.circular(YsRadius.row),
            ),
            child: Padding(
              padding: const EdgeInsets.all(YsSpace.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: YsSpace.xxs),
                    child: Container(
                      width: YsLayout.inlineIcon,
                      height: YsLayout.inlineIcon,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: checkbox && selected
                            ? palette.primaryInkColor
                            : null,
                        border: Border.all(
                          color: selected
                              ? palette.primaryInkColor
                              : palette.contentSubtleColor,
                          width: ysHairline,
                        ),
                      ),
                      child: !selected
                          ? null
                          : checkbox
                          ? YsIconWidget(
                              YsIcon.check,
                              size: YsLayout.inlineIcon - YsSpace.xs,
                              color: palette.canvasColor,
                            )
                          : Container(
                              width: YsLayout.statusDot,
                              height: YsLayout.statusDot,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: palette.primaryInkColor,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: YsSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: YsType.heading.flutter),
                        const SizedBox(height: YsSpace.xxs),
                        Text(
                          help,
                          style: YsType.small.flutter.copyWith(
                            color: palette.contentMutedColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings → Connectors: none exist yet, and it says so.
final class _ConnectorsSection extends StatelessWidget {
  const _ConnectorsSection();

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('Connectors'), style: YsType.title.flutter),
          const SizedBox(height: YsSpace.lg),
          YsIconWidget(YsIcon.link, size: 32, color: palette.contentMutedColor),
          const SizedBox(height: YsSpace.md),
          Text(context.tr('No connectors yet'), style: YsType.heading.flutter),
          const SizedBox(height: YsSpace.sm),
          Text(
            context.tr(
              'Connectors will let your agent reach your other accounts, such '
              'as mail or calendars. None are available yet.',
            ),
            style: YsType.body.flutter.copyWith(
              color: palette.contentMutedColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Settings → Image generation: the server's ContentFlow service that
/// draws agent portraits, their animations and Feed illustrations.
final class _ImageGenerationSection extends ConsumerStatefulWidget {
  const _ImageGenerationSection({required this.instanceId, super.key});

  final String instanceId;

  @override
  ConsumerState<_ImageGenerationSection> createState() =>
      _ImageGenerationSectionState();
}

final class _ImageGenerationSectionState
    extends ConsumerState<_ImageGenerationSection> {
  final _endpoint = TextEditingController();
  final _token = TextEditingController();
  final _imageModel = TextEditingController();
  final _videoModel = TextEditingController();
  bool? _feedFallback;

  /// The fields hold the loaded config (filled once).
  bool _filled = false;
  String? _busy;
  String? _message;
  String? _error;
  bool _tested = false;

  /// Keeps the status alive once tested (Save refreshes it).
  ProviderSubscription<AsyncValue<MediaStatus>>? _status;

  @override
  void dispose() {
    _status?.close();
    _endpoint.dispose();
    _token.dispose();
    _imageModel.dispose();
    _videoModel.dispose();
    super.dispose();
  }

  void _fill(MediaConfig config) {
    _filled = true;
    _endpoint.text = config.endpoint;
    _imageModel.text = config.imageModel;
    _videoModel.text = config.videoModel;
    _feedFallback = config.feedFallback;
  }

  Future<void> _run(String action, Future<String?> Function() body) async {
    setState(() {
      _busy = action;
      _message = null;
      _error = null;
    });
    try {
      final message = await body();
      if (mounted) setState(() => _message = message);
    } on Object catch (error) {
      if (mounted) setState(() => _error = avatarErrorText(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _save({bool clearToken = false}) {
    final saved = context.tr('Saved.');
    return _run('save', () async {
      final token = _token.text.trim();
      await ref
          .read(mediaConfigProvider(widget.instanceId).notifier)
          .save(
            endpoint: _endpoint.text,
            token: clearToken ? '' : (token.isEmpty ? null : token),
            imageModel: _imageModel.text.trim(),
            videoModel: _videoModel.text.trim(),
            feedFallback: _feedFallback,
          );
      _token.clear();
      _tested = false;
      return saved;
    });
  }

  Future<void> _test() => _run('test', () async {
    final provider = mediaStatusProvider(widget.instanceId);
    if (_status == null) {
      // The first probe is the provider's own load.
      _status = ref.listenManual(provider, (_, _) {});
      await ref.read(provider.future);
    } else {
      await ref.read(provider.notifier).refresh();
    }
    _tested = true;
    return null;
  });

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final muted = YsType.body.flutter.copyWith(
      color: palette.contentMutedColor,
    );
    final errorStyle = YsType.body.flutter.copyWith(color: palette.errorColor);
    final provider = mediaConfigProvider(widget.instanceId);
    final setting = ref.watch(provider);
    final config = setting.value;
    if (config != null && !_filled) _fill(config);
    final status = _tested
        ? ref.watch(mediaStatusProvider(widget.instanceId)).value
        : null;
    final locked = config?.fromEnv ?? false;
    final busy = _busy != null;
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('Image generation'), style: YsType.title.flutter),
          const SizedBox(height: YsSpace.sm),
          Text(
            context.tr(
              'Uses a ContentFlow service you run to draw portraits, '
              'animations and Feed illustrations.',
            ),
            style: muted,
          ),
          const SizedBox(height: YsSpace.lg),
          if (config == null && setting.hasError) ...[
            Text(
              context.tr('Image generation could not be loaded: {error}', {
                'error': avatarErrorText(setting.error!),
              }),
              style: errorStyle,
            ),
            const SizedBox(height: YsSpace.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: YsButton.neutral(
                label: context.tr('Try again'),
                onPressed: () => ref.invalidate(provider),
              ),
            ),
          ] else if (config == null)
            Text(
              context.tr('Loading image generation…'),
              style: YsType.caption.flutter,
            )
          else ...[
            if (locked) ...[
              Text(
                context.tr(
                  "Set by the server's environment (HERMUSE_MEDIA_ENDPOINT); "
                  'edit it there.',
                ),
                style: muted,
              ),
              const SizedBox(height: YsSpace.md),
            ] else if (!config.configured) ...[
              Text(
                context.tr(
                  'Not set up: nothing is generated until you enter an '
                  'endpoint.',
                ),
                style: muted,
              ),
              const SizedBox(height: YsSpace.md),
            ],
            ExcludeFocus(
              excluding: locked || busy,
              child: AbsorbPointer(
                absorbing: locked || busy,
                child: Opacity(
                  opacity: locked ? 0.6 : 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      YsField(
                        label: context.tr('Endpoint'),
                        child: YsInputBox(
                          controller: _endpoint,
                          semanticLabel: context.tr('Endpoint'),
                          placeholder: 'https://contentflow.example.com',
                          url: true,
                        ),
                      ),
                      const SizedBox(height: YsSpace.md),
                      YsField(
                        label: context.tr('Token'),
                        child: YsInputBox(
                          controller: _token,
                          semanticLabel: context.tr('Token'),
                          placeholder: config.hasToken
                              ? context.tr('Leave empty to keep')
                              : context.tr(
                                  'Leave empty if the service has none',
                                ),
                          obscure: true,
                        ),
                      ),
                      if (config.hasToken) ...[
                        const SizedBox(height: YsSpace.xs),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.tr('Token saved'),
                                style: YsType.caption.flutter.copyWith(
                                  color: palette.contentMutedColor,
                                ),
                              ),
                            ),
                            YsButton.neutral(
                              label: context.tr('Remove token'),
                              onPressed: () =>
                                  unawaited(_save(clearToken: true)),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: YsSpace.md),
                      YsDisclosure(
                        label: context.tr('Advanced'),
                        openLabel: context.tr('Hide advanced'),
                        child: Padding(
                          padding: const EdgeInsets.only(top: YsSpace.sm),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              YsField(
                                label: context.tr('Image model'),
                                child: YsInputBox(
                                  controller: _imageModel,
                                  semanticLabel: context.tr('Image model'),
                                  placeholder: context.tr('Service default'),
                                ),
                              ),
                              const SizedBox(height: YsSpace.md),
                              YsField(
                                label: context.tr('Video model'),
                                child: YsInputBox(
                                  controller: _videoModel,
                                  semanticLabel: context.tr('Video model'),
                                  placeholder: context.tr('Service default'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: YsSpace.sm),
                      _RadioRow(
                        label: context.tr(
                          'Illustrate Feed posts that have no image',
                        ),
                        help: context.tr(
                          'A post whose source has no picture gets a '
                          'generated illustration.',
                        ),
                        selected: _feedFallback ?? config.feedFallback,
                        checkbox: true,
                        onPressed: () => setState(
                          () => _feedFallback =
                              !(_feedFallback ?? config.feedFallback),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: YsSpace.md),
            Wrap(
              spacing: YsSpace.sm,
              runSpacing: YsSpace.sm,
              children: [
                YsButton.primary(
                  label: _busy == 'save'
                      ? context.tr('Saving…')
                      : context.tr('Save'),
                  onPressed: busy || locked ? null : () => unawaited(_save()),
                ),
                YsButton.neutral(
                  label: _busy == 'test'
                      ? context.tr('Testing…')
                      : context.tr('Test'),
                  onPressed: busy || !config.configured
                      ? null
                      : () => unawaited(_test()),
                ),
              ],
            ),
            if (_error case final error?) ...[
              const SizedBox(height: YsSpace.sm),
              Text(error, style: errorStyle),
            ] else if (_message case final message?) ...[
              const SizedBox(height: YsSpace.sm),
              Text(message, style: muted),
            ] else if (status != null && _busy == null) ...[
              const SizedBox(height: YsSpace.sm),
              Text(
                status.reachable
                    ? switch (status.credits) {
                        final credits? when credits == 1 => context.tr(
                          'Reachable · 1 credit',
                        ),
                        final credits? => context.tr(
                          'Reachable · {credits} credits',
                          {'credits': '$credits'},
                        ),
                        null => context.tr('Reachable'),
                      }
                    : context.tr('Not reachable: {error}', {
                        'error': status.error ?? context.tr('no answer'),
                      }),
                style: status.reachable
                    ? YsType.body.flutter.copyWith(color: palette.successColor)
                    : errorStyle,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

final class _AppearanceChoice extends StatelessWidget {
  const _AppearanceChoice({
    required this.mode,
    required this.selected,
    required this.onPressed,
  });

  final YsThemeMode mode;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final label = switch (mode) {
      YsThemeMode.system => context.tr('System'),
      YsThemeMode.light => context.tr('Light'),
      YsThemeMode.dark => context.tr('Dark'),
    };
    final description = mode == YsThemeMode.system
        ? context.tr('Follow your device')
        : mode == YsThemeMode.light
        ? context.tr('A brighter canvas')
        : context.tr('A softer glow');
    return Semantics(
      selected: selected,
      child: YsPressable(
        onPressed: onPressed,
        semanticLabel: context.tr('{label} appearance', {'label': label}),
        builder: (context, state) => YsFocusRing(
          visible: state.focused,
          radius: YsRadius.row,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected || state.hovered
                  ? palette.neutralAmbientColor
                  : palette.canvasColor,
              borderRadius: BorderRadius.circular(YsRadius.row),
              border: Border.all(
                color: selected ? palette.primaryColor : palette.lineColor,
                width: ysHairline,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(YsSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(YsRadius.option),
                      child: SizedBox(
                        height: 64,
                        child: Row(
                          children: [
                            if (mode != YsThemeMode.dark)
                              const Expanded(
                                child: _ThemePreview(mode: YsThemeMode.light),
                              ),
                            if (mode != YsThemeMode.light)
                              const Expanded(
                                child: _ThemePreview(mode: YsThemeMode.dark),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: YsSpace.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(label, style: YsType.heading.flutter),
                      ),
                      if (selected)
                        YsIconWidget(
                          YsIcon.check,
                          size: 18,
                          color: palette.contentColor,
                        ),
                    ],
                  ),
                  const SizedBox(height: YsSpace.sm),
                  Text(
                    description,
                    style: YsType.caption.flutter.copyWith(
                      color: palette.contentMutedColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A miniature shell uses the real palettes, including both for System.
final class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.mode});

  final YsThemeMode mode;

  @override
  Widget build(BuildContext context) {
    final palette = resolveTheme(mode, platformDark: false);
    return ColoredBox(
      color: palette.canvasColor,
      child: Row(
        children: [
          ColoredBox(
            color: palette.paperColor,
            child: SizedBox(
              width: 18,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.primaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 6),
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(YsSpace.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.neutralAmbientColor,
                        borderRadius: BorderRadius.circular(YsRadius.option),
                      ),
                      child: const SizedBox(width: 32, height: 12),
                    ),
                  ),
                  const SizedBox(height: YsSpace.sm),
                  ColoredBox(
                    color: palette.contentMutedColor,
                    child: const SizedBox(height: 3),
                  ),
                  const SizedBox(height: YsSpace.xs),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.7,
                    child: ColoredBox(
                      color: palette.contentMutedColor,
                      child: const SizedBox(height: 3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _languageLabel(BuildContext context, AppLanguage language) =>
    switch (language) {
      AppLanguage.system => context.tr('Follow your device'),
      AppLanguage.english => 'English',
      AppLanguage.chineseSimplified => '简体中文',
    };

/// One interface-language choice in Settings → Appearance.
final class _LanguageChoice extends StatelessWidget {
  const _LanguageChoice({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Semantics(
      selected: selected,
      child: YsPressable(
        onPressed: onPressed,
        semanticLabel: label,
        builder: (context, state) => YsFocusRing(
          visible: state.focused,
          radius: YsRadius.pill,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: YsMotion.fast),
            padding: const EdgeInsets.symmetric(
              horizontal: YsSpace.md,
              vertical: YsSpace.sm,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? palette.primaryMutedColor
                  : state.hovered
                  ? palette.neutralWashColor
                  : palette.canvasColor,
              borderRadius: BorderRadius.circular(YsRadius.pill),
              border: Border.all(
                color: selected ? palette.primaryColor : palette.lineColor,
                width: ysHairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: YsType.body.flutter.copyWith(
                    color: palette.contentColor,
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: YsSpace.xs),
                  YsIconWidget(
                    YsIcon.check,
                    size: 16,
                    color: palette.contentColor,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _schemeLabel(BuildContext context, YsThemeScheme scheme) =>
    switch (scheme) {
      YsThemeScheme.yellow => context.tr('Yellow Stick'),
      YsThemeScheme.ocean => context.tr('Ocean'),
      YsThemeScheme.forest => context.tr('Forest'),
      YsThemeScheme.plum => context.tr('Plum'),
      YsThemeScheme.rose => context.tr('Rose'),
    };

/// One full colour-scheme swatch in Settings → Appearance.
final class _SchemeChoice extends StatelessWidget {
  const _SchemeChoice({
    required this.scheme,
    required this.label,
    required this.dark,
    required this.selected,
    required this.onPressed,
  });

  final YsThemeScheme scheme;
  final String label;

  /// Which variant the mini preview uses: the active light/dark choice.
  final bool dark;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final preview = paletteFor(scheme, dark: dark);
    return Semantics(
      selected: selected,
      child: YsPressable(
        onPressed: onPressed,
        semanticLabel: label,
        builder: (context, state) => YsFocusRing(
          visible: state.focused,
          radius: YsRadius.row,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: YsMotion.fast),
            width: 124,
            padding: const EdgeInsets.all(YsSpace.sm),
            decoration: BoxDecoration(
              color: selected
                  ? palette.neutralAmbientColor
                  : state.hovered
                  ? palette.neutralWashColor
                  : palette.canvasColor,
              borderRadius: BorderRadius.circular(YsRadius.row),
              border: Border.all(
                color: selected ? palette.primaryColor : palette.lineColor,
                width: ysHairline,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(YsRadius.option),
                    child: SizedBox(
                      height: 44,
                      child: ColoredBox(
                        color: Color(preview.canvas.value),
                        child: Stack(
                          children: [
                            Positioned(
                              left: 10,
                              top: 10,
                              bottom: 10,
                              width: 26,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(preview.paper.value),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: Color(preview.line.value),
                                    width: ysHairline,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 10,
                              top: 10,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(preview.primary.value),
                                  shape: BoxShape.circle,
                                ),
                                child: const SizedBox.square(dimension: 14),
                              ),
                            ),
                            Positioned(
                              left: 44,
                              right: 28,
                              top: 16,
                              child: ColoredBox(
                                color: Color(preview.contentMuted.value),
                                child: const SizedBox(height: 4),
                              ),
                            ),
                            Positioned(
                              left: 44,
                              right: 40,
                              top: 26,
                              child: ColoredBox(
                                color: Color(preview.contentSubtle.value),
                                child: const SizedBox(height: 4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: YsSpace.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: YsType.caption.flutter.copyWith(
                          color: palette.contentColor,
                        ),
                      ),
                    ),
                    if (selected)
                      YsIconWidget(
                        YsIcon.check,
                        size: 14,
                        color: palette.contentColor,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
