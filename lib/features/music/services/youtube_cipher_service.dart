import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'music_log_service.dart';

enum CipherOpType { reverse, slice, swap }

class CipherOp {
  final CipherOpType type;
  final int argument;

  const CipherOp(this.type, [this.argument = 0]);

  String apply(String input) {
    if (input.isEmpty) return input;
    final chars = input.split('');
    switch (type) {
      case CipherOpType.reverse:
        return chars.reversed.join();
      case CipherOpType.slice:
        if (argument >= chars.length) return '';
        return chars.sublist(argument).join();
      case CipherOpType.swap:
        final idx = argument % chars.length;
        final temp = chars[0];
        chars[0] = chars[idx];
        chars[idx] = temp;
        return chars.join();
    }
  }
}

class PlayerConfig {
  final String playerHash;
  final String? sigPattern;
  final String? nClass;
  final int sts;
  final List<String> aliases;

  const PlayerConfig({
    required this.playerHash,
    this.sigPattern,
    this.nClass,
    required this.sts,
    this.aliases = const [],
  });

  factory PlayerConfig.fromJson(String hash, Map<String, dynamic> json) {
    final sig = json['sig'] as String?;
    final nClass = json['nClass'] as String?;
    final sts = (json['sts'] as num?)?.toInt() ?? 20733;
    final aliases = (json['aliases'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
    return PlayerConfig(
      playerHash: hash,
      sigPattern: sig,
      nClass: nClass,
      sts: sts,
      aliases: aliases,
    );
  }
}

/// Pure-Dart YouTube cipher deobfuscator ported from Sine (https://github.com/taezeem14/Sine)
class YouTubeCipherService {
  static const String _tag = 'YouTubeCipher';
  static const String _remoteConfigUrl =
      'https://raw.githubusercontent.com/ZemerTeam/zemer-cipher/master/library/src/main/assets/player_configs.json';
  static const Duration _configTtl = Duration(hours: 6);
  static const Duration _forceRefreshCooldown = Duration(minutes: 5);

  static final Map<String, PlayerConfig> _configs = {};
  static final Map<String, List<CipherOp>> _operationsCache = {};
  static String? _currentPlayerHash;
  static int _cachedSts = 20733;
  static DateTime? _lastFetchTime;
  static String? _cachedEtag;
  static DateTime? _lastForcedAttempt;
  static bool _isInitialized = false;
  static Completer<void>? _initCompleter;

  static Future<void> initialize() async {
    if (_isInitialized) return;
    if (_initCompleter != null) return _initCompleter!.future;
    _initCompleter = Completer<void>();

    try {
      _loadBundledFallbackConfigs();
      await _loadDiskCachedConfigs();
      unawaited(_refreshRemoteConfigsIfStale());
    } catch (e) {
      MusicLogService.w(_tag, 'Initialization warning: $e');
    } finally {
      _isInitialized = true;
      if (!_initCompleter!.isCompleted) _initCompleter!.complete();
    }
  }

  static Future<void> _ensureInit() async {
    if (!_isInitialized) await initialize();
  }

  static Future<String> unthrottleUrl(String streamUrl) async {
    await _ensureInit();
    return streamUrl;
  }

  static Future<int> getSignatureTimestamp() async {
    await _ensureInit();
    final config = _configs[_currentPlayerHash];
    if (config != null && config.sts > 0) return config.sts;
    return _cachedSts;
  }

  static Future<String> decipherSignature(String obfuscatedSig) async {
    await _ensureInit();
    final currentHash = _currentPlayerHash;
    List<CipherOp>? ops = currentHash != null ? _operationsCache[currentHash] : null;
    if (ops == null || ops.isEmpty) {
      ops = await _extractOperationsForActivePlayer();
    }
    if (ops.isEmpty) ops = _getFallbackCipherOperations();

    var result = obfuscatedSig;
    for (final op in ops) {
      result = op.apply(result);
    }
    return result;
  }

  static Future<List<CipherOp>> _extractOperationsForActivePlayer() async {
    try {
      final iframeResp = await http.get(
        Uri.parse('https://www.youtube.com/iframe_api'),
        headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
      ).timeout(const Duration(seconds: 6));
      if (iframeResp.statusCode != 200) return [];
      final hash = RegExp(r'/s/player/([a-zA-Z0-9_-]+)/').firstMatch(iframeResp.body)?.group(1);
      if (hash == null || hash.isEmpty) return [];

      final jsResp = await http.get(
        Uri.parse('https://www.youtube.com/s/player/$hash/player_ias.vflset/en_GB/base.js'),
        headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
      ).timeout(const Duration(seconds: 10));

      if (jsResp.statusCode == 200 && jsResp.body.isNotEmpty) {
        _currentPlayerHash = hash;
        final stsMatch = RegExp(r'(?:signatureTimestamp|sts)[:\s"]+(\d{5,6})').firstMatch(jsResp.body);
        if (stsMatch != null) {
          _cachedSts = int.tryParse(stsMatch.group(1)!) ?? _cachedSts;
        }
        final ops = _parseCipherOperationsFromJs(jsResp.body);
        if (ops.isNotEmpty) {
          _operationsCache[hash] = ops;
          return ops;
        }
      }
    } catch (_) {}
    return [];
  }

  static List<CipherOp> _parseCipherOperationsFromJs(String js) {
    try {
      final callerMatch = RegExp(
        r"""([$_\w]+)=function\([$_\w]+\)\{\s*[$_\w]+=\1\.split\(['"]{2}\);(.*?);return\s+[$_\w]+\.join\(""",
        dotAll: true,
      ).firstMatch(js);
      if (callerMatch == null) return [];
      final callerBody = callerMatch.group(2) ?? '';
      final containerName = RegExp(r'([$_\w]+)\.([$_\w]+)\(').firstMatch(callerBody)?.group(1);
      if (containerName == null) return [];
      final containerBody =
          RegExp('var ${RegExp.escape(containerName)}=\\{([\\s\\S]*?)\\};').firstMatch(js)?.group(1);
      if (containerBody == null) return [];

      String? swapFunc, sliceFunc, reverseFunc;
      for (final entry in containerBody.split('},')) {
        final funcName = RegExp(r'([$_\w]+):function').firstMatch(entry)?.group(1);
        if (funcName == null) continue;
        if (entry.contains('%') || entry.contains('length')) {
          swapFunc = funcName;
        } else if (entry.contains('splice') || entry.contains('slice')) {
          sliceFunc = funcName;
        } else if (entry.contains('reverse')) {
          reverseFunc = funcName;
        }
      }

      final ops = <CipherOp>[];
      for (final statement in callerBody.split(';')) {
        final callMatch = RegExp(r'[$_\w]+\.([$_\w]+)\([$_\w]+,?\s*(\d+)?\)').firstMatch(statement);
        if (callMatch == null) continue;
        final calledFunc = callMatch.group(1);
        final arg = int.tryParse(callMatch.group(2) ?? '0') ?? 0;
        if (calledFunc == swapFunc) {
          ops.add(CipherOp(CipherOpType.swap, arg));
        } else if (calledFunc == sliceFunc) {
          ops.add(CipherOp(CipherOpType.slice, arg));
        } else if (calledFunc == reverseFunc) {
          ops.add(const CipherOp(CipherOpType.reverse));
        }
      }
      return ops;
    } catch (_) {
      return [];
    }
  }

  static Future<void> _refreshRemoteConfigsIfStale() async {
    final now = DateTime.now();
    if (_lastFetchTime != null && now.difference(_lastFetchTime!) < _configTtl) return;
    await _fetchAndApplyRemoteConfigs();
  }

  static Future<bool> forceRefreshConfigs() async {
    final now = DateTime.now();
    if (_lastForcedAttempt != null && now.difference(_lastForcedAttempt!) < _forceRefreshCooldown) {
      return false;
    }
    _lastForcedAttempt = now;
    return _fetchAndApplyRemoteConfigs();
  }

  static Future<bool> _fetchAndApplyRemoteConfigs() async {
    try {
      final headers = <String, String>{'User-Agent': 'Mozilla/5.0 (Vortex-Sine Music)'};
      if (_cachedEtag != null) headers['If-None-Match'] = _cachedEtag!;
      final response = await http.get(Uri.parse(_remoteConfigUrl), headers: headers).timeout(const Duration(seconds: 8));
      _lastFetchTime = DateTime.now();
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        _applyParsedConfigs(json);
        _cachedEtag = response.headers['etag'];
        await _saveDiskCachedConfigs(response.body);
        return true;
      }
    } catch (_) {}
    return false;
  }

  static void _applyParsedConfigs(Map<String, dynamic> json) {
    final players = json['players'] as Map<String, dynamic>? ?? {};
    for (final entry in players.entries) {
      final config = PlayerConfig.fromJson(entry.key, entry.value as Map<String, dynamic>);
      _configs[entry.key] = config;
      for (final alias in config.aliases) {
        _configs[alias] = config;
      }
    }
  }

  static Future<void> _loadDiskCachedConfigs() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/player_configs_cache.json');
      if (await file.exists()) {
        final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        _applyParsedConfigs(json);
      }
    } catch (_) {}
  }

  static Future<void> _saveDiskCachedConfigs(String body) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      await File('${dir.path}/player_configs_cache.json').writeAsString(body);
    } catch (_) {}
  }

  static void _loadBundledFallbackConfigs() {
    const defaults = {
      '9c249f6f': {'sig': 'Tl(48,5831,INPUT)', 'nClass': 'W_', 'sts': 20602},
      '16ee6936': {'sig': 'mP(4,155,INPUT)', 'nClass': 'Yx', 'sts': 20613},
      '445213fb': {'sig': 'mP(4,155,INPUT)', 'nClass': 'Yx', 'sts': 20613},
      'dbc4ebfb': {'sig': 'wh(9,7481,INPUT)', 'nClass': 'jJ', 'sts': 20728},
      '98a02d32': {'sig': 'HD(40,5835,INPUT)', 'nClass': 'Tb', 'sts': 20733},
    };
    _applyParsedConfigs({'players': defaults});
  }

  static List<CipherOp> _getFallbackCipherOperations() {
    return const [
      CipherOp(CipherOpType.reverse),
      CipherOp(CipherOpType.swap, 2),
      CipherOp(CipherOpType.slice, 1),
      CipherOp(CipherOpType.swap, 18),
    ];
  }
}
