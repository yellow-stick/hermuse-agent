import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hermes_client/hermes_client.dart' hide PluginScanFinding;
import 'package:hermuse_host/hermuse_host.dart';
import 'package:hermuse_state/hermuse_state.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../host/linux_setup.dart';
import '../l10n/hermuse_localizations.dart';
import '../platform/local_host.dart';
import '../platform/open_url.dart';
import 'route.dart';

/// Gates [child] on the Hermuse plugin backend of [instance].
///
/// Missing plugin: the local (Hermuse-supervised) instance offers a one-tap
/// install of the bundled plugin; any other instance installs it through its
/// dashboard, and the server guide covers installing it by hand. When
/// the local install could not set up the agent's computer for lack of
/// Docker, a notice stays under [child] while the route is open; on Linux
/// it opens the setup assistant, which installs or starts Docker.
final class PluginGate extends ConsumerStatefulWidget {
  const PluginGate({
    required this.instance,
    required this.title,
    required this.child,
    super.key,
  });

  final HermesInstance instance;

  /// Route title while loading / when missing.
  final String title;
  final Widget child;

  @override
  ConsumerState<PluginGate> createState() => _PluginGateState();
}

final class _PluginGateState extends ConsumerState<PluginGate> {
  /// Computer step of the install run from this gate.
  ComputerSetup? _computer;

  @override
  Widget build(BuildContext context) {
    final instance = widget.instance;
    final title = widget.title;
    final status = ref.watch(pluginStatusProvider(instance.id));
    return switch (status) {
      AsyncData(value: PluginPresence.installed) => switch (_computer) {
        ComputerSetup.dockerMissing || ComputerSetup.dockerNotRunning => Column(
          children: [
            Expanded(child: widget.child),
            _DockerNotice(
              dockerMissing: _computer == ComputerSetup.dockerMissing,
              onSetUp: ref.watch(linuxSetupServicesProvider) == null
                  ? null
                  : () {
                      setState(() => _computer = null);
                      unawaited(
                        ref
                            .read(linuxSetupProvider.notifier)
                            .prepare(LinuxSetupGoal.computer),
                      );
                    },
            ),
          ],
        ),
        _ => widget.child,
      },
      AsyncData(value: PluginPresence.missing) => _PluginMissing(
        instance: instance,
        title: title,
        onInstalled: (setup) => setState(() => _computer = setup),
      ),
      // Out of reach, from the first failure: why, and the pulled plug
      // looping while a retry runs.
      AsyncValue(:final error?) => HermuseRoute(
        title: title,
        children: [
          HermuseRouteArt(YsArt.unreachable, busy: status.isLoading),
          HermuseRouteError(
            context.tr('Could not reach the Hermuse plugin: {error}', {
              'error': error,
            }),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: YsButton.neutral(
              label: context.tr('Check again'),
              onPressed: () =>
                  ref.invalidate(pluginStatusProvider(instance.id)),
            ),
          ),
        ],
      ),
      // Loading: the page's cards shimmer where its content will be.
      _ => HermuseRoute(
        title: title,
        children: [HermuseRouteSkeleton(label: context.tr('Loading…'))],
      ),
    };
  }
}

/// Non-blocking notice after an install whose computer step needs Docker:
/// the plugin works, the agent's browser stays hidden until Docker runs.
final class _DockerNotice extends StatelessWidget {
  const _DockerNotice({required this.dockerMissing, this.onSetUp});

  /// Docker is not installed (else installed but not running).
  final bool dockerMissing;

  /// Opens the setup assistant (Linux), which installs or starts Docker.
  final VoidCallback? onSetUp;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return ColoredBox(
      color: palette.canvasColor,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: YsLayout.threadMaxWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: YsLayout.threadGutter,
              vertical: 16,
            ),
            child: Row(
              children: [
                Expanded(
                  child: HermuseRouteSub(
                    dockerMissing
                        ? context.tr(
                            "Install Docker to let Hermuse show the agent's "
                            'browser.',
                          )
                        : context.tr(
                            "Start Docker to let Hermuse show the agent's "
                            'browser.',
                          ),
                  ),
                ),
                if (onSetUp case final setUp?) ...[
                  const SizedBox(width: 12),
                  YsButton.neutral(
                    label: context.tr('Set up Docker'),
                    onPressed: setUp,
                  ),
                ] else if (dockerMissing) ...[
                  const SizedBox(width: 12),
                  YsButton.neutral(
                    label: context.tr('Get Docker'),
                    onPressed: () => unawaited(
                      openExternalUrl(
                        'https://docs.docker.com/get-started/get-docker/',
                      ),
                    ),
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

final class _PluginMissing extends ConsumerStatefulWidget {
  const _PluginMissing({
    required this.instance,
    required this.title,
    required this.onInstalled,
  });

  final HermesInstance instance;
  final String title;

  /// The install succeeded; its computer step may need Docker.
  final ValueChanged<ComputerSetup> onInstalled;

  @override
  ConsumerState<_PluginMissing> createState() => _PluginMissingState();
}

final class _PluginMissingState extends ConsumerState<_PluginMissing> {
  var _busy = false;
  String? _error;
  List<PluginScanFinding> _findings = const [];

  /// How to restart the dashboard, which installed the plugin but must
  /// restart to serve it: the way that works on that server.
  ServerStep? _restart;

  /// Hermes' scan report while the install waits for the user's consent.
  String? _consent;

  Future<void> _install(LocalHermesHost host) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final install = await host.installPlugin(
        await ref.read(registryProvider.future),
      );
      // The backend restarted on a new port: reopen the connection and the
      // chats that held the old one.
      ref.invalidate(connectionProvider(widget.instance.id));
      ref.invalidate(chatSessionProvider);
      // With the setup assistant the backend sets the computer up itself:
      // it alone uses the Docker engine the assistant chose.
      final computer =
          install.computerSetup ?? (mounted ? await _setupComputer() : null);
      if (!mounted) return;
      if (computer != null) widget.onInstalled(computer);
      ref.invalidate(pluginStatusProvider(widget.instance.id));
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  /// The computer step through the restarted backend; never fails the
  /// install (the computer viewer retries).
  Future<ComputerSetup> _setupComputer() async {
    try {
      final rest = await ref.read(
        restClientProvider(widget.instance.id).future,
      );
      return switch ((await ComputerClient(rest).setup()).state) {
        ComputerState.dockerMissing => ComputerSetup.dockerMissing,
        ComputerState.daemonDown => ComputerSetup.dockerNotRunning,
        ComputerState.error || ComputerState.missing => ComputerSetup.failed,
        _ => ComputerSetup.ready,
      };
    } on HermesException {
      return ComputerSetup.failed;
    }
  }

  /// Installs through the remote dashboard (see [installHermusePlugin]);
  /// [force] once the user allowed a "caution" scan verdict.
  Future<void> _installRemote({bool force = false}) async {
    setState(() {
      _busy = true;
      _error = null;
      _findings = const [];
      _restart = null;
    });
    try {
      final rest = await ref.read(
        restClientProvider(widget.instance.id).future,
      );
      final result = await installHermusePlugin(rest, force: force);
      if (!mounted) return;
      setState(() => _consent = null);
      switch (result) {
        case PluginInstalled():
          ref.invalidate(pluginStatusProvider(widget.instance.id));
        case PluginNeedsConsent(:final detail):
          setState(() => _consent = detail);
        case PluginNeedsDashboardRestart():
          final restart = (await readDashboardHost(rest)).restartDashboard;
          if (mounted) setState(() => _restart = restart);
        case PluginInstallFailed(:final message, :final findings):
          setState(() {
            _error = message;
            _findings = findings;
          });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final host = ref.watch(localHostProvider);
    final local =
        host != null &&
        widget.instance.kind == InstanceKind.local &&
        host.supervisor != null;
    return HermuseRoute(
      title: widget.title,
      children: [
        // The plugin piece, looping while it installs.
        HermuseRouteArt(YsArt.plugin, busy: _busy),
        Text(
          context.tr('Enable the Hermuse plugin'),
          style: YsType.heading.flutter.copyWith(color: palette.contentColor),
        ),
        HermuseRouteSub(
          local
              ? context.tr(
                  'Feed, Ideas, Goals and Library live on your Hermes '
                  'instance. Hermuse can install the plugin on this computer.',
                )
              : context.tr(
                  'Feed, Ideas, Goals and Library live on your Hermes '
                  'instance. Hermuse can install the plugin on {name}.',
                  {'name': widget.instance.label},
                ),
        ),
        if (_consent case final consent?) ...[
          HermuseRouteSub(
            context.tr(
              'Hermuse needs permission to install Docker with sudo on this '
              'server (Hermes flags this for review).',
            ),
          ),
          Text(
            consent,
            style: YsType.caption.flutter.copyWith(
              color: palette.contentMutedColor,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: YsButton.primary(
              label: _busy
                  ? context.tr('Installing…')
                  : context.tr('Allow and install'),
              onPressed: _busy
                  ? null
                  : () => unawaited(_installRemote(force: true)),
            ),
          ),
        ] else
          Align(
            alignment: Alignment.centerLeft,
            child: YsButton.primary(
              label: _busy
                  ? context.tr('Installing…')
                  : local
                  ? context.tr('Install the plugin')
                  : context.tr('Install Hermuse on this Hermes'),
              onPressed: _busy
                  ? null
                  : () => unawaited(local ? _install(host) : _installRemote()),
            ),
          ),
        if (_restart case final restart?) ...[
          HermuseRouteSub(
            context.tr(
              'Restart the Hermes dashboard to finish installing Hermuse. '
              '{note}',
              {'note': restart.note},
            ),
          ),
          if (restart.command case final command?) HermuseCodeBlock(command),
        ],
        if (_error case final error?) HermuseRouteError(error),
        if (_findings.isNotEmpty)
          HermuseCodeBlock([for (final f in _findings) '$f'].join('\n')),
        if (!local) ...[
          HermuseRouteSub(
            context.tr(
              'To install it by hand on {name} instead, follow the server '
              'guide.',
              {'name': widget.instance.label},
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: YsButton.neutral(
              label: context.tr('Open the server guide'),
              onPressed: () =>
                  unawaited(openExternalUrl(hermusePluginByHandGuide)),
            ),
          ),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: YsButton.neutral(
            label: context.tr('Check again'),
            onPressed: () =>
                ref.invalidate(pluginStatusProvider(widget.instance.id)),
          ),
        ),
      ],
    );
  }
}
