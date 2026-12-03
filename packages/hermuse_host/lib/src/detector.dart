// Private fields with public constructor params need explicit initializers.
// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hermes_client/hermes_client.dart'
    show hermesVersionOf, hermesVersionSupported, supportedHermesVersions;

import 'host_environment.dart';
import 'install_journal.dart';
import 'managed_runtime.dart';

/// An existing Hermes install found on this machine.
final class DetectedHermes {
  const DetectedHermes({
    required this.executable,
    required this.version,
    required this.home,
    this.managed = false,
    this.windows = false,
    this.gitBash,
  });

  /// Absolute path of the `hermes` launcher that answered `--version`.
  final String executable;

  /// The `--version` first line, e.g.
  /// `Hermes Agent v0.23.6 (2026.9.24) · upstream a6d60eda`.
  final String version;

  /// The `HERMES_HOME` the install uses (env or platform default).
  final String home;

  /// Whether [executable] is the launcher of the runtime Hermuse installed
  /// ([ManagedRuntime.launcher], POSIX) rather than an install the user
  /// made. Always false on Windows, where `install.ps1` has no private
  /// runtime.
  final bool managed;

  /// Whether this is a Windows install (`install.ps1` layout).
  final bool windows;

  /// Windows: the `bash.exe` of the PortableGit `install.ps1` stages in the
  /// `pm` store (`<home>\tools\git-<version>-win32-<arch>`, see
  /// [runtimeEnvironment]), else null.
  final String? gitBash;

  /// The release [version] names (`0.23.6`, `0.24.0rc1`, …), or null when
  /// the line carries none.
  String? get semver => hermesVersionOf(version);

  /// Whether [semver] is within [supportedHermesVersions]. An incompatible
  /// install is reported to the user and never modified.
  bool get compatible => hermesVersionSupported(version);

  /// Entries a child process of this install needs over [hostEnvironment]
  /// ([host] defaults to it).
  ///
  /// POSIX: a managed install reaches its launcher, Node and uv through
  /// [ManagedRuntime.binDirs] ahead of the host `PATH` (the real `HOME` is
  /// kept); an install the user made runs with the host environment as is.
  ///
  /// Windows: `install.ps1` records its launchers in the user's registry
  /// environment, which a process started before the install (this app,
  /// when it ran the install itself) does not see. Children get the
  /// `<home>\bin` launchers ahead of the host `Path`, the PortableGit `cmd`
  /// directory (derived from [gitBash]) after it, `HERMES_GIT_BASH_PATH` =
  /// [gitBash] and `PYTHONUTF8=1`, each unless the host already sets it.
  Map<String, String> runtimeEnvironment([Map<String, String>? host]) {
    if (windows) return _windowsEnvironment(host ?? hostEnvironment());
    if (!managed) return const {};
    final hostPath = (host ?? hostEnvironment())['PATH'];
    return {'PATH': ManagedRuntime(home).prefixPath(hostPath)};
  }

  /// The PortableGit `cmd` directory of the tree holding [bash]
  /// (`<root>\usr\bin\bash.exe` or `<root>\bin\bash.exe`), or null.
  static String? _gitCmdDir(String bash) {
    final lower = bash.toLowerCase();
    for (final suffix in [r'\usr\bin\bash.exe', r'\bin\bash.exe']) {
      if (lower.endsWith(suffix)) {
        return '${bash.substring(0, bash.length - suffix.length)}\\cmd';
      }
    }
    return null;
  }

  Map<String, String> _windowsEnvironment(Map<String, String> host) {
    // Windows names are case-insensitive: keep the host's spelling (`Path`)
    // so the merged environment holds a single entry.
    String nameOf(String name) => host.keys.firstWhere(
      (key) => key.toUpperCase() == name,
      orElse: () => name,
    );
    final pathName = nameOf('PATH');
    final entries = <String>[];
    final seen = <String>{};
    void add(String entry) {
      final trimmed = entry.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed.toLowerCase())) {
        entries.add(trimmed);
      }
    }

    add('$home\\bin');
    (host[pathName] ?? '').split(';').forEach(add);
    final bash = gitBash;
    final gitCmd = bash == null ? null : _gitCmdDir(bash);
    if (gitCmd != null) add(gitCmd);
    final gitBashName = nameOf('HERMES_GIT_BASH_PATH');
    final utf8Name = nameOf('PYTHONUTF8');
    return {
      pathName: entries.join(';'),
      if (bash != null && (host[gitBashName] ?? '').isEmpty) gitBashName: bash,
      if (!host.containsKey(utf8Name)) utf8Name: '1',
    };
  }
}

/// Finds an existing Hermes install; an existing install is reused, never
/// duplicated.
///
/// Lookup order: explicit [hermesHome]/PATH environment, then the runtime
/// Hermuse installed (`<HERMES_HOME>/runtime/.local/bin/hermes`, see
/// [ManagedRuntime]) and `~/.local/bin/hermes` (POSIX),
/// `%LOCALAPPDATA%\hermes\bin\hermes.exe` with the `.cmd` relocatable-venv
/// fallback (Windows, matching `hermes_cli/_launchers.py` in the `products`
/// stage of `install.ps1`), then a `hermes` lookup on PATH. A candidate only
/// counts when `hermes --version` exits 0, and nothing counts while the
/// install journal reports an app-owned install of this home that is not
/// finished: its launcher may already answer, but the install is partial.
///
/// All platform access goes through injectable callbacks so tests can fake a
/// filesystem; production call sites use [HermesDetector.system].
final class HermesDetector {
  HermesDetector({
    required bool isWindows,
    required Map<String, String> environment,
    required String homeDirectory,
    required Future<bool> Function(String path) fileExists,
    required Future<ProcessResult> Function(
      String executable,
      List<String> args,
    )
    runVersion,
    required Future<String?> Function(String name) which,
    Future<String?> Function(String path)? readText,
    Future<InstallJournal?> Function()? readInstallJournal,
  }) : _isWindows = isWindows,
       _environment = environment,
       _homeDirectory = homeDirectory,
       _fileExists = fileExists,
       _runVersion = runVersion,
       _which = which,
       _readText = readText,
       _readInstallJournal = readInstallJournal;

  /// Production detector on the current platform, in the [hostEnvironment].
  /// [installJournalPath] is where the app keeps its [InstallJournal].
  factory HermesDetector.system({String? installJournalPath}) {
    final environment = hostEnvironment();
    return HermesDetector(
      isWindows: Platform.isWindows,
      environment: environment,
      homeDirectory: environment['HOME'] ?? environment['USERPROFILE'] ?? '',
      fileExists: (path) => File(path).exists(),
      runVersion: (executable, args) => Process.run(
        executable,
        args,
        includeParentEnvironment: false,
        environment: environment,
      ),
      which: (name) => _whichOnPath(name, environment),
      readText: (path) async {
        try {
          return await File(path).readAsString();
        } on FileSystemException {
          return null;
        }
      },
      readInstallJournal: installJournalPath == null
          ? null
          : () => InstallJournal.read(installJournalPath),
    );
  }

  final bool _isWindows;
  final Map<String, String> _environment;
  final String _homeDirectory;
  final Future<bool> Function(String path) _fileExists;
  final Future<ProcessResult> Function(String, List<String>) _runVersion;
  final Future<String?> Function(String) _which;
  final Future<String?> Function(String)? _readText;
  final Future<InstallJournal?> Function()? _readInstallJournal;

  /// Home directory Hermes uses: `$HERMES_HOME`, else `~/.hermes` (POSIX) or
  /// `%LOCALAPPDATA%\hermes` (Windows, per the `install.ps1` defaults).
  String get hermesHome {
    final fromEnv = _environment['HERMES_HOME'];
    if (fromEnv != null && fromEnv.trim().isNotEmpty) return fromEnv;
    if (_isWindows) {
      final localAppData = _environment['LOCALAPPDATA'];
      if (localAppData != null && localAppData.isNotEmpty) {
        return '$localAppData\\hermes';
      }
    }
    final sep = _isWindows ? '\\' : '/';
    return '$_homeDirectory$sep.hermes';
  }

  String _join(String a, String b) => _isWindows ? '$a\\$b' : '$a/$b';

  /// Candidate launcher paths before PATH lookup.
  Future<List<String>> _candidates() async {
    final candidates = <String>[];
    if (_isWindows) {
      final bin = _join(hermesHome, 'bin');
      candidates.add(_join(bin, 'hermes.exe'));
      candidates.add(_join(bin, 'hermes.cmd'));
    } else {
      candidates.add(ManagedRuntime(hermesHome).launcher);
      candidates.add(_join(_join(_homeDirectory, '.local'), 'bin/hermes'));
    }
    final onPath = await _which('hermes');
    if (onPath != null && !candidates.contains(onPath)) {
      candidates.add(onPath);
    }
    return candidates;
  }

  /// Returns the first candidate whose `hermes --version` exits 0, else
  /// null — also null while an app-owned install of [hermesHome] is
  /// unfinished (the install flow resumes it).
  Future<DetectedHermes?> detect() async {
    if (await _installUnfinished()) return null;
    final managedLauncher = _isWindows
        ? null
        : ManagedRuntime(hermesHome).launcher;
    for (final candidate in await _candidates()) {
      if (!await _fileExists(candidate)) continue;
      final version = await _readVersion(candidate);
      if (version != null) {
        return DetectedHermes(
          executable: candidate,
          version: version,
          home: hermesHome,
          managed: candidate == managedLauncher,
          windows: _isWindows,
          gitBash: _isWindows ? await _portableGitBash() : null,
        );
      }
    }
    return null;
  }

  /// Windows: the `bash.exe` of the PortableGit `install.ps1` stages in the
  /// `pm` store — `<HERMES_RUNTIME_DIR>` or `<hermesHome>\tools`, the
  /// `git` entry `facts.json` names there (the same lookup `pm` makes in
  /// `pm/shell.py::_staged_bash`) — or of the `<hermesHome>\git` layout of
  /// older installers; null when neither exists.
  Future<String?> _portableGitBash() async {
    final configured = _environment['HERMES_RUNTIME_DIR']?.trim();
    final store = configured == null || configured.isEmpty
        ? _join(hermesHome, 'tools')
        : configured;
    final entry = await _gitStoreEntry(store);
    final roots = [
      if (entry != null) _join(store, entry),
      _join(hermesHome, 'git'),
    ];
    for (final root in roots) {
      for (final bash in [
        _join(root, 'usr\\bin\\bash.exe'),
        _join(root, 'bin\\bash.exe'),
      ]) {
        if (await _fileExists(bash)) return bash;
      }
    }
    return null;
  }

  /// The `git` entry name `pm` recorded in `<store>\facts.json`, or null.
  Future<String?> _gitStoreEntry(String store) async {
    final read = _readText;
    if (read == null) return null;
    try {
      final content = await read(_join(store, 'facts.json'));
      if (content == null) return null;
      final facts = jsonDecode(content);
      if (facts is! Map) return null;
      final packages = facts['packages'];
      if (packages is! Map) return null;
      final git = packages['git'];
      if (git is! Map) return null;
      final entry = git['entry'];
      return entry is String && entry.isNotEmpty ? entry : null;
    } on FormatException {
      return null;
    }
  }

  /// Whether the journal records an unfinished install of [hermesHome]. An
  /// unreadable journal counts as unfinished: the state of that install is
  /// unknown, so its launcher must not be adopted (the installer then
  /// reports the journal error).
  Future<bool> _installUnfinished() async {
    final read = _readInstallJournal;
    if (read == null) return false;
    try {
      final journal = await read();
      return journal != null &&
          !journal.finished &&
          journal.hermesHome == hermesHome;
    } on FormatException {
      return true;
    } on FileSystemException {
      return true;
    }
  }

  /// Runs `<candidate> --version`; returns the trimmed first stdout line, or
  /// null when the spawn fails, times out, or exits non-zero.
  Future<String?> _readVersion(String candidate) async {
    try {
      final result = await _runVersion(candidate, const [
        '--version',
      ]).timeout(const Duration(seconds: 10));
      if (result.exitCode != 0) return null;
      final firstLine = '${result.stdout}'.split('\n').first.trim();
      return firstLine.isEmpty ? null : firstLine;
    } on TimeoutException {
      return null;
    } on ProcessException {
      return null;
    }
  }

  static Future<String?> _whichOnPath(
    String name,
    Map<String, String> environment,
  ) async {
    final pathEnv = environment['PATH'] ?? environment['Path'] ?? '';
    final extensions = Platform.isWindows
        ? (environment['PATHEXT'] ?? '.EXE;.CMD;.BAT')
              .split(';')
              .where((e) => e.isNotEmpty)
              .toList()
        : const [''];
    for (final dir in pathEnv.split(Platform.isWindows ? ';' : ':')) {
      if (dir.isEmpty) continue;
      for (final ext in extensions) {
        final candidate = Platform.isWindows
            ? '$dir\\$name$ext'
            : '$dir/$name$ext';
        if (await File(candidate).exists()) return candidate;
      }
    }
    return null;
  }
}
