import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hermuse_update/hermuse_update.dart';
import 'package:yellow_stick_ui/yellow_stick_ui.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import '../l10n/hermuse_localizations.dart';
import '../platform/open_url.dart';

/// Update prompt over the releases feed: what is new, which file to fetch,
/// how to install it on this platform. Download-only, never auto-install:
/// Linux `.deb` needs APT, the AppImage a file swap, macOS a `.dmg` drag,
/// Windows an Inno Setup run, mobile the store listing.
final class AppUpdateDialog extends StatelessWidget {
  const AppUpdateDialog({
    required this.check,
    required this.platform,
    required this.onClose,
    required this.onDismissVersion,
    super.key,
  });

  final UpdateCheck check;
  final AppPlatform platform;
  final VoidCallback onClose;

  /// "Skip this version": persisted per tag, never shown again.
  final VoidCallback onDismissVersion;

  String _installHint(BuildContext context) => switch (platform) {
    AppPlatform.android => context.tr('Install it from the store listing.'),
    AppPlatform.ios => context.tr('Install it from the App Store listing.'),
    AppPlatform.linuxDeb => context.tr(
      'Install the newer .deb the same way '
      '(`sudo apt-get install ./file.deb`).',
    ),
    AppPlatform.linuxAppImage => context.tr(
      'Replace the AppImage file with the newer one.',
    ),
    AppPlatform.macos => context.tr(
      'Open the .dmg and drag Hermuse Agent to Applications.',
    ),
    AppPlatform.windows => context.tr(
      'Run the Setup.exe; it installs for the current user.',
    ),
  };

  String get _size {
    final bytes = check.asset?.sizeBytes ?? 0;
    if (bytes <= 0) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final palette = YsTheme.of(context);
    final release = check.release!;
    final asset = check.asset!;
    final size = _size;
    final file = '${asset.name}${size.isEmpty ? '' : ' ($size)'}';
    return YsDialog(
      title: context.tr('Hermuse Agent {version} available', {
        'version': release.version,
      }),
      onClose: onClose,
      actions: [
        YsButton.neutral(label: context.tr('Later'), onPressed: onClose),
        YsButton.primary(
          label: context.tr('Download'),
          onPressed: () => unawaited(openExternalUrl(asset.downloadUrl)),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('You run {current} on {platform}; {file} is ready.', {
              'current': check.current,
              'platform': platform.label,
              'file': file,
            }),
            style: YsType.small.flutter.copyWith(color: palette.contentColor),
          ),
          const SizedBox(height: 8),
          Text(
            _installHint(context),
            style: YsType.small.flutter.copyWith(
              color: palette.contentMutedColor,
            ),
          ),
          if (asset.sha256 != null) ...[
            const SizedBox(height: 8),
            Text(
              'SHA-256: ${asset.sha256}',
              style: YsType.caption.flutter.copyWith(
                color: palette.contentMutedColor,
              ),
            ),
          ],
          if (release.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              release.notes.trim(),
              style: YsType.small.flutter.copyWith(
                color: palette.contentMutedColor,
              ),
            ),
          ],
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () {
              onDismissVersion();
              onClose();
            },
            child: Text(
              context.tr('Skip this version'),
              style: YsType.small.flutter.copyWith(
                color: palette.contentMutedColor,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
