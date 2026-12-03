import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hermes_client/hermes_client.dart';
import 'package:hermuse_state/hermuse_state.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../l10n/hermuse_localizations.dart';
import '../shell/agents.dart' show nativeAgentProfileProvider;
import 'plugin_gate.dart';
import 'route.dart';
import 'widgets.dart';

/// The language of the plugin's starter catalog: the active UI locale.
String _contentLanguage(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'zh' ? 'zh-Hans' : 'en';

/// Ideas: rows grouped under their heading (Featured, the ungrouped ones,
/// first; then the groups in list order). "Try it" starts the idea's first
/// step in the main chat; "…" holds Give feedback and Dismiss. The "Ask
/// Hermuse for ideas" row sends a request for fresh ideas to the main chat.
final class IdeasScreen extends ConsumerWidget {
  const IdeasScreen({
    required this.instance,
    required this.onStartInChat,
    super.key,
  });

  final HermesInstance instance;
  final ValueChanged<String> onStartInChat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PluginGate(
    instance: instance,
    title: context.tr('Ideas'),
    child: Consumer(
      builder: (context, ref, _) {
        final lang = _contentLanguage(context);
        final ideas = ref.watch(
          ideasProvider(
            instance.id,
            profile: ref.watch(nativeAgentProfileProvider),
            lang: lang,
          ),
        );
        final all = ideas.value ?? const <Idea>[];
        final groups = <String, List<Idea>>{'Featured': []};
        for (final idea in all) {
          (groups[idea.group.isEmpty ? 'Featured' : idea.group] ??= []).add(
            idea,
          );
        }
        return HermuseRoute(
          title: context.tr('Ideas'),
          children: [
            HermuseRouteSub(
              context.tr(
                "I'm always thinking about new ways to help. My favorites land "
                'here.',
              ),
            ),
            _AskHermuse(onPressed: () => onStartInChat(ideaIntentSeed)),
            if (ideas.isLoading && ideas.value == null)
              HermuseRouteSkeleton(label: context.tr('Loading ideas…'))
            else if (ideas.hasError && ideas.value == null)
              HermuseRouteError(
                context.tr('Ideas failed: {error}', {'error': ideas.error}),
              )
            else if (all.isEmpty)
              HermuseRouteEmpty(
                art: YsArt.ideas,
                title: context.tr('No ideas yet'),
                body: context.tr(
                  'Ideas land here as your Hermes thinks of them.',
                ),
              )
            else
              for (final MapEntry(key: group, value: list) in groups.entries)
                if (list.isNotEmpty)
                  HermuseRouteSection(
                    head: context.tr(group),
                    children: [
                      for (final idea in list)
                        _IdeaRow(
                          key: ValueKey(idea.id),
                          instanceId: instance.id,
                          lang: lang,
                          idea: idea,
                          onStartInChat: onStartInChat,
                        ),
                    ],
                  ),
          ],
        );
      },
    ),
  );
}

/// "Ask Hermuse for ideas": a row that hands a request for fresh ideas to
/// the main chat (web `.hermuse-ideas-ask` parity).
final class _AskHermuse extends StatelessWidget {
  const _AskHermuse({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return YsPressable(
      onPressed: onPressed,
      semanticLabel: context.tr('Ask Hermuse for ideas'),
      builder: (context, state) => YsLift(
        lifted: state.hovered,
        pressed: state.pressed,
        radius: YsRadius.row,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: YsMotion.fast),
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: state.hovered || state.pressed
                ? palette.neutralFilmColor
                : palette.paperColor,
            borderRadius: BorderRadius.circular(YsRadius.row),
            // At rest only: hovered, the lift's own shadow takes over.
            boxShadow: state.hovered || state.pressed
                ? const []
                : palette.raisedShadows,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Ask Hermuse for ideas'),
                  style: YsType.navRow.flutter.copyWith(
                    color: palette.contentColor,
                  ),
                ),
              ),
              YsIconWidget(
                YsIcon.sparkles,
                size: 18,
                color: state.hovered
                    ? palette.primaryInkColor
                    : palette.contentMutedColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The glyph of an [Idea.icon] key; the ideas glyph when none matches.
YsIcon ideaIcon(String key) => switch (key) {
  'workout' => YsIcon.dumbbell,
  'shopping' => YsIcon.shoppingBag,
  'people' => YsIcon.users,
  'city' => YsIcon.building,
  'documents' => YsIcon.fileText,
  'returns' => YsIcon.undo,
  'inbox' => YsIcon.inbox,
  'money' => YsIcon.wallet,
  'health' => YsIcon.heartPulse,
  'travel' => YsIcon.plane,
  _ => YsIcon.ideas,
};

final class _IdeaRow extends ConsumerStatefulWidget {
  const _IdeaRow({
    required this.instanceId,
    required this.lang,
    required this.idea,
    required this.onStartInChat,
    super.key,
  });

  final String instanceId;
  final String lang;
  final Idea idea;
  final ValueChanged<String> onStartInChat;

  @override
  ConsumerState<_IdeaRow> createState() => _IdeaRowState();
}

final class _IdeaRowState extends ConsumerState<_IdeaRow>
    with SingleTickerProviderStateMixin {
  final _feedback = TextEditingController();
  var _feedbackOpen = false;
  var _menuOpen = false;
  var _busy = false;
  String? _error;

  /// The accepted moment: sparks fly out of Try it, then the idea lands in
  /// the chat.
  late final _accept = AnimationController(
    vsync: this,
    duration: Duration(microseconds: (YsBurst.frames * 1e6 / 60).round()),
  );

  Ideas get _ideas => ref.read(
    ideasProvider(
      widget.instanceId,
      profile: ref.read(nativeAgentProfileProvider),
      lang: widget.lang,
    ).notifier,
  );

  @override
  void dispose() {
    _accept.dispose();
    _feedback.dispose();
    super.dispose();
  }

  /// Try it: the idea's first step (its title when it has none) goes to the
  /// main chat.
  void _start() {
    final idea = widget.idea;
    final step = idea.firstStep.trim();
    void go() => widget.onStartInChat(step.isEmpty ? idea.title : step);
    if (_accept.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      go();
      return;
    }
    _accept.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      _accept.value = 0;
      setState(() {});
      go();
    });
    setState(() {});
  }

  Future<void> _run(Future<void> Function() call) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await call();
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _send() async {
    final text = _feedback.text.trim();
    if (text.isEmpty || _busy) return;
    await _run(() async {
      await _ideas.feedback(widget.idea.id, text);
      if (mounted) {
        setState(() {
          _feedback.clear();
          _feedbackOpen = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final idea = widget.idea;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        YsHover(
          builder: (context, hovered) => ProductCard(
            lifted: hovered || _menuOpen,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  YsIconWidget(
                    ideaIcon(idea.icon),
                    color: hovered
                        ? palette.primaryInkColor
                        : palette.contentMutedColor,
                  ),
                  const SizedBox(width: YsSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          idea.title,
                          style: YsType.heading.flutter.copyWith(
                            color: palette.contentColor,
                          ),
                        ),
                        if (idea.pitch.isNotEmpty)
                          Text(
                            idea.pitch,
                            style: YsType.small.flutter.copyWith(
                              color: palette.contentMutedColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: YsSpace.md),
                  YsBurstView(
                    play: _accept.isAnimating,
                    child: YsButton.neutral(
                      label: context.tr('Try it'),
                      semanticLabel: context.tr('Try it: {name}', {
                        'name': idea.title,
                      }),
                      onPressed: _start,
                    ),
                  ),
                  const SizedBox(width: YsSpace.xs),
                  YsMenuAnchor(
                    semanticLabel: context.tr('Idea actions'),
                    onOpenChanged: (open) => setState(() => _menuOpen = open),
                    items: [
                      YsMenuItem(
                        label: context.tr('Give feedback'),
                        icon: YsIcon.reply,
                        onSelected: () =>
                            setState(() => _feedbackOpen = !_feedbackOpen),
                      ),
                      YsMenuItem(
                        label: context.tr('Dismiss'),
                        icon: YsIcon.close,
                        destructive: true,
                        onSelected: () =>
                            unawaited(_run(() => _ideas.dismiss(idea.id))),
                      ),
                    ],
                    builder: (context, menu) => YsButton.icon(
                      icon: YsIcon.more,
                      onPressed: _busy ? null : () => menu.open(),
                      semanticLabel: context.tr('More actions for {name}', {
                        'name': idea.title,
                      }),
                      tooltip: context.tr('More'),
                      iconSize: YsLayout.inlineIcon,
                    ),
                  ),
                ],
              ),
              if (_error case final error?) HermuseRouteError(error),
            ],
          ),
        ),
        if (_feedbackOpen) ...[
          for (final past in idea.feedback) ...[
            const SizedBox(height: YsSpace.sm),
            Text(
              past.text,
              style: YsType.small.flutter.copyWith(
                color: palette.contentMutedColor,
              ),
            ),
          ],
          const SizedBox(height: YsSpace.sm),
          ProductInputRow(
            controller: _feedback,
            placeholder: context.tr('What do you think?'),
            action: context.tr('Send'),
            busy: _busy,
            onSubmit: () => unawaited(_send()),
          ),
        ],
      ],
    );
  }
}
