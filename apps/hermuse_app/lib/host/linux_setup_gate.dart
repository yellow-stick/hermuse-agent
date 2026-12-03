import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hermuse_host/hermuse_host.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../l10n/hermuse_localizations.dart';
import '../shell/instances.dart';
import 'linux_setup.dart';
import 'setup_view.dart';

final class LinuxSetupGate extends ConsumerWidget {
  const LinuxSetupGate({required this.canLeave, super.key});
  final bool canLeave;
  @override
  Widget build(BuildContext context, WidgetRef ref) => LinuxSetupView(
    setup: ref.watch(linuxSetupProvider),
    controller: ref.read(linuxSetupProvider.notifier),
    canLeave: canLeave,
  );
}

final class LinuxSetupView extends StatelessWidget {
  const LinuxSetupView({
    required this.setup,
    required this.controller,
    required this.canLeave,
    super.key,
  });
  final LinuxSetupState setup;
  final LinuxSetupController controller;
  final bool canLeave;

  @override
  Widget build(BuildContext context) {
    final phase = setup.phase;
    if (phase is SetupDashboardLogin) {
      return AddInstanceScreen(
        localSystem: true,
        initialUrl: 'http://127.0.0.1:9119',
        autoProbe: true,
        onDone: controller.dashboardLoginCompleted,
        onCancel: controller.cancel,
      );
    }
    final review = phase is SetupReview ? phase : null;
    final dashboardLogin = setup.purpose == LinuxSetupPurpose.dashboardLogin;
    // The existing service's scheduler unit is missing, stopped or stale.
    final schedulerBroken = review?.inspection.schedulerReady == false;
    final connecting =
        setup.purpose == LinuxSetupPurpose.connect || dashboardLogin;
    final migration = review?.inspection.canonicalPresent == false
        ? review?.inspection.legacy
        : null;
    return SetupCard(
      title: connecting
          ? context.tr('Connect to the existing service')
          : migration != null
          ? context.tr('Review legacy migration')
          : context.tr('Set up this computer'),
      status: switch (phase) {
        SetupWorking(:final message) => context.tr(message),
        SetupReview() =>
          connecting
              ? context.tr('Authorize private desktop access')
              : context.tr('One private, system-managed installation'),
        SetupKeyringReview() => context.tr(
          'The desktop keyring needs attention',
        ),
        SetupFailed() => context.tr('Setup did not finish'),
        SetupStopped() => context.tr('Setup stopped'),
        SetupFinished() =>
          connecting
              ? context.tr('Desktop access is ready')
              : context.tr('This computer is ready'),
        _ =>
          connecting
              ? context.tr('Preparing desktop access')
              : context.tr('Preparing the service'),
      },
      busy: setup.busy,
      notices: [
        if (dashboardLogin)
          SetupNotice(
            context.tr(
              'Desktop access uses the existing dashboard login. '
              'No administrator authorization, service restart, plugin '
              'adoption or installation was performed. Existing public '
              'access, password settings and legacy data are unchanged.',
            ),
          )
        else if (connecting)
          SetupNotice(
            context.tr(
              'Authorize access to the existing system service at '
              'http://127.0.0.1:9119. If a private desktop credential is '
              'missing, authorization prepares it and may restart the '
              'dashboard once. This does not reinstall or adopt the plugin, '
              'check or repair the runtime or computer, or change public '
              'access or password settings. Closing the app does not stop '
              'the service.',
            ),
          )
        else
          SetupNotice(
            context.tr(
              'Hermes runs as the dedicated hermes account in '
              '/home/hermes/.hermes. The desktop connects privately at '
              'http://127.0.0.1:9119. No firewall, Caddy, public IP or web '
              'publication is configured. Closing the app does not stop the '
              'service.',
            ),
          ),
        if (migration != null) migrationNotice(context, migration),
        if (review?.inspection.canonicalPresent == true &&
            (review!.inspection.legacyPresent ||
                review.inspection.legacy != null))
          SetupNotice(
            context.tr(
              'Legacy per-user data was also found. Reusing the canonical '
              'service leaves that data untouched; no migration or merge '
              'will run.',
            ),
          ),
        if (phase case SetupKeyringReview(:final message, :final plan)) ...[
          SetupNotice(context.tr(message), alert: true),
          if (plan != null)
            for (final blocker in plan.blockers)
              SetupNotice(blocker.explanation, alert: true),
        ],
        if (phase case SetupFailed(:final message))
          SetupNotice(context.tr(message), alert: true),
        if (setup.busy)
          SetupNotice(
            connecting
                ? context.tr(
                    'Cancelling stops before the next safe stage. Desktop '
                    'access already prepared remains available for retry.',
                  )
                : context.tr(
                    'Cancelling stops before the next safe stage. Changes '
                    'already installed remain available for retry.',
                  ),
          ),
      ],
      log: setup.log,
      items: [
        YsChecklistItem(
          id: 'keyring',
          icon: YsIcon.keyRound,
          title: context.tr('Desktop keyring'),
          state: setup.keystoreVerified
              ? YsStepState.found
              : YsStepState.pending,
          status: setup.keystoreVerified
              ? context.tr('Verified')
              : context.tr('Required for saved credentials'),
        ),
        if (schedulerBroken)
          YsChecklistItem(
            id: 'scheduler-repair',
            icon: YsIcon.upcoming,
            title: context.tr('Scheduler — needs repair'),
            state: YsStepState.failed,
            status: context.tr(
              'Scheduled jobs, reminders and the heartbeat do not run',
            ),
          ),
        if (setup.goal == LinuxSetupGoal.local ||
            setup.goal == LinuxSetupGoal.computer)
          for (final step
              in dashboardLogin
                  ? const [RemoteInstallStep.verify]
                  : connecting
                  ? const [
                      RemoteInstallStep.connect,
                      RemoteInstallStep.dashboard,
                      RemoteInstallStep.verify,
                    ]
                  : const [
                      RemoteInstallStep.preflight,
                      RemoteInstallStep.hermesUser,
                      RemoteInstallStep.hermes,
                      RemoteInstallStep.plugin,
                      RemoteInstallStep.computer,
                      RemoteInstallStep.dashboard,
                      RemoteInstallStep.scheduler,
                      RemoteInstallStep.verify,
                    ])
            YsChecklistItem(
              id: step,
              icon: YsIcon.check,
              title: switch (step) {
                RemoteInstallStep.connect => context.tr(
                  'Existing service identity',
                ),
                RemoteInstallStep.preflight => context.tr(
                  'System requirements',
                ),
                RemoteInstallStep.hermesUser => context.tr(
                  'Dedicated Hermes account',
                ),
                RemoteInstallStep.hermes => context.tr('Pinned Hermes Agent'),
                RemoteInstallStep.plugin => context.tr(
                  'Hermuse plugin and jobs',
                ),
                RemoteInstallStep.computer => context.tr(
                  'Docker and agent’s computer',
                ),
                RemoteInstallStep.dashboard =>
                  connecting
                      ? context.tr('Private desktop credential')
                      : context.tr('Private dashboard service'),
                RemoteInstallStep.scheduler => context.tr('Scheduler'),
                _ =>
                  connecting
                      ? context.tr('Authenticated desktop access')
                      : context.tr('Final readiness checks'),
              },
              state: setup.completed.contains(step)
                  ? YsStepState.done
                  : setup.running == step
                  ? (phase is SetupFailed
                        ? YsStepState.failed
                        : YsStepState.working)
                  : YsStepState.pending,
              status: setup.completed.contains(step)
                  ? context.tr('Ready')
                  : setup.running == step
                  ? (phase is SetupFailed
                        ? context.tr('Failed')
                        : context.tr('Working…'))
                  : context.tr('Waiting'),
            ),
      ],
      actions: [
        if (review != null && schedulerBroken)
          YsButton.primary(
            label: context.tr('Repair scheduler'),
            onPressed: () => controller.repairScheduler(),
          ),
        if (review != null && schedulerBroken && dashboardLogin)
          YsButton.neutral(
            label: context.tr('Sign in without repair'),
            onPressed: controller.skipSchedulerRepair,
          )
        else if (review != null)
          YsButton.primary(
            label: migration != null
                ? context.tr('Approve backed-up migration')
                : connecting
                ? context.tr('Authorize service access')
                : review.inspection.canonicalPresent
                ? context.tr('Authorize computer setup')
                : context.tr('Install private service'),
            onPressed: () => controller.authorize(),
          ),
        if (phase is SetupKeyringReview &&
            phase.plan != null &&
            phase.plan!.steps.isNotEmpty &&
            phase.plan!.blockers.isEmpty)
          YsButton.primary(
            label: context.tr('Prepare keyring'),
            onPressed: () => controller.authorize(),
          ),
        if (phase is SetupFailed ||
            phase is SetupStopped ||
            phase is SetupKeyringReview)
          YsButton.neutral(
            label: context.tr('Check again'),
            onPressed: () => controller.checkAgain(),
          ),
        if (phase is SetupFinished)
          YsButton.primary(
            label: context.tr('Continue'),
            onPressed: controller.acknowledge,
          )
        else if (canLeave || setup.busy)
          YsButton.neutral(
            label: setup.stopping
                ? context.tr('Stopping…')
                : context.tr('Cancel'),
            onPressed: setup.stopping ? null : controller.cancel,
          ),
      ],
    );
  }
}

/// Shared informed review for local and SSH legacy migration.
SetupNotice migrationNotice(
  BuildContext context,
  LegacyHermesMigration migration,
) => SetupNotice(
  context.tr(
    'Source: {source}\n'
    'Destination: /home/hermes/.hermes\n'
    'Backup: {backup}\n'
    '{summary}\n'
    'The backup is verified before migration and the original is retained. '
    'Existing canonical data is never merged or overwritten. Unowned '
    'running processes must be stopped by their owner before retrying. '
    'Cancel leaves your data untouched.',
    {
      'source': migration.sourceHome,
      'backup':
          '/var/lib/hermuse-provision/migration-${migration.revision}/backup',
      'summary': migration.summary,
    },
  ),
  alert: true,
);
