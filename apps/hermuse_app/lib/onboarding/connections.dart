import 'dart:async';

import 'package:cliproxy_client/cliproxy_client.dart' show CliproxyProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hermes_client/hermes_client.dart';
import 'package:hermuse_state/hermuse_state.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../l10n/hermuse_localizations.dart';
import '../platform/open_url.dart';
import '../product/route.dart' show HermuseRouteSkeleton;
import '../shell/screens.dart' show YsDialogError, YsDialogHead;

/// Connections page: the model accounts of one instance (web
/// `HermuseConnections` parity).
///
/// Subscription sign-ins come first ([_featuredSignIns]), then the
/// connected providers and "Your own endpoint" (the custom endpoint form);
/// "Show other providers" unfolds the available ones. A connected provider
/// never folds away and a search shows every match.
///
/// Cards come from [connectionCardsProvider]: device-code logins show the
/// user code + verification URL with polling state and cancel; API keys use
/// a masked field with server validate errors; custom endpoints get a
/// two-step check/add form; external cards explain the terminal step. Bridge
/// cards appear for an instance on a server (signed in on its own bridge) and,
/// for one on this machine, where [bridgeHostProvider] is overridden
/// (desktop).
final class ConnectionsScreen extends ConsumerStatefulWidget {
  const ConnectionsScreen({
    required this.instance,
    required this.onBack,
    this.lead,
    this.onServerSetup,
    super.key,
  });

  final HermesInstance instance;
  final VoidCallback onBack;

  /// Opens what is installed on the instance's server, where its Hermuse
  /// plugin is installed or updated (subscription sign-ins need it there).
  final VoidCallback? onServerSetup;

  /// Shown above the page head: the onboarding stepper when the page is the
  /// onboarding's Accounts step.
  final Widget? lead;

  @override
  ConsumerState<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

final class _ConnectionsScreenState extends ConsumerState<ConnectionsScreen> {
  final _query = TextEditingController();

  /// "Show other providers" unfolded the available providers.
  var _others = false;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final instance = widget.instance;
    final connections = ref.watch(connectionCardsProvider(instance.id));
    final state = connections.value;
    final needle = _query.text.trim().toLowerCase();
    bool matches(String text) => text.toLowerCase().contains(needle);
    // A featured sign-in is found by what its row shows, too.
    bool featuredMatches(ConnectionCard card, _SignIn signIn) =>
        matches(card.name) ||
        matches(
          context.tr('Sign in with {product}', {'product': signIn.product}),
        ) ||
        matches(signIn.plan);
    final (signIns, rest) = _featuredSignIns(state?.cards ?? const []);
    final featured = [
      for (final (card, signIn) in signIns)
        if (featuredMatches(card, signIn)) (card, signIn),
    ];
    final others = [
      for (final card in rest)
        if (matches(card.name)) card,
    ];
    final connected = [
      for (final c in others)
        if (c.state == ConnectionCardState.connected) c,
    ];
    final available = [
      for (final c in others)
        if (c.state != ConnectionCardState.connected) c,
    ];
    // Connected providers never fold away and a search shows every match;
    // with no sign-in to feature, the other providers are the whole page.
    final foldable = needle.isEmpty && signIns.isNotEmpty;
    final unfolded = !foldable || _others;
    final muted = const YsTextStyle(
      14,
      20,
    ).flutter.copyWith(color: palette.contentMutedColor);
    final groupStyle = const YsTextStyle(
      13,
      18,
      YsWeight.medium,
    ).flutter.copyWith(color: palette.contentMutedColor);
    Widget row(ConnectionCard card, [_SignIn? signIn]) => _ConnectionCard(
      key: ValueKey(card.id),
      instanceId: instance.id,
      card: card,
      signIn: signIn,
      pendingLogin: state?.pendingLogin,
      pendingBridgeLogin: state?.pendingBridgeLogin,
      onServerSetup: widget.onServerSetup,
    );
    Widget group(String title, List<Widget> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        Text(title, style: groupStyle),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(YsRadius.row),
          child: ColoredBox(
            color: palette.neutralAmbientColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in rows.indexed) ...[
                  if (i > 0)
                    Container(height: ysHairline, color: palette.lineColor),
                  child,
                ],
              ],
            ),
          ),
        ),
      ],
    );
    // The drawing loops while the list loads and shows a pulled plug when
    // it cannot load (web `HermuseConnections` parity).
    final failed = connections.hasError && state == null;
    return ColoredBox(
      color: palette.canvasColor,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: YsLayout.listWidth),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (widget.lead case final lead?) ...[
                lead,
                const SizedBox(height: YsSpace.lg),
              ],
              YsDialogHead(
                art: failed ? YsArt.unreachable : YsArt.accounts,
                busy: connections.isLoading,
                title: context.tr('Model accounts'),
                helper: context.tr(
                  'Subscriptions and API keys {label} can use.',
                  {'label': instance.label},
                ),
                trailing: YsButton.icon(
                  icon: YsIcon.close,
                  onPressed: widget.onBack,
                  semanticLabel: context.tr('Back'),
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              YsInputBox(
                controller: _query,
                placeholder: context.tr('Search connections'),
                semanticLabel: context.tr('Search connections'),
                icon: YsIcon.search,
              ),
              if (connections.isLoading && state == null) ...[
                const SizedBox(height: 12),
                HermuseRouteSkeleton(label: context.tr('Loading connections…')),
              ] else if (failed) ...[
                const SizedBox(height: 12),
                YsDialogError(
                  context.tr('Could not load connections: {error}.', {
                    'error': connections.error,
                  }),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: YsButton.neutral(
                    label: context.tr('Try again'),
                    onPressed: () =>
                        ref.invalidate(connectionCardsProvider(instance.id)),
                  ),
                ),
              ] else ...[
                if (featured.isNotEmpty)
                  group(context.tr('Use your subscription'), [
                    for (final (card, signIn) in featured) row(card, signIn),
                  ]),
                if (connected.isNotEmpty)
                  group(context.tr('Connected'), [
                    for (final c in connected) row(c),
                  ]),
                const SizedBox(height: 8),
                Text(context.tr('Your own endpoint'), style: groupStyle),
                Text(
                  context.tr('OpenAI-compatible or Anthropic-compatible API'),
                  style: YsType.caption.flutter.copyWith(
                    color: palette.contentSubtleColor,
                  ),
                ),
                const SizedBox(height: 8),
                _CustomEndpointCard(instanceId: instance.id),
                if (foldable) ...[
                  const SizedBox(height: YsSpace.lg),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      expanded: _others,
                      child: YsButton.neutral(
                        label: _others
                            ? context.tr('Hide other providers')
                            : context.tr('Show other providers'),
                        onPressed: () => setState(() => _others = !_others),
                      ),
                    ),
                  ),
                  const SizedBox(height: YsSpace.sm),
                ],
                if (unfolded) ...[
                  if (available.isNotEmpty)
                    group(context.tr('Available'), [
                      for (final c in available) row(c),
                    ]),
                  if (featured.isEmpty && others.isEmpty) ...[
                    const SizedBox(height: 12),
                    Text(context.tr('No connection matches.'), style: muted),
                  ],
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The product and plan a featured sign-in names in place of its card's
/// name and detail ("Sign in with Codex", "Use your ChatGPT Plus/Pro
/// subscription").
typedef _SignIn = ({String product, String plan});

/// What each subscription-bridge sign-in is called on its featured row.
const _bridgeSignIns = <CliproxyProvider, _SignIn>{
  CliproxyProvider.anthropic: (product: 'Claude Code', plan: 'Claude Pro/Max'),
  CliproxyProvider.codex: (product: 'Codex', plan: 'ChatGPT Plus/Pro'),
  CliproxyProvider.meta: (product: 'Muse Code', plan: 'Meta Muse Code'),
  CliproxyProvider.antigravity: (
    product: 'Antigravity',
    plan: 'Google Antigravity',
  ),
  CliproxyProvider.kimi: (product: 'Kimi', plan: 'Kimi'),
  CliproxyProvider.kimiAi: (product: 'Kimi.ai', plan: 'Kimi.ai'),
  CliproxyProvider.devin: (product: 'Devin', plan: 'Devin'),
  CliproxyProvider.xai: (product: 'Grok', plan: 'SuperGrok'),
};

/// The subscription sign-ins featured at the top of the page, then every
/// other card (web `_featuredSignIns` parity: same rules).
///
/// Every subscription-bridge card is featured: each OAuth sign-in the
/// CLIProxyAPI bridge offers, in [bridgeCardSpecs] order. Without bridge
/// cards (no bridge host) the Hermes `openai-codex` device-code card stands
/// in for Codex; the other subscriptions need the bridge. The Hermes cards a
/// featured bridge replaces (`hermesIds`: `anthropic`, `claude-code`,
/// `openai-codex`, `xai-oauth`) are other providers.
(List<(ConnectionCard, _SignIn)>, List<ConnectionCard>) _featuredSignIns(
  List<ConnectionCard> cards,
) {
  final featured = <(ConnectionCard, _SignIn)>[
    for (final card in cards)
      if (card.bridgeSpec?.provider case final provider?)
        (card, _bridgeSignIns[provider]!),
  ];
  if (featured.isEmpty) {
    final codex = cards
        .where(
          (c) => c.id == 'openai-codex' && c.flow == ConnectionFlow.deviceCode,
        )
        .firstOrNull;
    if (codex != null) {
      featured.add((
        codex,
        (product: 'ChatGPT / Codex', plan: 'ChatGPT Plus/Pro'),
      ));
    }
  }
  final ids = {for (final (card, _) in featured) card.id};
  final others = [
    for (final card in cards)
      if (!ids.contains(card.id)) card,
  ];
  return (featured, others);
}

final class _ConnectionCard extends ConsumerStatefulWidget {
  const _ConnectionCard({
    required this.instanceId,
    required this.card,
    required this.pendingLogin,
    required this.pendingBridgeLogin,
    this.signIn,
    this.onServerSetup,
    super.key,
  });

  final String instanceId;
  final ConnectionCard card;
  final DeviceCodeLogin? pendingLogin;
  final BridgeLogin? pendingBridgeLogin;

  /// Set on a featured subscription sign-in: a taller row naming its
  /// product and plan, without the Advanced chip.
  final _SignIn? signIn;

  final VoidCallback? onServerSetup;

  @override
  ConsumerState<_ConnectionCard> createState() => _ConnectionCardState();
}

final class _ConnectionCardState extends ConsumerState<_ConnectionCard> {
  var _open = false;
  // Save is enabled by the field's content: rebuild on every edit.
  late final TextEditingController _key = TextEditingController()
    ..addListener(() => setState(() {}));
  // Finish is enabled by the pasted address: rebuild on every edit.
  late final TextEditingController _redirect = TextEditingController()
    ..addListener(() => setState(() {}));
  var _busy = false;
  var _finishing = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    _redirect.dispose();
    super.dispose();
  }

  ConnectionCards _cards() =>
      ref.read(connectionCardsProvider(widget.instanceId).notifier);

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final card = widget.card;
    final pending = widget.pendingLogin;
    final isPending = pending != null && pending.providerId == card.id;
    final bridgePending =
        widget.pendingBridgeLogin != null &&
        widget.pendingBridgeLogin!.cardId == card.id;
    // An in-flight login keeps its row open.
    final open = _open || isPending || bridgePending || _error != null;
    final connected = card.state == ConnectionCardState.connected;
    // A featured sign-in is a taller row that names its product once signed
    // in and invites to sign in until then; progress and errors replace its
    // plan line.
    final signIn = widget.signIn;
    final featured = signIn != null;
    final title = signIn == null
        ? card.name
        : connected
        ? signIn.product
        : context.tr('Sign in with {product}', {'product': signIn.product});
    final idle =
        card.state == ConnectionCardState.disconnected && !card.needsPlugin;
    final subtitle = signIn != null && (idle || card.detail.isEmpty)
        ? context.tr('Use your {plan} subscription', {'plan': signIn.plan})
        : card.detail;
    final titleType = featured ? YsType.heading : YsType.label;
    final subtitleType = featured ? YsType.small : YsType.caption;
    // The body lines up under the title.
    final bodyInset = featured
        ? YsLayout.activityTileSize + YsSpace.md + 14
        : 48.0;
    final (action, actionColor) = switch ((card.state, card.flow)) {
      _ when card.needsPlugin => (
        card.detail == serverBridgeInstallPlugin
            ? context.tr('Install plugin')
            : context.tr('Update plugin'),
        palette.primaryInkColor,
      ),
      (ConnectionCardState.connected, _) => (
        context.tr('Manage'),
        palette.contentMutedColor,
      ),
      (ConnectionCardState.pending, _) => (
        context.tr('Waiting…'),
        palette.contentMutedColor,
      ),
      (ConnectionCardState.error, _) => (
        context.tr('Retry'),
        palette.primaryInkColor,
      ),
      (_, ConnectionFlow.external) => (
        context.tr('Terminal'),
        palette.contentMutedColor,
      ),
      _ => (context.tr('Connect'), palette.primaryInkColor),
    };
    // The row's state dot: connected pings once as the row shows; waiting
    // and failed logins keep a still dot.
    final dot = switch (card.state) {
      ConnectionCardState.connected => palette.successColor,
      ConnectionCardState.pending => palette.primaryColor,
      ConnectionCardState.error => palette.errorColor,
      ConnectionCardState.disconnected => null,
    };
    final body = <Widget>[
      if (card.flow == ConnectionFlow.deviceCode && !connected)
        _deviceBody(card, isPending ? pending : null),
      if (card.flow == ConnectionFlow.apiKey && !connected) _keyBody(card),
      if (card.flow == ConnectionFlow.external)
        Text(
          card.cliCommand.isNotEmpty
              ? context.tr('Sign in from a terminal: {command}', {
                  'command': card.cliCommand,
                })
              : context.tr(
                  'Sign in from a terminal; Hermes picks up the credentials.',
                ),
          style: const YsTextStyle(
            14,
            20,
          ).flutter.copyWith(color: palette.contentMutedColor),
        ),
      if (card.flow == ConnectionFlow.bridge)
        _bridgeBody(card, bridgePending ? widget.pendingBridgeLogin : null),
      if (card.flow == ConnectionFlow.customEndpoint) _endpointBody(card),
      if (card.poolEntries.isNotEmpty)
        Text(
          card.poolEntries
              .map(
                (e) =>
                    '#${e.index} ${e.label.isEmpty ? e.authType : e.label}'
                    '${e.tokenPreview.isEmpty ? '' : ' ${e.tokenPreview}'}',
              )
              .join(' · '),
          style: YsType.caption.flutter.copyWith(
            color: palette.contentSubtleColor,
          ),
        ),
      if (connected) ...[
        _ModelSlots(instanceId: widget.instanceId, card: card),
        Align(
          alignment: Alignment.centerRight,
          child: YsButton.neutral(
            label: _busy ? context.tr('Working…') : context.tr('Disconnect'),
            onPressed: _busy
                ? null
                : () async {
                    setState(() {
                      _busy = true;
                      _error = null;
                    });
                    try {
                      await _cards().disconnect(card.id);
                    } on Object catch (e) {
                      if (mounted) setState(() => _error = '$e');
                    }
                    if (mounted) setState(() => _busy = false);
                  },
          ),
        ),
      ],
      if (_error != null)
        Text(
          _error!,
          style: YsType.label.flutter.copyWith(color: palette.primaryInkColor),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        YsPressable(
          onPressed: () => setState(() => _open = !open),
          semanticLabel: '$title: $action',
          builder: (context, state) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: featured ? YsSpace.md : 8,
              ),
              child: Row(
                children: [
                  _Logo(
                    name: card.name,
                    logoKey: card.logoKey,
                    featured: featured,
                  ),
                  SizedBox(width: featured ? YsSpace.md : 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: titleType.flutter.copyWith(
                                  color: palette.contentColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (card.isDefault) ...[
                              const SizedBox(width: YsSpace.sm),
                              const _DefaultTag(),
                            ],
                          ],
                        ),
                        if (subtitle.isNotEmpty && subtitle != title)
                          Text(
                            subtitle,
                            style: subtitleType.flutter.copyWith(
                              color: palette.contentMutedColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (dot != null) ...[
                    YsPing(
                      live: connected,
                      color: dot,
                      child: SizedBox.square(
                        dimension: YsLayout.statusDot,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: dot,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    action,
                    style: YsType.label.flutter.copyWith(color: actionColor),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (open && body.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(left: bodyInset, right: 14, bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < body.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  body[i],
                ],
              ],
            ),
          ),
      ],
    );
  }

  /// A custom endpoint's API type, base URL and the models it lists; the
  /// slots below pick which ≤2 the chat offers.
  Widget _endpointBody(ConnectionCard card) {
    final palette = YsTheme.of(context);
    final caption = YsType.caption.flutter.copyWith(
      color: palette.contentSubtleColor,
    );
    final modelsLabel = card.models.length == 1
        ? context.tr('1 model')
        : context.tr('{count} models', {'count': card.models.length});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          customEndpointApiLabel(card.apiMode),
          style: YsType.small.flutter.copyWith(
            color: palette.contentMutedColor,
          ),
        ),
        if (card.baseUrl.isNotEmpty)
          SelectableText(card.baseUrl, style: caption),
        if (card.models.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('$modelsLabel: ${card.models.join(' · ')}', style: caption),
        ],
      ],
    );
  }

  Widget _deviceBody(ConnectionCard card, DeviceCodeLogin? login) {
    if (login == null) {
      return Align(
        alignment: Alignment.centerRight,
        child: YsButton.primary(
          label: _busy ? context.tr('Starting…') : context.tr('Connect'),
          onPressed: _busy
              ? null
              : () async {
                  setState(() {
                    _busy = true;
                    _error = null;
                  });
                  try {
                    final result = await _cards().startDeviceCode(card.id);
                    if (mounted &&
                        result.outcome != DevicePollOutcome.approved) {
                      setState(() => _error = _deviceVerdict(result));
                    }
                  } on Object catch (e) {
                    if (mounted) setState(() => _error = '$e');
                  }
                  if (mounted) setState(() => _busy = false);
                },
        ),
      );
    }
    final palette = YsTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.paperClearColor,
        borderRadius: BorderRadius.circular(YsRadius.row),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              login.userCode,
              style: const YsTextStyle(
                22,
                28,
                YsWeight.semibold,
              ).flutter.copyWith(color: palette.contentColor),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            _LinkRow(url: login.verificationUrl),
            const SizedBox(height: 8),
            Text(
              context.tr('Enter the code at the link, then wait for approval.'),
              style: const YsTextStyle(
                14,
                20,
              ).flutter.copyWith(color: palette.contentMutedColor),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                YsButton.neutral(
                  label: context.tr('Open link'),
                  onPressed: () => openExternalUrl(login.verificationUrl),
                ),
                const Spacer(),
                YsButton.neutral(
                  label: context.tr('Cancel'),
                  onPressed: () => unawaited(_cards().cancelLogin()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _keyBody(ConnectionCard card) => Row(
    children: [
      Expanded(
        child: YsInputBox(
          controller: _key,
          placeholder: card.keyEnv.isEmpty
              ? context.tr('API key')
              : context.tr('API key ({env})', {'env': card.keyEnv}),
          semanticLabel: context.tr('{name} API key', {'name': card.name}),
          obscure: true,
          onSubmitted: (_) => unawaited(_saveKey(card)),
        ),
      ),
      const SizedBox(width: 8),
      YsButton.primary(
        label: _busy ? context.tr('Saving…') : context.tr('Save'),
        onPressed: _busy || _key.text.trim().isEmpty
            ? null
            : () => unawaited(_saveKey(card)),
      ),
    ],
  );

  Future<void> _saveKey(ConnectionCard card) async {
    final key = _key.text;
    if (key.trim().isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _cards().saveApiKey(card.id, key);
      if (mounted) setState(_key.clear);
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _bridgeBody(ConnectionCard card, BridgeLogin? login) {
    final palette = YsTheme.of(context);
    if (card.needsPlugin) {
      final install = card.detail == serverBridgeInstallPlugin;
      final setup = widget.onServerSetup;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.tr(
              'The sign-in keeps your subscription on the server, which needs '
              'the Hermuse plugin {version} or later. {action} it from what is '
              'installed on the server, then come back here.',
              {
                'version': hermusePluginVersion,
                'action': context.tr(install ? 'Install' : 'Update'),
              },
            ),
            style: YsType.small.flutter.copyWith(
              color: palette.contentMutedColor,
            ),
          ),
          if (setup != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: YsButton.primary(
                label: install
                    ? context.tr('Install the plugin')
                    : context.tr('Update the plugin'),
                onPressed: setup,
              ),
            ),
          ],
        ],
      );
    }
    if (login == null) {
      final connected = card.state == ConnectionCardState.connected;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.tr(
              'Personal use only: using a consumer subscription outside its '
              'official clients may breach the vendor ToS and can stop '
              'working without notice.',
            ),
            style: YsType.caption.flutter.copyWith(
              color: palette.contentSubtleColor,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: YsButton.primary(
              label: _busy
                  ? context.tr('Starting…')
                  : connected
                  ? context.tr('Reconnect')
                  : card.state == ConnectionCardState.error
                  ? context.tr('Retry')
                  : context.tr('Connect'),
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() {
                        _busy = true;
                        _error = null;
                      });
                      try {
                        final result = await _cards().startBridgeLogin(card.id);
                        if (mounted) {
                          setState(() => _error = _bridgeVerdict(result));
                        }
                      } on Object catch (e) {
                        if (mounted) setState(() => _error = '$e');
                      }
                      if (mounted) setState(() => _busy = false);
                    },
            ),
          ),
        ],
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.paperClearColor,
        borderRadius: BorderRadius.circular(YsRadius.row),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (login.userCode != null && login.userCode!.isNotEmpty) ...[
              SelectableText(
                login.userCode!,
                style: const YsTextStyle(
                  22,
                  28,
                  YsWeight.semibold,
                ).flutter.copyWith(color: palette.contentColor),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
            ],
            _LinkRow(url: login.url),
            const SizedBox(height: 8),
            Text(
              login.deviceFlow
                  ? context.tr(
                      'Enter the code at the link, then wait for approval.',
                    )
                  : context.tr(
                      'Open the link and approve. Your browser then lands on '
                      'a page that does not load: paste its address here.',
                    ),
              style: const YsTextStyle(
                14,
                20,
              ).flutter.copyWith(color: palette.contentMutedColor),
            ),
            if (!login.deviceFlow) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: YsInputBox(
                      controller: _redirect,
                      placeholder: 'http://localhost:…/callback?code=…',
                      semanticLabel: context.tr(
                        'Address the browser showed after the sign-in',
                      ),
                      onSubmitted: (_) => unawaited(_finishBridgeLogin()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  YsButton.primary(
                    label: _finishing
                        ? context.tr('Finishing…')
                        : context.tr('Finish'),
                    onPressed: _finishing || _redirect.text.trim().isEmpty
                        ? null
                        : () => unawaited(_finishBridgeLogin()),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                YsButton.neutral(
                  label: context.tr('Open link'),
                  onPressed: () => openExternalUrl(login.url),
                ),
                const Spacer(),
                YsButton.neutral(
                  label: context.tr('Cancel'),
                  onPressed: () => unawaited(_cards().cancelBridgeLogin()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Hands the pasted address to the sign-in; the running poll then settles
  /// the card. A refused address shows why and keeps the sign-in open.
  Future<void> _finishBridgeLogin() async {
    if (_finishing || _redirect.text.trim().isEmpty) return;
    setState(() {
      _finishing = true;
      _error = null;
    });
    try {
      await _cards().submitBridgeCallback(_redirect.text);
      _redirect.clear();
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _finishing = false);
  }

  String _deviceVerdict(DevicePollResult result) => switch (result.outcome) {
    DevicePollOutcome.denied => context.tr(
      'The login was denied in the browser.',
    ),
    DevicePollOutcome.expired => context.tr('The code expired. Try again.'),
    DevicePollOutcome.cancelled => context.tr('The login was cancelled.'),
    DevicePollOutcome.timeout => context.tr('Timed out waiting for approval.'),
    DevicePollOutcome.error =>
      result.message.isEmpty ? context.tr('The login failed.') : result.message,
    DevicePollOutcome.approved => '',
  };

  /// What a finished sign-in leaves under the row: a failure already reads
  /// on the row's line, a cancel was the user's doing; only the app's own
  /// timeout needs saying.
  String? _bridgeVerdict(BridgePollResult result) => switch (result.outcome) {
    BridgePollOutcome.timeout => context.tr(
      'The sign-in timed out. Start it again.',
    ),
    BridgePollOutcome.ok ||
    BridgePollOutcome.cancelled ||
    BridgePollOutcome.error => null,
  };
}

/// Marks the provider running the instance's main model.
final class _DefaultTag extends StatelessWidget {
  const _DefaultTag();

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.primaryMutedColor,
        borderRadius: BorderRadius.circular(YsRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: YsSpace.sm,
          vertical: YsSpace.xxs,
        ),
        child: Text(
          context.tr('Default'),
          style: YsType.caption.flutter.copyWith(
            color: palette.primaryInkColor,
          ),
        ),
      ),
    );
  }
}

/// The row's tile: the provider's mark ([YsProviderLogo.forKey] of
/// [logoKey]), or the initial of [name] when there is none.
final class _Logo extends StatelessWidget {
  const _Logo({
    required this.name,
    required this.logoKey,
    required this.featured,
  });

  final String name;
  final String logoKey;

  /// The bigger tile of a featured sign-in.
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final trimmed = name.trim();
    final size = featured ? YsLayout.activityTileSize : 24.0;
    final type = featured
        ? YsType.monogram
        : const YsTextStyle(12, 16, YsWeight.semibold);
    final logo = YsProviderLogo.forKey(logoKey);
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.paperClearColor,
          borderRadius: BorderRadius.circular(featured ? YsRadius.row : 6),
        ),
        child: Center(
          child: logo != null
              ? YsProviderMark(logo, size: featured ? size * 0.55 : 16)
              : Text(
                  trimmed.isEmpty
                      ? '?'
                      : trimmed.characters.first.toUpperCase(),
                  style: type.flutter.copyWith(color: palette.contentColor),
                ),
        ),
      ),
    );
  }
}

final class _LinkRow extends StatefulWidget {
  const _LinkRow({required this.url});

  final String url;

  @override
  State<_LinkRow> createState() => _LinkRowState();
}

final class _LinkRowState extends State<_LinkRow> {
  var _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.url));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Row(
      children: [
        Expanded(
          child: SelectableText(
            widget.url,
            style: YsType.label.flutter.copyWith(
              color: palette.primaryInkColor,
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
    );
  }
}

/// The ≤2 selected models of a connected card, with a picker per slot and
/// "Use as default" (large → main, small → auxiliary).
final class _ModelSlots extends ConsumerStatefulWidget {
  const _ModelSlots({required this.instanceId, required this.card});

  final String instanceId;
  final ConnectionCard card;

  @override
  ConsumerState<_ModelSlots> createState() => _ModelSlotsState();
}

final class _ModelSlotsState extends ConsumerState<_ModelSlots> {
  var _busy = false;
  String? _error;

  /// Hermes' warning while it waits for the user to confirm a guarded
  /// (expensive or data-training) default model.
  String? _confirm;
  final _dialog = OverlayPortalController();

  Future<void> _select(ModelTier tier, String? modelId) async {
    setState(() => _error = null);
    try {
      await ref
          .read(
            modelSelectionProvider(widget.instanceId, widget.card.id).notifier,
          )
          .select(tier, modelId);
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _makeDefault({bool confirmed = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(
            modelSelectionProvider(widget.instanceId, widget.card.id).notifier,
          )
          .makeDefault(confirmExpensiveModel: confirmed);
    } on ExpensiveModelConfirmation catch (e) {
      if (mounted) {
        setState(() => _confirm = e.message);
        _dialog.show();
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  void _closeConfirm() {
    _dialog.hide();
    setState(() => _confirm = null);
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final selection = ref.watch(
      modelSelectionProvider(widget.instanceId, widget.card.id),
    );
    final current = selection.value;
    if (selection.isLoading && current == null) {
      return Text(
        context.tr('Loading models…'),
        style: YsType.caption.flutter.copyWith(
          color: palette.contentSubtleColor,
        ),
      );
    }
    if (current == null) {
      return Text(
        context.tr('Models unavailable: {error}', {'error': selection.error}),
        style: YsType.caption.flutter.copyWith(
          color: palette.contentSubtleColor,
        ),
      );
    }
    final options = [for (final id in current.allModels) (id, id)];
    return OverlayPortal(
      controller: _dialog,
      overlayChildBuilder: (context) => YsDialog(
        title: context.tr('Use this model?'),
        onClose: _closeConfirm,
        actions: [
          YsButton.neutral(
            label: context.tr('Cancel'),
            onPressed: _closeConfirm,
          ),
          YsButton.primary(
            label: context.tr('Use it anyway'),
            onPressed: () {
              _closeConfirm();
              unawaited(_makeDefault(confirmed: true));
            },
          ),
        ],
        child: Text(
          _confirm ?? '',
          style: YsType.body.flutter.copyWith(
            color: YsTheme.of(context).contentMutedColor,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Slot(
            label: context.tr('Large'),
            value: current.large ?? '',
            options: options,
            semanticLabel: context.tr('{name} large model', {
              'name': widget.card.name,
            }),
            onChanged: (v) =>
                unawaited(_select(ModelTier.large, v.isEmpty ? null : v)),
          ),
          const SizedBox(height: 8),
          _Slot(
            label: context.tr('Small'),
            value: current.small ?? '',
            options: options,
            semanticLabel: context.tr('{name} small model', {
              'name': widget.card.name,
            }),
            onChanged: (v) =>
                unawaited(_select(ModelTier.small, v.isEmpty ? null : v)),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: YsButton.neutral(
              label: _busy
                  ? context.tr('Working…')
                  : widget.card.isDefault
                  ? context.tr('Update default')
                  : context.tr('Use as default'),
              onPressed: _busy || current.large == null
                  ? null
                  : () => unawaited(_makeDefault()),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _error!,
                style: YsType.label.flutter.copyWith(
                  color: palette.primaryInkColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

final class _Slot extends StatelessWidget {
  const _Slot({
    required this.label,
    required this.value,
    required this.options,
    required this.semanticLabel,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<(String, String)> options;
  final String semanticLabel;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 52,
          child: Text(
            label,
            style: YsType.small.flutter.copyWith(
              color: palette.contentMutedColor,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: YsSelect(
            value: value,
            options: [('', context.tr('None')), ...options],
            onChanged: onChanged,
            semanticLabel: semanticLabel,
          ),
        ),
      ],
    );
  }
}

/// "Your own endpoint": adds an OpenAI- or Anthropic-compatible API in two
/// steps (web `_CustomEndpointCard` parity). Check probes it with the chosen
/// API type and lists its models; Add saves it with the default model picked
/// from that list (typed when the endpoint lists none).
final class _CustomEndpointCard extends ConsumerStatefulWidget {
  const _CustomEndpointCard({required this.instanceId});

  final String instanceId;

  @override
  ConsumerState<_CustomEndpointCard> createState() =>
      _CustomEndpointCardState();
}

final class _CustomEndpointCardState
    extends ConsumerState<_CustomEndpointCard> {
  var _open = false;
  var _apiMode = customEndpointApiModes.first.$1;
  // Check and Add are enabled by the fields: rebuild on their edits.
  late final TextEditingController _name = TextEditingController()
    ..addListener(() => setState(() {}));
  late final TextEditingController _baseUrl = TextEditingController()
    ..addListener(() => setState(() {}));
  late final TextEditingController _apiKey = TextEditingController();
  late final TextEditingController _model = TextEditingController()
    ..addListener(() => setState(() {}));

  /// What Check found; null while on the first step.
  CustomEndpointProbe? _probe;

  /// The default model picked from [_probe]'s list.
  var _picked = '';
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _apiKey.dispose();
    _model.dispose();
    super.dispose();
  }

  ConnectionCards _cards() =>
      ref.read(connectionCardsProvider(widget.instanceId).notifier);

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final probe = await _cards().checkCustomEndpoint(
        name: _name.text.trim(),
        baseUrl: _baseUrl.text.trim(),
        apiKey: _apiKey.text,
        apiMode: _apiMode,
      );
      if (mounted) {
        setState(() {
          _probe = probe;
          _picked = probe.models.isEmpty
              ? ''
              : pickLargeAndSmall(probe.models).large ?? probe.models.first;
          _model.clear();
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _add(CustomEndpointProbe probe, String model) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _cards().addCustomEndpoint(
        name: _name.text.trim(),
        baseUrl: probe.resolvedBaseUrl,
        apiKey: _apiKey.text,
        apiMode: _apiMode,
        model: model,
        models: probe.models,
      );
      if (mounted) _close();
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  void _close() => setState(() {
    _open = false;
    _apiMode = customEndpointApiModes.first.$1;
    _probe = null;
    _picked = '';
    _error = null;
    _name.clear();
    _baseUrl.clear();
    _apiKey.clear();
    _model.clear();
  });

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    if (!_open) {
      return Align(
        alignment: Alignment.centerRight,
        child: YsButton.neutral(
          label: context.tr('Add a connection'),
          onPressed: () => setState(() => _open = true),
        ),
      );
    }
    final probe = _probe;
    final muted = YsType.small.flutter.copyWith(
      color: palette.contentMutedColor,
    );
    final model = probe == null
        ? ''
        : probe.models.isEmpty
        ? _model.text.trim()
        : _picked;
    final fields = probe == null
        ? <Widget>[
            YsField(
              label: context.tr('API type'),
              child: YsSelect(
                value: _apiMode,
                options: customEndpointApiModes,
                onChanged: (v) => setState(() => _apiMode = v),
                semanticLabel: context.tr('Endpoint API type'),
              ),
            ),
            YsField(
              label: context.tr('Name'),
              child: YsInputBox(
                controller: _name,
                placeholder: context.tr('My models'),
                semanticLabel: context.tr('Endpoint name'),
              ),
            ),
            YsField(
              label: context.tr('Base URL'),
              child: YsInputBox(
                controller: _baseUrl,
                placeholder: 'https://api.example.com/v1',
                semanticLabel: context.tr('Endpoint base URL'),
              ),
            ),
            YsField(
              label: context.tr('API key (optional)'),
              child: YsInputBox(
                controller: _apiKey,
                placeholder: 'sk-…',
                semanticLabel: context.tr('Endpoint API key'),
                obscure: true,
                onSubmitted: (_) {
                  if (!_busy &&
                      _name.text.trim().isNotEmpty &&
                      _baseUrl.text.trim().isNotEmpty) {
                    unawaited(_check());
                  }
                },
              ),
            ),
          ]
        : <Widget>[
            Text(
              '${customEndpointApiLabel(_apiMode)} · '
              '${probe.resolvedBaseUrl}',
              style: muted,
            ),
            Text(
              probe.models.isEmpty
                  ? context.tr(
                      'The endpoint lists no models: type the id of the one '
                      'to use.',
                    )
                  : probe.models.length == 1
                  ? context.tr('Found 1 model. Pick the default one.')
                  : context.tr('Found {count} models. Pick the default one.', {
                      'count': probe.models.length,
                    }),
              style: muted,
            ),
            if (probe.models.isEmpty)
              YsField(
                label: context.tr('Model'),
                child: YsInputBox(
                  controller: _model,
                  placeholder: context.tr('model id'),
                  semanticLabel: context.tr('Endpoint model'),
                ),
              )
            else
              YsField(
                label: context.tr('Default model'),
                child: YsSelect(
                  value: _picked,
                  options: [for (final id in probe.models) (id, id)],
                  onChanged: (v) => setState(() => _picked = v),
                  semanticLabel: context.tr('Endpoint default model'),
                ),
              ),
          ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.neutralAmbientColor,
        borderRadius: BorderRadius.circular(YsRadius.bubble),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.tr('Add a connection'),
              style: const YsTextStyle(
                15,
                20,
                YsWeight.semibold,
              ).flutter.copyWith(color: palette.contentColor),
            ),
            Text(
              probe == null
                  ? context.tr('Step 1 of 2 · Check the endpoint')
                  : context.tr('Step 2 of 2 · Choose the default model'),
              style: muted,
            ),
            for (final field in fields) ...[const SizedBox(height: 12), field],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: YsType.label.flutter.copyWith(
                  color: palette.primaryInkColor,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Spacer(),
                if (probe == null)
                  YsButton.neutral(
                    label: context.tr('Cancel'),
                    onPressed: _busy ? null : _close,
                  )
                else
                  YsButton.neutral(
                    label: context.tr('Back'),
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _probe = null;
                            _error = null;
                          }),
                  ),
                const SizedBox(width: 12),
                if (probe == null)
                  YsButton.primary(
                    label: _busy
                        ? context.tr('Checking…')
                        : context.tr('Check'),
                    onPressed:
                        _busy ||
                            _name.text.trim().isEmpty ||
                            _baseUrl.text.trim().isEmpty
                        ? null
                        : () => unawaited(_check()),
                  )
                else
                  YsButton.primary(
                    label: _busy ? context.tr('Adding…') : context.tr('Add'),
                    onPressed: _busy || model.isEmpty
                        ? null
                        : () => unawaited(_add(probe, model)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
