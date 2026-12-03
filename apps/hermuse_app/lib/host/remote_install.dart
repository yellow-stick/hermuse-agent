import 'dart:async';

import 'package:flutter/material.dart' show SelectableText;
import 'package:flutter/widgets.dart';
import 'package:hermuse_host/hermuse_host.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../l10n/hermuse_localizations.dart';
import '../platform/plugin_bundle.dart';
import '../shell/screens.dart';
import 'linux_setup_gate.dart' show migrationNotice;
import 'setup_view.dart';

/// Desktop-only SSH setup and removal. Credentials live only in this attempt;
/// a verified dashboard account is handed to the regular secure sign-in flow.
final class RemoteInstallScreen extends StatefulWidget {
  const RemoteInstallScreen({
    required this.onDone,
    required this.onCancel,
    this.onDashboard,
    this.installer,
    this.uninstaller,
    this.remove = false,
    this.initialHost,
    this.bundle,
    super.key,
  });

  final ValueChanged<RemoteInstallOutcome> onDone;
  final VoidCallback onCancel;
  final VoidCallback? onDashboard;
  final RemoteInstaller? installer;
  final RemoteUninstaller? uninstaller;
  final bool remove;
  final String? initialHost;
  final AssetBundle? bundle;

  @override
  State<RemoteInstallScreen> createState() => _RemoteInstallScreenState();
}

enum _Phase {
  form,
  consent,
  loading,
  hostKey,
  migration,
  installing,
  failed,
  removalReview,
  removalFinished,

  /// Hermes answers on the server: its dashboard account is shown once
  /// before the regular sign-in flow saves it.
  installed,
}

final class _RemoteInstallScreenState extends State<RemoteInstallScreen> {
  late final _host = TextEditingController(text: widget.initialHost);
  final _port = TextEditingController(text: '22');
  final _username = TextEditingController(text: 'root');
  final _password = TextEditingController();
  late final _installer = widget.installer ?? RemoteInstaller();
  late final _uninstaller = widget.uninstaller ?? RemoteUninstaller();
  late bool _removing = widget.remove;
  StreamSubscription<RemoteUninstallProgress>? _uninstallSubscription;
  RemoteUninstallInventory? _inventory;
  RemoteUninstallOutcome? _removalOutcome;
  RemoteUninstallStep? _removalRunning;
  final _removalFinished = <RemoteUninstallStep>{};
  String? _inspectionPassword;
  var _inspecting = false;
  var _purging = false;
  StreamSubscription<RemoteInstallProgress>? _subscription;
  Future<void>? _stopping;
  Completer<bool>? _hostKeyDecision;
  RemoteHostKey? _hostKey;
  Completer<bool>? _migrationDecision;
  LegacyHermesMigration? _migration;
  _Phase _phase = _Phase.form;
  RemoteInstallStep? _running;
  final _finished = <RemoteInstallStep>{};
  final _previouslyCompleted = <RemoteInstallStep>{};
  final _log = <String>[];
  String? _error;
  var _attempt = 0;
  var _completed = false;

  /// The verified dashboard, shown on [_Phase.installed] until Continue.
  RemoteInstallOutcome? _outcome;
  var _retrying = false;
  var _checkingExisting = false;

  /// Whether to publish the web app on the server; null until answered.
  bool? _webApp;

  bool _current(int attempt) => mounted && attempt == _attempt && !_completed;

  /// Invalidate callbacks before closing the stream or resolving its prompt.
  void _stop() {
    _attempt++;
    final decision = _hostKeyDecision;
    _hostKeyDecision = null;
    if (decision != null && !decision.isCompleted) decision.complete(false);
    final migration = _migrationDecision;
    _migrationDecision = null;
    if (migration != null && !migration.isCompleted) migration.complete(false);
    _inspectionPassword = null;
    _inventory = null;
    _stopping = _removing ? _uninstaller.cancel() : _installer.cancel();
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    final uninstallSubscription = _uninstallSubscription;
    _uninstallSubscription = null;
    if (uninstallSubscription != null) {
      unawaited(uninstallSubscription.cancel());
    }
  }

  @override
  void dispose() {
    _stop();
    _password.clear();
    _outcome = null;
    _password.dispose();
    _host.dispose();
    _port.dispose();
    _username.dispose();
    super.dispose();
  }

  void _cancel() {
    _stop();
    _password.clear();
    setState(() => _phase = _Phase.form);
    widget.onCancel();
  }

  void _review() {
    final host = _host.text.trim();
    final port = int.tryParse(_port.text.trim());
    final error = host.isEmpty
        ? context.tr('Enter a host name or IP address.')
        : RegExp(r'[\s/@?#]').hasMatch(host)
        ? context.tr(
            'Enter only a host name or IP address, not a dashboard URL.',
          )
        : port == null || port < 1 || port > 65535
        ? context.tr('Enter an SSH port between 1 and 65535.')
        : _username.text.trim().isEmpty
        ? context.tr('Enter the SSH user name.')
        : !_removing && _webApp == null
        ? context.tr('Choose whether to publish the web app on this server.')
        : null;
    setState(() {
      _error = error;
      if (error == null) _phase = _Phase.consent;
    });
  }

  Future<void> _start() async {
    if (_phase != _Phase.consent) return;
    final localizations = HermuseLocalizations.of(context);
    final attempt = ++_attempt;
    final host = _host.text.trim();
    final port = int.parse(_port.text.trim());
    final username = _username.text.trim();
    final password = _password.text;
    _password.clear();
    setState(() {
      _phase = _removing ? _Phase.installing : _Phase.loading;
      _inspecting = _removing;
      _inventory = null;
      _removalOutcome = null;
      _removalRunning = null;
      _removalFinished.clear();
      _error = null;
      _running = null;
      _finished.clear();
      _previouslyCompleted.clear();
      _checkingExisting = false;
      _log.clear();
    });
    try {
      await _stopping;
      if (!_current(attempt)) return;
      if (_removing) {
        _inspectionPassword = password;
        final inventory = await _uninstaller.inspect(
          host: host,
          port: port,
          username: username,
          password: password,
          onHostKey: (key) => _verifyHostKey(key, attempt),
        );
        if (!_current(attempt)) return;
        setState(() {
          _inventory = inventory;
          _inspecting = false;
          _phase = _Phase.removalReview;
        });
        return;
      }
      final plugin = await loadPluginBundle(bundle: widget.bundle);
      if (!_current(attempt)) return;
      _subscription = _installer
          .run(
            host: host,
            port: port,
            username: username,
            password: password,
            pluginBundle: plugin,
            webApp: _webApp ?? false,
            onHostKey: (key) => _verifyHostKey(key, attempt),
            onMigration: (inventory) => _reviewMigration(inventory, attempt),
          )
          .listen(
            (event) => _progress(event, attempt),
            onError: (Object error, StackTrace stack) {
              if (!_current(attempt)) return;
              _fail(
                error is HostException
                    ? error.message
                    : localizations.tr(
                        'Remote setup could not finish. Check the server and '
                        'try again.',
                      ),
              );
            },
            onDone: () {
              if (!_current(attempt) || _phase == _Phase.failed) return;
              _fail(
                localizations.tr(
                  'Remote setup ended before the server was verified.',
                ),
              );
            },
            cancelOnError: true,
          );
    } on HostException catch (error) {
      if (_current(attempt)) _fail(error.message);
    } on Object {
      if (_current(attempt)) {
        _fail(
          _removing
              ? localizations.tr(
                  'Could not inspect the server. Check SSH access and try '
                  'again.',
                )
              : localizations.tr(
                  'Could not load the bundled installer assets. Reinstall '
                  'Hermuse and try again.',
                ),
        );
      }
    }
  }

  Future<bool> _verifyHostKey(RemoteHostKey key, int attempt) {
    if (!_current(attempt)) return Future.value(false);
    final decision = Completer<bool>();
    _hostKeyDecision = decision;
    setState(() {
      _hostKey = key;
      _phase = _Phase.hostKey;
    });
    return decision.future;
  }

  void _acceptHostKey() {
    final decision = _hostKeyDecision;
    if (decision == null || decision.isCompleted) return;
    _hostKeyDecision = null;
    setState(() {
      _hostKey = null;
      _phase = _Phase.installing;
    });
    decision.complete(true);
  }

  Future<bool> _reviewMigration(LegacyHermesMigration inventory, int attempt) {
    if (!_current(attempt)) return Future.value(false);
    final decision = Completer<bool>();
    _migrationDecision = decision;
    setState(() {
      _migration = inventory;
      _phase = _Phase.migration;
    });
    return decision.future;
  }

  Widget _migrationReview() => YsDialogCard(
    children: [
      YsDialogTitle(context.tr('Review legacy migration')),
      YsDialogBody(migrationNotice(context, _migration!).text),
      YsButton.primary(
        label: context.tr('Approve backed-up migration'),
        onPressed: () {
          final decision = _migrationDecision;
          if (decision == null || decision.isCompleted) return;
          _migrationDecision = null;
          setState(() => _phase = _Phase.installing);
          decision.complete(true);
        },
      ),
      YsButton.neutral(label: context.tr('Cancel'), onPressed: _cancel),
    ],
  );

  void _declineHostKey() {
    _fail(
      context.tr(
        'SSH host key declined. No SSH credentials were sent and no server '
        'changes were made.',
      ),
    );
  }

  void _progress(RemoteInstallProgress event, int attempt) {
    if (!_current(attempt)) return;
    switch (event) {
      case RemoteInstallStepStarted(:final step):
        setState(() {
          _running = step;
          _finished.remove(step);
          _previouslyCompleted.remove(step);
          _checkingExisting = false;
          // A queued connect event must not hide an unanswered trust prompt.
          if (_hostKeyDecision == null && _migrationDecision == null) {
            _phase = _Phase.installing;
          }
        });
      case RemoteInstallStepFinished(:final step, :final previouslyCompleted):
        setState(() {
          _finished.add(step);
          if (previouslyCompleted) _previouslyCompleted.add(step);
          if (_running == step) _running = null;
        });
      case RemoteInstallLog(:final line):
        setState(() {
          if (line == 'Checking existing server setup…') {
            _checkingExisting = true;
          } else if (line == 'Existing server setup checked.') {
            _checkingExisting = false;
          }
          _log.add(line);
          if (_log.length > 200) _log.removeRange(0, _log.length - 200);
        });
      case RemoteInstallCompleted(:final outcome):
        _completed = true;
        _password.clear();
        setState(() {
          _outcome = outcome;
          _phase = _Phase.installed;
        });
    }
  }

  void _remove({required bool purge}) {
    final inventory = _inventory;
    if (_phase != _Phase.removalReview ||
        inventory == null ||
        inventory.transactionActive) {
      return;
    }
    final localizations = HermuseLocalizations.of(context);
    final attempt = _attempt;
    final password = _inspectionPassword ?? '';
    _inspectionPassword = null;
    setState(() {
      _phase = _Phase.installing;
      _removalFinished.clear();
      _removalRunning = null;
      _purging = purge;
      _log.clear();
    });
    try {
      _uninstallSubscription = _uninstaller
          .run(
            host: _host.text.trim(),
            port: int.parse(_port.text.trim()),
            username: _username.text.trim(),
            password: password,
            inventory: inventory,
            purge: purge,
            onHostKey: (key) => _verifyHostKey(key, attempt),
          )
          .listen(
            (event) {
              if (!_current(attempt)) return;
              switch (event) {
                case RemoteUninstallStepStarted(:final step):
                  setState(() {
                    _removalRunning = step;
                    _removalFinished.remove(step);
                    if (_hostKeyDecision == null) _phase = _Phase.installing;
                  });
                case RemoteUninstallStepFinished(:final step):
                  setState(() {
                    _removalFinished.add(step);
                    if (_removalRunning == step) _removalRunning = null;
                  });
                case RemoteUninstallLog(:final line):
                  setState(() {
                    _log.add(line);
                    if (_log.length > 200) {
                      _log.removeRange(0, _log.length - 200);
                    }
                  });
                case RemoteUninstallCompleted(:final outcome):
                  _completed = true;
                  setState(() {
                    _removalOutcome = outcome;
                    _phase = _Phase.removalFinished;
                  });
              }
            },
            onError: (Object error, StackTrace stack) {
              if (_current(attempt)) {
                _fail(
                  error is HostException
                      ? error.message
                      : localizations.tr(
                          'Server removal could not finish. Inspect the '
                          'server again before retrying.',
                        ),
                );
              }
            },
            onDone: () {
              if (_current(attempt) && _phase != _Phase.failed) {
                _fail(
                  localizations.tr(
                    'Server removal ended before its result was verified.',
                  ),
                );
              }
            },
            cancelOnError: true,
          );
    } on HostException catch (error) {
      if (_current(attempt)) _fail(error.message);
    } on Object {
      if (_current(attempt)) {
        _fail(
          localizations.tr(
            'Server removal could not start. Inspect the server again before '
            'retrying.',
          ),
        );
      }
    }
  }

  void _switchOperation() {
    if (_phase != _Phase.form && _phase != _Phase.failed) return;
    // These screens have no active stream; retain any earlier cleanup future
    // so switching operations cannot start another SSH session too soon.
    _attempt++;
    _inspectionPassword = null;
    _password.clear();
    setState(() {
      _removing = !_removing;
      _phase = _Phase.form;
      _error = null;
      _retrying = false;
      _inventory = null;
    });
  }

  void _fail(String message) {
    _stop();
    setState(() {
      _phase = _Phase.failed;
      _hostKey = null;
      _error = message;
    });
  }

  void _retry() {
    _stop();
    _password.clear();
    setState(() {
      _completed = false;
      _phase = _Phase.form;
      _error = null;
      _retrying = true;
    });
  }

  @override
  Widget build(BuildContext context) => YsEntrance(
    child: switch (_phase) {
      _Phase.loading ||
      _Phase.installing ||
      _Phase.failed => _removing ? _removalProgressCard() : _progressCard(),
      _Phase.removalReview => _removalReview(),
      _Phase.removalFinished => _removalResult(),
      _Phase.form => _formSurface(_form()),
      _Phase.consent => _formSurface(_consent()),
      _Phase.hostKey => _formSurface(_fingerprint(_hostKey!)),
      _Phase.migration => _formSurface(_migrationReview()),
      _Phase.installed => _formSurface(_installed(_outcome!)),
    },
  );

  Widget _formSurface(Widget child) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(YsSpace.xl),
      child: child,
    ),
  );

  Widget _form() => YsDialogCard(
    narrow: true,
    children: [
      YsDialogHead(
        art: YsArt.remote,
        title: _removing
            ? context.tr('Uninstall from your server')
            : context.tr('Connect to a machine'),
        helper: context.tr(
          'Use root, or an administrator who already has passwordless sudo.',
        ),
        trailing: YsButton.icon(
          icon: YsIcon.close,
          onPressed: _cancel,
          semanticLabel: context.tr('Cancel'),
          tooltip: context.tr('Cancel'),
        ),
      ),
      if (_retrying)
        YsDialogBody(
          _removing
              ? context.tr(
                  'Inspect the server again before retrying removal. Use your '
                  'SSH key or re-enter your SSH password.',
                )
              : context.tr(
                  'Existing server setup will be checked again; only missing '
                  'or unhealthy parts are repaired. Use your SSH key or '
                  're-enter your SSH password.',
                ),
        ),
      if (!_removing)
        YsDialogBody(
          context.tr(
            'Connect over SSH to detect what is already installed. Healthy '
            'components are kept; only missing or unhealthy parts are set up.',
          ),
        ),
      if (_removing)
        YsDialogBody(
          context.tr(
            'First inspect a complete or partial installation. Nothing is '
            'removed until you review the findings and choose whether to keep '
            'or purge its data.',
          ),
        ),
      _field(
        context.tr('Host or IP address'),
        _host,
        icon: YsIcon.link,
        autofocus: true,
      ),
      _field(context.tr('SSH port'), _port, icon: YsIcon.link),
      _field(context.tr('SSH user'), _username, icon: YsIcon.user),
      _field(
        context.tr('SSH password (optional)'),
        _password,
        icon: YsIcon.lock,
        obscure: true,
      ),
      YsDialogBody(
        context.tr(
          'Leave blank if an SSH key is already set up for this machine.',
        ),
      ),
      YsDialogBody(
        context.tr(
          'Your SSH password is never saved. You will verify the server '
          'fingerprint before any SSH credentials are sent.',
        ),
      ),
      if (!_removing) ..._webAppChoice(),
      if (_error case final error?) YsDialogError(error),
      YsButton.primary(
        label: _removing
            ? context.tr('Review inspection')
            : context.tr('Review setup'),
        onPressed: _review,
      ),
      if (widget.onDashboard case final onDashboard? when !_removing)
        YsButton.neutral(
          label: context.tr('Connect with a dashboard URL'),
          onPressed: onDashboard,
        ),
      // The other operation, kept quiet: a connected server's row offers
      // its uninstall in "More actions".
      YsDialogLinks([
        (
          _removing
              ? context.tr('Connect instead')
              : context.tr('Uninstall Hermes from a server'),
          _switchOperation,
        ),
      ]),
    ],
  );

  Widget _field(
    String label,
    TextEditingController controller, {
    required YsIcon icon,
    bool obscure = false,
    bool autofocus = false,
  }) => YsField(
    label: label,
    child: YsInputBox(
      controller: controller,
      semanticLabel: label,
      icon: icon,
      obscure: obscure,
      autofocus: autofocus,
      onSubmitted: (_) => _review(),
    ),
  );

  List<Widget> _webAppChoice() => [
    YsField(
      label: context.tr('Publish the web app on this server?'),
      child: Row(
        children: [
          for (final (value, label) in [
            (true, context.tr('Yes')),
            (false, context.tr('No')),
          ]) ...[
            if (!value) const SizedBox(width: YsSpace.sm),
            Expanded(
              child: Semantics(
                inMutuallyExclusiveGroup: true,
                selected: _webApp == value,
                child: _webApp == value
                    ? YsButton.primary(
                        label: label,
                        icon: YsIcon.check,
                        onPressed: () => setState(() => _webApp = value),
                      )
                    : YsButton.neutral(
                        label: label,
                        onPressed: () => setState(() => _webApp = value),
                      ),
              ),
            ),
          ],
        ],
      ),
    ),
    YsDialogBody(
      context.tr(
        'Open Hermuse in any browser, on your phone or computer, at its own '
        'HTTPS sslip.io address. This adds a second address to the server and '
        'one more certificate.',
      ),
    ),
  ];

  /// Where the web app will answer: the server's sslip.io name when the
  /// typed host is its public IPv4 address, else the pattern.
  String get _webAppUrl {
    try {
      return 'https://${webAppDomain(sslipDomain(_host.text.trim()))}';
    } on RemoteInstallFailed {
      return 'https://app.hermuse.<server-ip-with-dashes>.sslip.io';
    }
  }

  Widget _consent() {
    final target = context.tr('Connect to {user}@{host} on SSH port {port}.', {
      'user': _username.text.trim(),
      'host': _host.text.trim(),
      'port': _port.text.trim(),
    });
    return _removing
        ? YsDialogCard(
            children: [
              YsDialogTitle(context.tr('Inspect before removing?')),
              YsDialogBody(target),
              YsDialogBody(
                context.tr(
                  'This inspection is read-only. After verifying the SSH '
                  'fingerprint, review what belongs to this installation '
                  'before choosing to uninstall. Unrelated server services '
                  'and packages are preserved.',
                ),
              ),
              YsButton.primary(
                label: context.tr('Agree and inspect'),
                onPressed: _start,
              ),
              YsButton.neutral(
                label: context.tr('Back'),
                onPressed: () => setState(() => _phase = _Phase.form),
              ),
              YsButton.neutral(label: context.tr('Cancel'), onPressed: _cancel),
            ],
          )
        : YsDialogCard(
            children: [
              YsDialogTitle(context.tr('Allow server setup?')),
              YsDialogBody(target),
              YsDialogBody(
                context.tr(
                  'First check what is already installed on this machine. '
                  'Keep healthy components and install or repair only what is '
                  'missing or unhealthy.',
                ),
              ),
              YsDialogBody(
                context.tr(
                  'For Ubuntu 24.04/26.04 or Debian 12/13 with systemd, x86-64 '
                  'or ARM64, at least 4 GiB RAM and 10 GiB free disk.',
                ),
              ),
              YsDialogBody(
                context.tr(
                  'Install Hermes under a dedicated hermes account, the '
                  'bundled Hermuse plugin and scheduled jobs, Docker and the '
                  'agent’s computer image. Docker group membership gives that '
                  'account root-equivalent control of this server.',
                ),
              ),
              YsDialogBody(
                context.tr(
                  'Install Caddy and publish the password-protected dashboard '
                  'over HTTPS at a public sslip.io address. Existing unrelated '
                  'Caddy configuration and firewall rules are preserved.',
                ),
              ),
              if (_webApp ?? false)
                YsDialogBody(
                  context.tr(
                    'Serve the Hermuse web app from a container at {url}, '
                    'behind the same Caddy.',
                    {'url': _webAppUrl},
                  ),
                ),
              YsDialogBody(
                context.tr(
                  'Allow SSH port {port} and TCP 80/443 through UFW. '
                  'A rollback is armed before firewall changes, then a fresh '
                  'SSH login checks access. You must also allow ports 80/443 '
                  'in your provider firewall.',
                  {'port': _port.text.trim()},
                ),
              ),
              YsDialogBody(
                context.tr(
                  'Only continue for a server you administer. Cancelling '
                  'closes SSH; packages and other changes already installed '
                  'are not removed.',
                ),
              ),
              YsButton.primary(
                label: context.tr('Agree and connect'),
                onPressed: _start,
              ),
              YsButton.neutral(
                label: context.tr('Back'),
                onPressed: () => setState(() => _phase = _Phase.form),
              ),
              YsButton.neutral(label: context.tr('Cancel'), onPressed: _cancel),
            ],
          );
  }

  Widget _fingerprint(RemoteHostKey key) {
    final palette = YsTheme.of(context);
    return YsDialogCard(
      children: [
        YsDialogTitle(context.tr('Verify the SSH host key')),
        YsDialogBody('${key.host}:${key.port} · ${key.type}'),
        SelectableText(
          key.fingerprint,
          textAlign: TextAlign.center,
          style: YsType.body.flutterMono.copyWith(color: palette.contentColor),
        ),
        YsDialogBody(
          context.tr(
            'Compare this SHA-256 fingerprint with the host key shown by your '
            'server console or administrator through a separate trusted '
            'channel. Accept only if it matches. No SSH credentials have been '
            'sent yet.',
          ),
        ),
        YsButton.primary(
          label: context.tr('Accept fingerprint'),
          onPressed: _acceptHostKey,
        ),
        YsButton.neutral(
          label: context.tr('Decline'),
          onPressed: _declineHostKey,
        ),
        YsButton.neutral(label: context.tr('Cancel'), onPressed: _cancel),
      ],
    );
  }

  Widget _removalReview() {
    final inventory = _inventory!;
    return SetupCard(
      title: context.tr('Review server removal'),
      status: context.tr('Server: {host}', {'host': _host.text.trim()}),
      notices: [
        SetupNotice(
          context.tr(
            'Uninstall stops and removes the inspected installation’s '
            'services, code and owned network configuration. Keep data to '
            'retain its settings, conversations and caches for later use.',
          ),
        ),
        SetupNotice(
          context.tr(
            'Purge also permanently deletes the inspected, installer-owned '
            'data, configuration and caches, including its dedicated account '
            'when safe. This cannot be undone. Shared packages, unrelated '
            'users and unrelated sites are preserved.',
          ),
          alert: true,
        ),
        SetupNotice(
          context.tr(
            'Saved instances and dashboard credentials in this app are not '
            'deleted by server removal.',
          ),
        ),
        if (inventory.resources.isEmpty)
          SetupNotice(context.tr('No installer-owned resources were found.')),
        if (inventory.transactionActive)
          SetupNotice(
            context.tr(
              'Another server setup or rollback is active. Wait for it to '
              'finish, then inspect again. No removal is allowed now.',
            ),
            alert: true,
          ),
      ],
      items: [
        for (final resource in inventory.resources)
          YsChecklistItem(
            id: resource,
            icon: YsIcon.package,
            title: resource.label,
            state: resource.removable
                ? YsStepState.pending
                : YsStepState.skipped,
            status: !resource.removable
                ? context.tr('Preserved')
                : resource.purgeOnly
                ? context.tr('Removed only with purge')
                : context.tr('Removed with either option'),
            notes: [YsChecklistNote(resource.reason)],
          ),
      ],
      actions: [
        if (!inventory.transactionActive) ...[
          YsButton.primary(
            label: context.tr('Uninstall and keep data'),
            onPressed: () => _remove(purge: false),
          ),
          YsButton.destructive(
            label: context.tr('Uninstall and purge data'),
            onPressed: () => _remove(purge: true),
          ),
        ],
        YsButton.neutral(label: context.tr('Inspect again'), onPressed: _retry),
        YsButton.neutral(label: context.tr('Cancel'), onPressed: _cancel),
      ],
    );
  }

  Widget _removalProgressCard() => SetupCard(
    title: _inspecting
        ? context.tr('Inspecting your server')
        : context.tr('Removing server installation'),
    status: _phase == _Phase.failed
        ? context.tr('Removal stopped')
        : _inspecting
        ? context.tr('Read-only inspection; no changes yet…')
        : _removalRunning == null
        ? context.tr('Preparing the next removal step…')
        : _removalRunning == RemoteUninstallStep.purge && !_purging
        ? context.tr('Keeping data, configuration and caches')
        : _removalStepDetails(context, _removalRunning!).$2,
    busy: _phase != _Phase.failed,
    notices: [
      if (_error case final error?) SetupNotice(error, alert: true),
      SetupNotice(
        _inspecting
            ? context.tr(
                'Nothing is removed until you confirm the inspected plan.',
              )
            : context.tr(
                'Cancelling closes SSH. Resources already removed are not '
                'restored. Inspect again before retrying.',
              ),
      ),
    ],
    log: _log,
    items: _inspecting
        ? [
            YsChecklistItem(
              id: RemoteUninstallStep.inspect,
              icon: YsIcon.check,
              title: context.tr('Read-only server inspection'),
              state: _phase == _Phase.failed
                  ? YsStepState.failed
                  : YsStepState.checking,
              status: _phase == _Phase.failed
                  ? context.tr('Stopped')
                  : context.tr('Inspecting…'),
            ),
          ]
        : [for (final step in RemoteUninstallStep.values) _removalStep(step)],
    actions: [
      if (_phase == _Phase.failed)
        YsButton.primary(label: context.tr('Try again'), onPressed: _retry),
      YsButton.neutral(label: context.tr('Cancel'), onPressed: _cancel),
    ],
  );

  YsChecklistItem _removalStep(RemoteUninstallStep step) {
    final (icon, title) = _removalStepDetails(context, step);
    final done = _removalFinished.contains(step);
    final active = step == _removalRunning;
    return YsChecklistItem(
      id: step,
      icon: icon,
      title: step == RemoteUninstallStep.purge && !_purging
          ? context.tr('Keep data, configuration and caches')
          : title,
      state: done
          ? YsStepState.done
          : active
          ? _phase == _Phase.failed
                ? YsStepState.failed
                : YsStepState.working
          : YsStepState.pending,
      status: done
          ? context.tr('Finished')
          : active
          ? _phase == _Phase.failed
                ? context.tr('Stopped')
                : context.tr('Working…')
          : context.tr('Waiting'),
    );
  }

  Widget _removalResult() {
    final outcome = _removalOutcome!;
    return SetupCard(
      title: outcome.complete
          ? outcome.purged
                ? context.tr('Server installation purged')
                : context.tr('Server installation removed')
          : context.tr('Some server resources were kept'),
      status: context.tr('Server: {host}', {'host': _host.text.trim()}),
      notices: [
        if (!outcome.complete)
          SetupNotice(
            context.tr(
              'Removal could not safely finish for every managed resource. '
              'Review what was preserved below before taking further action.',
            ),
            alert: true,
          ),
        if (outcome.removed.isEmpty)
          SetupNotice(
            context.tr('No removable installer-owned resources remained.'),
          ),
        for (final warning in outcome.warnings)
          SetupNotice(warning, alert: true),
        SetupNotice(
          context.tr(
            'Your saved instance and its dashboard credentials remain in this '
            'app. You can delete that saved connection separately from Hermes '
            'instances.',
          ),
        ),
      ],
      items: [
        for (final removed in outcome.removed)
          YsChecklistItem(
            id: removed,
            icon: YsIcon.check,
            title: removed,
            state: YsStepState.done,
            status: context.tr('Removed'),
          ),
        for (final resource in outcome.preserved)
          YsChecklistItem(
            id: resource,
            icon: YsIcon.package,
            title: resource.label,
            state: YsStepState.skipped,
            status: context.tr('Kept'),
            notes: [YsChecklistNote(resource.reason)],
          ),
      ],
      log: _log,
      actions: [
        if (!outcome.complete)
          YsButton.neutral(
            label: context.tr('Inspect remaining resources'),
            onPressed: _retry,
          ),
        YsButton.primary(label: context.tr('Done'), onPressed: _cancel),
      ],
    );
  }

  /// The generated dashboard account, shown once the server is verified:
  /// the user keeps it for other computers and the web app.
  Widget _installed(RemoteInstallOutcome outcome) => YsDialogCard(
    narrow: true,
    children: [
      YsDialogTitle(context.tr('Your Hermes is ready')),
      YsDialogBody(
        context.tr('Its dashboard is at {url}, protected by this account:', {
          'url': outcome.baseUrl,
        }),
      ),
      SignInBox(
        username: outcome.username,
        password: outcome.password,
        onPaper: true,
      ),
      YsDialogBody(
        context.tr(
          'Hermuse saves it securely on this computer when you continue, and '
          'you can find it again later in Hermes instances. You will need it '
          'to connect to this Hermes from another computer or from the web '
          'app.',
        ),
      ),
      YsButton.primary(
        label: context.tr('Continue'),
        onPressed: () => widget.onDone(outcome),
      ),
    ],
  );

  Widget _progressCard() => SetupCard(
    title: context.tr('Setting up your server'),
    status: _phase == _Phase.failed
        ? context.tr('Setup stopped')
        : _phase == _Phase.loading
        ? context.tr('Loading the bundled Hermuse plugin…')
        : _checkingExisting
        ? context.tr('Checking existing server setup…')
        : _running == null
        ? context.tr('Preparing the next step…')
        : _stepDetails(context, _running!).$2,
    busy: _phase != _Phase.failed,
    notices: [
      if (_error case final error?) SetupNotice(error, alert: true),
      SetupNotice(
        context.tr(
          'Cancelling closes SSH. Changes already installed remain on the '
          'server.',
        ),
      ),
    ],
    log: _log,
    items: [
      for (final step in RemoteInstallStep.values)
        if (step != RemoteInstallStep.web ||
            (_webApp ?? false) ||
            _running == step ||
            _finished.contains(step))
          _step(step),
    ],
    actions: [
      if (_phase == _Phase.failed)
        YsButton.primary(label: context.tr('Try again'), onPressed: _retry),
      if (_phase == _Phase.failed)
        YsButton.neutral(
          label: context.tr('Uninstall from server'),
          onPressed: _switchOperation,
        ),
      YsButton.neutral(label: context.tr('Cancel'), onPressed: _cancel),
    ],
  );

  YsChecklistItem _step(RemoteInstallStep step) {
    final (icon, title) = _stepDetails(context, step);
    final state = _finished.contains(step)
        ? _previouslyCompleted.contains(step)
              ? YsStepState.found
              : YsStepState.done
        : step == _running
        ? _phase == _Phase.failed
              ? YsStepState.failed
              : YsStepState.working
        : YsStepState.pending;
    return YsChecklistItem(
      id: step,
      icon: icon,
      title: title,
      state: state,
      status: _finished.contains(step)
          ? _previouslyCompleted.contains(step)
                ? context.tr('Already installed')
                : switch (step) {
                    RemoteInstallStep.connect => context.tr('Connected'),
                    RemoteInstallStep.preflight ||
                    RemoteInstallStep.verify => context.tr('Checked'),
                    RemoteInstallStep.firewall => context.tr('Set up now'),
                    _ => context.tr('Installed now'),
                  }
          : step == _running
          ? _phase == _Phase.failed
                ? context.tr('Stopped')
                : context.tr('Working…')
          : context.tr('Waiting'),
    );
  }
}

(YsIcon, String) _stepDetails(BuildContext context, RemoteInstallStep step) =>
    switch (step) {
      RemoteInstallStep.connect => (YsIcon.link, context.tr('SSH connection')),
      RemoteInstallStep.preflight => (
        YsIcon.check,
        context.tr('Server requirements'),
      ),
      RemoteInstallStep.firewall => (
        YsIcon.lock,
        context.tr('Guarded firewall setup'),
      ),
      RemoteInstallStep.hermesUser => (
        YsIcon.user,
        context.tr('Dedicated Hermes account'),
      ),
      RemoteInstallStep.hermes => (YsIcon.bot, 'Hermes Agent'),
      RemoteInstallStep.plugin => (
        YsIcon.puzzle,
        context.tr('Hermuse plugin and jobs'),
      ),
      RemoteInstallStep.computer => (
        YsIcon.monitor,
        context.tr('Docker and agent’s computer'),
      ),
      RemoteInstallStep.dashboard => (
        YsIcon.keyRound,
        context.tr('Dashboard account'),
      ),
      RemoteInstallStep.scheduler => (YsIcon.upcoming, context.tr('Scheduler')),
      RemoteInstallStep.web => (YsIcon.globe, context.tr('Web app')),
      RemoteInstallStep.https => (
        YsIcon.lock,
        context.tr('Caddy and public HTTPS'),
      ),
      RemoteInstallStep.verify => (
        YsIcon.check,
        context.tr('Final readiness checks'),
      ),
    };

(YsIcon, String) _removalStepDetails(
  BuildContext context,
  RemoteUninstallStep step,
) => switch (step) {
  RemoteUninstallStep.connect => (YsIcon.link, context.tr('SSH connection')),
  RemoteUninstallStep.inspect => (
    YsIcon.check,
    context.tr('Recheck removal plan'),
  ),
  RemoteUninstallStep.services => (
    YsIcon.bot,
    context.tr('Stop installer-owned services'),
  ),
  RemoteUninstallStep.runtime => (
    YsIcon.puzzle,
    context.tr('Remove installed runtime'),
  ),
  RemoteUninstallStep.network => (
    YsIcon.lock,
    context.tr('Restore owned network configuration'),
  ),
  RemoteUninstallStep.purge => (
    YsIcon.user,
    context.tr('Purge owned data and dedicated account'),
  ),
  RemoteUninstallStep.verify => (
    YsIcon.check,
    context.tr('Verify server removal'),
  ),
};
