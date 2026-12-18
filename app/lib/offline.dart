import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// رقم فريد بيتولد على الجهاز: للطابور ولسجل الزيارة (client_id)
String newLocalId([String prefix = 'op']) {
  final r = Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  return '$prefix-${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
}

/// كاش القراية: كل رد GET ناجح بيتخزن على الجهاز، ولو مفيش نت بنفتح منه.
/// مفتاح كل حاجة مربوط بصاحب الحساب، والخروج بيمسح كاش الحساب ده.
class OfflineCache {
  OfflineCache(this._prefs, this.userId);

  final SharedPreferences _prefs;
  final String userId;

  String _key(String path) => 'cache:$userId:$path';

  Future<void> put(String path, Map<String, dynamic> data, [int gen = 0]) async {
    try {
      await _prefs.setString(
        _key(path),
        jsonEncode({'at': DateTime.now().toIso8601String(), 'gen': gen, 'data': data}),
      );
    } catch (_) {
      // الكاش مش حرج: لو فشل التخزين بنكمل عادي
    }
  }

  /// جيل الكاش اللي اتخزنت فيه القراية دي (null يعني مش معروف/قديم)
  int? genOf(String path) {
    final raw = _prefs.getString(_key(path));
    if (raw == null) return null;
    try {
      final m = (jsonDecode(raw) as Map).cast<String, dynamic>();
      final g = m['gen'];
      return g is int ? g : null;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? get(String path) {
    final raw = _prefs.getString(_key(path));
    if (raw == null) return null;
    try {
      final m = (jsonDecode(raw) as Map).cast<String, dynamic>();
      final data = m['data'];
      return data is Map ? data.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }

  DateTime? at(String path) {
    final raw = _prefs.getString(_key(path));
    if (raw == null) return null;
    try {
      final m = (jsonDecode(raw) as Map).cast<String, dynamic>();
      return DateTime.tryParse('${m['at'] ?? ''}');
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    final mine = _prefs.getKeys().where((k) => k.startsWith('cache:$userId:')).toList();
    for (final k in mine) {
      await _prefs.remove(k);
    }
  }
}

enum OpState { pending, rejected }

/// عملية مستنية تترفع
class PendingOp {
  PendingOp({
    required this.id,
    required this.method,
    required this.path,
    required this.body,
    required this.label,
    required this.createdAt,
    this.state = OpState.pending,
    this.error,
  });

  final String id;
  final String method;
  final String path;
  final Map<String, dynamic> body;

  /// وصف قصير يظهر للمستخدم: «افتقاد شقة ٣» / «حضور النهاردة»
  final String label;
  final DateTime createdAt;
  OpState state;
  String? error;

  Map<String, dynamic> toJson() => {
        'id': id,
        'method': method,
        'path': path,
        'body': body,
        'label': label,
        'created_at': createdAt.toIso8601String(),
        'state': state.name,
        'error': error,
      };

  static PendingOp? fromJson(Map<String, dynamic> m) {
    final id = '${m['id'] ?? ''}';
    final path = '${m['path'] ?? ''}';
    if (id.isEmpty || path.isEmpty) return null;
    return PendingOp(
      id: id,
      method: '${m['method'] ?? 'POST'}',
      path: path,
      body: (m['body'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{},
      label: '${m['label'] ?? ''}',
      createdAt: DateTime.tryParse('${m['created_at'] ?? ''}') ?? DateTime.now(),
      state: '${m['state']}' == 'rejected' ? OpState.rejected : OpState.pending,
      error: m['error'] as String?,
    );
  }
}

/// طابور الكتابة: أي حاجة اتسجلت وانت مفيش نت بتتحفظ هنا وتترفع لوحدها.
class Outbox extends ChangeNotifier {
  Outbox(this._prefs, this.userId, this._api);

  final SharedPreferences _prefs;
  final String userId;
  final Api _api;

  static const _retryEvery = Duration(seconds: 30);

  List<PendingOp> _ops = const [];
  Timer? _timer;
  bool _flushing = false;
  DateTime? _lastFlush;

  List<PendingOp> get all => List.unmodifiable(_ops);
  List<PendingOp> get pending => _ops.where((o) => o.state == OpState.pending).toList();
  List<PendingOp> get rejected => _ops.where((o) => o.state == OpState.rejected).toList();
  int get pendingCount => pending.length;
  int get rejectedCount => rejected.length;
  bool get isEmpty => _ops.isEmpty;
  bool get flushing => _flushing;
  DateTime? get lastFlush => _lastFlush;

  String get _key => 'outbox:$userId';

  Future<void> load() async {
    final raw = _prefs.getString(_key);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        _ops = list
            .whereType<Map>()
            .map((e) => PendingOp.fromJson(e.cast<String, dynamic>()))
            .whereType<PendingOp>()
            .toList();
      } catch (_) {
        _ops = const [];
      }
    }
    notifyListeners();
    _syncTimer();
  }

  Future<void> _save() async {
    try {
      await _prefs.setString(_key, jsonEncode(_ops.map((o) => o.toJson()).toList()));
    } catch (_) {
      // لو التخزين فشل، الطابور بيفضل في الذاكرة وبيترفع في الجلسة دي
    }
  }

  Future<void> add(PendingOp op) async {
    _ops = [..._ops, op];
    await _save();
    notifyListeners();
    _syncTimer();
  }

  Future<void> remove(String id) async {
    _ops = _ops.where((o) => o.id != id).toList();
    await _save();
    notifyListeners();
    _syncTimer();
  }

  /// المرفوضة ترجع طابور تاني لما المستخدم يدوس «جرّب تاني»
  Future<void> retry(String id) async {
    for (final op in _ops) {
      if (op.id == id) {
        op.state = OpState.pending;
        op.error = null;
      }
    }
    await _save();
    notifyListeners();
    await flush();
  }

  void _syncTimer() {
    final needed = pendingCount > 0 && _api.token != null;
    if (needed && _timer == null) {
      _timer = Timer.periodic(_retryEvery, (_) => flush());
    } else if (!needed && _timer != null) {
      _timer!.cancel();
      _timer = null;
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// بيرفع اللي في الطابور بالترتيب. أول عملية ترجع «مفيش نت» بيوقف ويحاول تاني بعدين.
  Future<void> flush() async {
    if (_flushing || _api.token == null) return;
    final queue = pending;
    if (queue.isEmpty) {
      _syncTimer();
      return;
    }
    _flushing = true;
    notifyListeners();
    var changed = false;
    try {
      for (final op in queue) {
        try {
          await _api.sendRaw(op.method, op.path, op.body);
          _ops = _ops.where((o) => o.id != op.id).toList();
          changed = true;
        } on ApiException catch (e) {
          if (e.code == 'network') {
            break; // لسه مفيش نت — نسيب الباقي زي ما هو
          }
          op.state = OpState.rejected;
          op.error = e.message;
          changed = true;
        } catch (_) {
          break;
        }
      }
      _lastFlush = DateTime.now();
    } finally {
      _flushing = false;
      if (changed) await _save();
      notifyListeners();
      _syncTimer();
    }
  }
}
