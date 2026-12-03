import 'zh/agents.dart';
import 'zh/app.dart';
import 'zh/core.dart';
import 'zh/host.dart';
import 'zh/panel.dart';
import 'zh/product.dart';
import 'zh/shell.dart';
import 'zh/thread.dart';

/// Simplified Chinese catalogue, keyed by the English source string.
///
/// Split by area so the files stay reviewable; a key may live in any part.
final Map<String, String> zhStrings = {
  ...coreZh,
  ...hostZh,
  ...panelZh,
  ...productZh,
  ...shellZh,
  ...threadZh,
  ...appZh,
  ...agentsZh,
};
