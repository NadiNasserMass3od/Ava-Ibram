import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';
import 'offline.dart';

/// الجلسة: التوكن وبيانات المستخدم بس. مفيش أي بيانات مخدومين محفوظة على الجهاز.
/// الخروج بيمسح كل حاجة، عشان لما يدخل حساب تاني مايفضلش أي أثر من الأول.
class Session extends ChangeNotifier {
  Session._(this._prefs);

  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';

  final SharedPreferences _prefs;
  final Api api = Api();
  User? user;

  OfflineCache? _cache;
  Outbox? outbox;

  OfflineCache? get cache => _cache;

  bool get isLoggedIn => user != null;

  static Future<Session> load() async {
    final prefs = await SharedPreferences.getInstance();
    final session = Session._(prefs);
    final token = prefs.getString(_tokenKey);
    final raw = prefs.getString(_userKey);
    if (token != null && token.isNotEmpty && raw != null) {
      try {
        session.api.token = token;
        session.user = User.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());
        await session._attachOffline();
        await session._prefetch();
      } catch (_) {
        await session.signOut();
      }
    }
    return session;
  }

  Future<void> signIn(String username, String password) async {
    final res = await api.post('/api/login', {'username': username.trim(), 'password': password});
    await _apply(res);
  }

  /// بعد تعديل بياناتي (الاسم/اليوزرنيم/التليفون): بنحدّث المستخدم المحفوظ
  Future<void> applyUser(Map<String, dynamic> json) async {
    final next = User.fromJson(json);
    user = next;
    await _prefs.setString(_userKey, jsonEncode(json));
    notifyListeners();
  }

  /// بعد تغيير كلمة السر السيرفر بيرجّع توكن جديد
  Future<void> applyAuthResponse(Map<String, dynamic> res) async => _apply(res);

  Future<void> _apply(Map<String, dynamic> res) async {
    final token = '${res['token']}';
    final user = User.fromJson((res['user'] as Map).cast<String, dynamic>());
    api.token = token;
    this.user = user;
    await _prefs.setString(_tokenKey, token);
    await _prefs.setString(_userKey, jsonEncode(res['user']));
    await _attachOffline();
    // بننزّل بيانات الخدمة مرة واحدة قبل ما الشاشات تفتح، عشان كل مسار يتطلب مرة واحدة بس
    await _prefetch();
    notifyListeners();
  }

  /// كاش القراية وطابور الكتابة بيتظبطوا على صاحب الحساب،
  /// والطابور اللي اتسجل وانت مفيش نت بيترفع أول ما الجلسة تفتح
  Future<void> _attachOffline() async {
    final id = user?.id ?? '';
    if (id.isEmpty) return;
    _cache = OfflineCache(_prefs, id);
    final box = Outbox(_prefs, id, api);
    await box.load();
    outbox = box;
    api.cache = _cache;
    api.outbox = box;
    await box.flush();
  }

  /// كل البيانات اللي التطبيق محتاجها، مرة واحدة بعد الدخول وانت على النت.
  /// بعد كده الشاشات بتقرأ من الكاش على طول، والطلب بيحصل بس لو الكاش قديم.
  List<String> _prefetchPaths() {
    final role = user?.role ?? 'servant';
    if (role == 'owner' || role == 'service_admin') {
      return const [
        '/api/me',
        '/api/owner/overview',
        '/api/owner/report',
        '/api/owner/branches',
      ];
    }
    if (role == 'branch_admin') {
      return const [
        '/api/me',
        '/api/home',
        '/api/admin/servants',
        '/api/admin/campaigns',
        '/api/admin/places',
        '/api/admin/report',
        '/api/admin/visits?limit=200',
        '/api/admin/attendance/days',
        '/api/admin/birthdays',
      ];
    }
    return const [
      '/api/me',
      '/api/home',
      '/api/campaigns',
      '/api/places',
    ];
  }

  Future<void> _prefetch() async {
    try {
      await api.prefetchAll(_prefetchPaths());
    } catch (_) {
      // مفيش نت؟ الشاشات هتقرأ من الكاش
    }
  }

  Future<void> signOut() async {
    // كاش الحساب بيتمسح مع الخروج، والطابور بيفضل محفوظ باسم صاحبه
    // عشان لو رجع دخل بنفس الحساب يكمّل رفع اللي كان مستني
    outbox?.stop();
    await _cache?.clear();
    outbox = null;
    _cache = null;
    api.cache = null;
    api.outbox = null;
    api.token = null;
    user = null;
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_userKey);
    notifyListeners();
  }
}
