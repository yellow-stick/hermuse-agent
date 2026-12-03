import 'package:flutter/material.dart' show SelectableText;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hermes_client/hermes_client.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../l10n/hermuse_localizations.dart';
import 'mascot.dart';

/// Shared dialog card: paper surface, r22 bubble radius, 32/28 padding,
/// 16 gaps — the same spec as the web `.hermuse-card`.
final class YsDialogCard extends StatelessWidget {
  const YsDialogCard({required this.children, this.narrow = false, super.key});

  final List<Widget> children;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: narrow ? YsLayout.dialogNarrow : YsLayout.dialogWidth,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.paperColor,
            borderRadius: BorderRadius.circular(YsRadius.bubble),
            boxShadow: palette.raisedShadows,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: 16),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Card illustration of a full-page status: [art], hero-sized, draws in
/// when the card shows, plays again under the pointer and loops while
/// [busy] (work under way). Web parity: `HermuseCardArt`.
final class YsDialogArt extends StatelessWidget {
  const YsDialogArt(this.art, {this.busy = false, super.key});

  final YsArt art;
  final bool busy;

  @override
  Widget build(BuildContext context) => Center(
    child: YsHover(
      builder: (context, hovered) =>
          YsArtView.hero(art, active: hovered, busy: busy),
    ),
  );
}

/// Head of a dialog or list page: its drawing beside the [title] and a
/// muted [helper] line, then [trailing] (its close button). The drawing
/// plays again under the pointer and loops while [busy]. Web parity:
/// `HermuseDialogHead`.
final class YsDialogHead extends StatelessWidget {
  const YsDialogHead({
    required this.art,
    required this.title,
    required this.helper,
    required this.trailing,
    this.busy = false,
    super.key,
  });

  final YsArt art;
  final String title;
  final String helper;
  final Widget trailing;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        YsHover(
          builder: (context, hovered) => YsArtView(
            art,
            size: YsLayout.artHeader,
            active: hovered,
            busy: busy,
          ),
        ),
        const SizedBox(width: YsSpace.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: YsType.title.flutter.copyWith(
                    color: palette.contentColor,
                  ),
                ),
              ),
              const SizedBox(height: YsSpace.xs),
              Text(
                helper,
                style: YsType.small.flutter.copyWith(
                  color: palette.contentMutedColor,
                ),
              ),
            ],
          ),
        ),
        trailing,
      ],
    );
  }
}

/// What a check says: an empty box while it runs, ticked with sparks the
/// moment it succeeds ([done]). Web parity: `HermuseCheckLine`.
final class YsDialogCheck extends StatelessWidget {
  const YsDialogCheck({required this.text, required this.done, super.key});

  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          YsDoneBox(done: done),
          const SizedBox(width: YsSpace.sm + YsSpace.xxs),
          Expanded(
            child: Text(
              text,
              style: YsType.small.flutter.copyWith(
                color: done ? palette.successColor : palette.contentMutedColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A failure, on a faint error wash. Web parity: `HermuseErrorNotice`.
final class YsDialogError extends StatelessWidget {
  const YsDialogError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.errorWashColor,
          borderRadius: BorderRadius.circular(YsRadius.row),
        ),
        child: Padding(
          padding: const EdgeInsets.all(YsSpace.md),
          child: Text(
            text,
            style: YsType.small.flutter.copyWith(color: palette.errorColor),
          ),
        ),
      ),
    );
  }
}

/// A shell command to run on a server, selectable in a monospace box, with
/// a Copy button. On a paper card ([onPaper]) the box takes the canvas
/// colour, elsewhere the paper one.
final class CommandBox extends StatefulWidget {
  const CommandBox(this.command, {this.onPaper = false, super.key});

  final String command;
  final bool onPaper;

  @override
  State<CommandBox> createState() => _CommandBoxState();
}

final class _CommandBoxState extends State<CommandBox> {
  var _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.command));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.onPaper ? palette.canvasColor : palette.paperColor,
        borderRadius: BorderRadius.circular(YsRadius.row),
        boxShadow: widget.onPaper ? const [] : palette.raisedShadows,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: SelectableText(
                widget.command,
                style: TextStyle(
                  fontFamily: YsType.monoFamily,
                  fontFamilyFallback: YsType.monoFallback,
                  fontSize: 13,
                  height: 20 / 13,
                  color: palette.contentColor,
                ),
              ),
            ),
            const SizedBox(width: 8),
            YsButton.neutral(
              label: _copied ? context.tr('Copied') : context.tr('Copy'),
              onPressed: _copy,
              textStyle: YsType.small,
              height: 28,
            ),
          ],
        ),
      ),
    );
  }
}

/// A dashboard account to keep: its username, and its password hidden until
/// "Show", with a Copy button. On a paper card ([onPaper]) the box takes the
/// canvas colour, elsewhere the paper one.
final class SignInBox extends StatefulWidget {
  const SignInBox({
    required this.username,
    required this.password,
    this.onPaper = false,
    super.key,
  });

  final String username;
  final String password;
  final bool onPaper;

  @override
  State<SignInBox> createState() => _SignInBoxState();
}

final class _SignInBoxState extends State<SignInBox> {
  var _shown = false;
  var _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.password));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final caption = YsType.caption.flutter.copyWith(
      color: palette.contentMutedColor,
    );
    final value = YsType.small.flutterMono.copyWith(
      color: palette.contentColor,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.onPaper ? palette.canvasColor : palette.paperColor,
        borderRadius: BorderRadius.circular(YsRadius.row),
        boxShadow: widget.onPaper ? const [] : palette.raisedShadows,
      ),
      child: Padding(
        padding: const EdgeInsets.all(YsSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.tr('Username'), style: caption),
            SelectableText(widget.username, style: value),
            const SizedBox(height: YsSpace.sm),
            Text(context.tr('Password'), style: caption),
            Row(
              children: [
                Expanded(
                  child: _shown
                      ? SelectableText(widget.password, style: value)
                      // Fixed width: the hidden value does not tell its length.
                      : Semantics(
                          label: context.tr('Password hidden'),
                          child: ExcludeSemantics(
                            child: Text('••••••••••••', style: value),
                          ),
                        ),
                ),
                const SizedBox(width: YsSpace.sm),
                YsButton.neutral(
                  label: _shown ? context.tr('Hide') : context.tr('Show'),
                  onPressed: () => setState(() => _shown = !_shown),
                  textStyle: YsType.small,
                ),
                const SizedBox(width: YsSpace.sm),
                YsButton.neutral(
                  label: _copied ? context.tr('Copied') : context.tr('Copy'),
                  onPressed: _copy,
                  textStyle: YsType.small,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen wait: [art] loops in the middle of the canvas until what
/// the screen waits for arrives; [label] is announced.
final class LoadingScreen extends StatelessWidget {
  const LoadingScreen({required this.art, required this.label, super.key});

  final YsArt art;
  final String label;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: YsTheme.of(context).canvasColor,
    child: Center(
      child: Semantics(
        label: label,
        liveRegion: true,
        child: YsDialogArt(art, busy: true),
      ),
    ),
  );
}

/// Full-width primary call to action, 40 high (web `.hermuse-card-cta`).
final class YsDialogCta extends StatelessWidget {
  const YsDialogCta({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: YsPressable(
        onPressed: onPressed,
        semanticLabel: label,
        builder: (context, state) => Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: state.hovered ? palette.primary2Color : palette.primaryColor,
            borderRadius: BorderRadius.circular(YsRadius.pill),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: YsType.label.flutter.copyWith(
              color: palette.primaryContentColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary actions as quiet text links separated by dots
/// (web `.hermuse-card-links`).
final class YsDialogLinks extends StatelessWidget {
  const YsDialogLinks(this.links, {super.key});

  final List<(String label, VoidCallback onPressed)> links;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        for (var i = 0; i < links.length; i++) ...[
          if (i > 0)
            Text(
              '·',
              style: YsType.label.flutter.copyWith(
                color: palette.contentSubtleColor,
              ),
            ),
          YsPressable(
            onPressed: links[i].$2,
            semanticLabel: links[i].$1,
            builder: (context, state) => Text(
              links[i].$1,
              maxLines: 1,
              style: YsType.label.flutter.copyWith(
                color: state.hovered
                    ? palette.contentColor
                    : palette.contentMutedColor,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Card title: 22/28/500 centered.
final class YsDialogTitle extends StatelessWidget {
  const YsDialogTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Text(
      text,
      style: YsType.title.flutter.copyWith(color: palette.contentColor),
      textAlign: TextAlign.center,
    );
  }
}

/// Card body: 16/22 muted centered.
final class YsDialogBody extends StatelessWidget {
  const YsDialogBody(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Text(
      text,
      style: YsType.body.flutter.copyWith(color: palette.contentMutedColor),
      textAlign: TextAlign.center,
    );
  }
}

/// First-run screen: the registry is empty, so there is no chat yet. The
/// mascot says hello above one big card per way to start.
final class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({
    required this.onConnect,
    this.onInstall,
    this.onUninstall,
    super.key,
  });

  final VoidCallback onConnect;

  /// Desktop only: install (or adopt) Hermes on this computer.
  final VoidCallback? onInstall;

  /// Reviews local ownership even when setup failed before registration.
  final VoidCallback? onUninstall;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = YsTheme.of(context);
    final cards = [
      YsChoiceCard(
        art: YsArt.remote,
        title: context.tr('Connect to a machine'),
        body: onInstall == null
            ? context.tr(
                'A Hermes already running on a server or another computer.',
              )
            : context.tr(
                'Use a server or another computer, with or without Hermes.',
              ),
        onPressed: onConnect,
      ),
      if (onInstall case final install?)
        YsChoiceCard(
          art: YsArt.local,
          title: context.tr('Install Hermes on this computer'),
          body: context.tr(
            'Hermuse installs it here and keeps it running for you.',
          ),
          onPressed: install,
        ),
    ];
    return YsEntrance(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(YsSpace.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: YsLayout.listWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const HermuseMascot(),
                const SizedBox(height: YsSpace.xl),
                Text(
                  context.tr("Hi, I'm Hermuse"),
                  textAlign: TextAlign.center,
                  style: YsType.title.flutter.copyWith(
                    color: palette.contentColor,
                  ),
                ),
                const SizedBox(height: YsSpace.sm),
                Text(
                  context.tr(
                    'I run on your own Hermes Agent. How do you want to start?',
                  ),
                  textAlign: TextAlign.center,
                  style: YsType.body.flutter.copyWith(
                    color: palette.contentMutedColor,
                  ),
                ),
                const SizedBox(height: YsSpace.xxl),
                LayoutBuilder(
                  builder: (context, constraints) =>
                      cards.length > 1 &&
                          constraints.maxWidth >=
                              YsLayout.choiceMin * cards.length +
                                  YsSpace.lg * (cards.length - 1)
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, card) in cards.indexed) ...[
                                if (i > 0) const SizedBox(width: YsSpace.lg),
                                Expanded(child: card),
                              ],
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, card) in cards.indexed) ...[
                              if (i > 0) const SizedBox(height: YsSpace.md),
                              card,
                            ],
                          ],
                        ),
                ),
                if (onUninstall case final uninstall?) ...[
                  const SizedBox(height: YsSpace.lg),
                  YsButton.neutral(
                    label: context.tr('Review local installation'),
                    onPressed: uninstall,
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

/// Blocking screen shown when the platform keystore is unavailable (macOS,
/// Windows; Linux repairs it in its setup assistant instead).
final class KeystoreErrorScreen extends StatelessWidget {
  const KeystoreErrorScreen({required this.error, super.key});

  final Object error;

  @override
  Widget build(BuildContext context) => YsEntrance(
    child: YsDialogCard(
      children: [
        YsDialogArt(YsArt.unreachable),
        YsDialogTitle(context.tr('Secure storage unavailable')),
        YsDialogBody(
          context.tr(
            'Hermuse keeps your Hermes credentials in the system keyring, '
            'which could not be reached. Nothing was stored in plain text.'
            '\n\n'
            'Unlock the system keyring, then restart Hermuse.'
            '\n\n'
            '{error}',
            {'error': error},
          ),
        ),
      ],
    ),
  );
}

/// Something went wrong loading the chat: registry, connection or resume.
final class ChatErrorScreen extends StatelessWidget {
  const ChatErrorScreen({
    required this.error,
    required this.onRetry,
    required this.onManageInstances,
    super.key,
  });

  final Object error;
  final VoidCallback onRetry;
  final VoidCallback onManageInstances;

  @override
  Widget build(BuildContext context) {
    return YsEntrance(
      child: YsDialogCard(
        children: [
          YsDialogArt(YsArt.unreachable),
          YsDialogTitle(context.tr('Could not open the chat')),
          YsDialogBody(describeError(error)),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              YsButton.primary(label: context.tr('Retry'), onPressed: onRetry),
              const SizedBox(width: 12),
              YsButton.neutral(
                label: context.tr('Instances'),
                onPressed: onManageInstances,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// User-facing sentence of a failure (server message, not a stack dump).
String describeError(Object error) => switch (error) {
  HermesException(:final message) => message,
  StateError(:final message) => message,
  _ => '$error',
};
