import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'offline.dart';

class ApiException implements Exception {
  ApiException(this.status, this.code, [this.body]);
  final int status;
  final String code;
  /// جسم الرد كامل — بعض الأخطاء بترجّع بيانات معاها (زي الإحداثيات القديمة والجديدة)
  final Map<String, dynamic>? body;

  String get message {
    switch (code) {
      case 'invalid_credentials':
        return 'اليوزر أو كلمة السر غلط';
      case 'password_change_required':
        return 'لازم تغيّر كلمة السر الأول';
      case 'campaign_closed':
        return 'الافتقاد اتقفلت، ماينفعش تتسجل زيارة';
      case 'campaign_ended':
        return 'الافتقاد خلص تاريخه، كلّم أمين الفرع يمدده';
      case 'not_found':
        return 'مفيش بيانات للطلب ده';
      case 'unauthorized':
        return 'الجلسة خلصت، ادخل تاني';
      case 'weak_password':
        return 'كلمة السر الجديدة لازم ٨ حروف على الأقل';
      case 'not_assigned':
        return 'المكان ده مش مسند لحد';
      case 'network':
        return 'مفيش نت أو السيرفر مش شغال';
      case 'server_error':
        return 'السيرفر رجع خطأ داخلي (500). جرّب تاني، ولو اتكرر قولنا.';
      case 'bad_request':
        return 'الطلب ناقص بيانات';
      case 'bad_location':
        return 'الإحداثيات مش صحيحة';
      case 'missing_client_id':
        return 'الطلب ناقص رقم الزيارة، جرّب تاني';
      case 'forbidden':
        return 'مالكش صلاحية للعملية دي';
      case 'location_exists':
        return 'المكان ده عليه موقع محفوظ بالفعل';
      case 'nothing_to_restore':
        return 'مفيش موقع قديم نرجع له';
      case 'servant_only':
        return 'إضافة المخدومين من حق الخادم المسؤول عن المكان';
      case 'username_taken':
        return 'اليوزر ده مستخدم قبل كده';
      case 'location_off':
        return 'خدمة الموقع مقفولة في الموبايل. افتحها وجرب تاني';
      case 'location_denied':
        return 'محتاج إذن الموقع عشان أحفظ مكان الشقة';
      default:
        // بنوري الكود عشان لو حصلت مشكلة نعرف سببها بالظبط
        return status > 0 ? 'حصلت مشكلة ($code $status)' : 'حصلت مشكلة، جرّب تاني';
    }
  }

  @override
  String toString() => 'ApiException($status, $code)';
}

class Api {
  Api({this.token});

  String? token;

  /// كاش القراية والطابور: بيتظبطوا بعد الدخول (Session)
  OfflineCache? cache;
  Outbox? outbox;

  /// بيتغير كل مرة نستخدم كاش أو الطابور بيتحرك، عشان البانر يتحدث
  final ValueNotifier<int> syncTick = ValueNotifier<int>(0);

  /// آخر قراية جت من الكاش (يعني مفيش نت)
  bool servedFromCache = false;
  DateTime? cacheAt;

  /// كام طلب GET راح للسيرفر من أول ما التطبيق فتح (للقياس والاختبار)
  int networkReads = 0;

  /// الكاش الطازج: لو البيانات محفوظة من أقل من كده، الشاشة بتقرأ من الكاش
  /// من غير أي طلب للسيرفر. التحديث بيحصل مرة عند فتح الشاشة بالكتير.
  static const Duration freshWindow = Duration(seconds: 45);

  /// بينزّل بيانات الخدمة كلها مرة واحدة بعد الدخول (prefetch)
  final ValueNotifier<bool> prefetching = ValueNotifier<bool>(false);

  /// سياق المالك وهو بيتصفح فرع: أي طلب إداري بيتبعت بالفرع/القسم المختار
  String? ctxBranchId;
  String? ctxSection;

  final http.Client _client = http.Client();

  static bool _scoped(String path) =>
      path.startsWith('/api/admin') ||
      path.startsWith('/api/assignments') ||
      path.startsWith('/api/places') ||
      path.startsWith('/api/servants') ||
      path.startsWith('/api/campaigns');

  Uri _uri(String path) {
    final base = Uri.parse('${AppConfig.apiBase}$path');
    if (!_scoped(path)) return base;
    final extra = <String, String>{
      if (ctxBranchId != null && ctxBranchId!.isNotEmpty) 'branch_id': ctxBranchId!,
      if (ctxSection != null && ctxSection!.isNotEmpty) 'section': ctxSection!,
    };
    if (extra.isEmpty) return base;
    return base.replace(queryParameters: {...base.queryParameters, ...extra});
  }

  /// طلبات شغالة دلوقتي: لو نفس المسار اتطلب تاني وهو في الطريق، بنستنى نفس الطلب
  /// بدل ما نعمل ريكوست تاني (ده اللي بيمنع تكرار الطلب وقت الـprefetch)
  final Map<String, Future<Map<String, dynamic>>> _inflight = {};

  /// رقم جيل الكاش: بيزيد مع أي كتابة ناجحة أو ريفريش يدوي، فأي قراية اتخزنت
  /// قبل كده بتبقى قديمة ومابتتقدمش للشاشة تاني (بدل ما نستنى الـ٤٥ ثانية).
  int _cacheGen = 0;

  /// بيتنادى من زرار الريفريش اليدوي: القراية الجاية تروح للسيرفر بجد
  void invalidateReads() {
    _cacheGen++;
    syncTick.value++;
  }

  /// القراية: الكاش الطازج الأول (من غير طلب)، وبعد كده السيرفر، ولو مفيش نت الكاش
  Future<Map<String, dynamic>> get(String path, {Duration? freshFor}) async {
    final window = freshFor ?? freshWindow;
    if (window > Duration.zero) {
      final cachedNow = cache?.get(path);
      final at = cache?.at(path);
      if (cachedNow != null &&
          at != null &&
          cache?.genOf(path) == _cacheGen &&
          DateTime.now().difference(at) < window) {
        servedFromCache = false;
        cacheAt = at;
        return cachedNow;
      }
    }
    final running = _inflight[path];
    if (running != null) return running;
    final fut = _getNetwork(path);
    _inflight[path] = fut;
    try {
      return await fut;
    } finally {
      _inflight.remove(path);
    }
  }

  Future<Map<String, dynamic>> _getNetwork(String path) async {
    try {
      final data = await _send('GET', path);
      networkReads++;
      servedFromCache = false;
      cacheAt = null;
      await cache?.put(path, data, _cacheGen);
      syncTick.value++;
      return data;
    } on ApiException catch (e) {
      if (e.code != 'network') rethrow;
      final cached = cache?.get(path);
      if (cached == null) rethrow;
      servedFromCache = true;
      cacheAt = cache?.at(path);
      syncTick.value++;
      return cached;
    }
  }

  /// تنزيل مجموعة مسارات مرة واحدة (prefetch) — بيستخدمه Session بعد الدخول.
  /// freshFor: zero يعني هات من السيرفر حتى لو في كاش.
  Future<void> prefetchAll(List<String> paths) async {
    if (paths.isEmpty) return;
    prefetching.value = true;
    syncTick.value++;
    try {
      for (final p in paths) {
        try {
          await get(p, freshFor: Duration.zero);
        } on ApiException catch (e) {
          // مفيش نت خالص؟ بنوقف التنزيل على طول بدل ما نستنى ٩ محاولات فاشلة
          if (e.code == 'network') break;
          // مسار واحد فشل (صلاحية مثلًا) مش بيوقف الباقي
        } catch (_) {
          // أي خطأ تاني: الشاشة هتحاول تاني لما تتفتح
        }
      }
    } finally {
      prefetching.value = false;
      syncTick.value++;
    }
  }

  /// طلب خام (بيستخدمه الطابور وقت الرفع)
  Future<Map<String, dynamic>> sendRaw(String method, String path, Map<String, dynamic>? body) =>
      _send(method, path, body: body);

  /// كتابة عادية، ولو مفيش نت بتتحط في الطابور وتترفع لوحدها أول ما النت يرجع
  Future<Map<String, dynamic>> postOrQueue(
    String path,
    Map<String, dynamic> body, {
    required String label,
  }) async {
    try {
      final data = await _send('POST', path, body: body);
      servedFromCache = false;
      syncTick.value++;
      return data;
    } on ApiException catch (e) {
      if (e.code != 'network' || outbox == null) rethrow;
      await outbox!.add(
        PendingOp(
          id: newLocalId('op'),
          method: 'POST',
          path: path,
          body: body,
          label: label,
          createdAt: DateTime.now(),
        ),
      );
      syncTick.value++;
      return <String, dynamic>{'queued': true};
    }
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) => _send('POST', path, body: body);

  Future<Map<String, dynamic>> delete(String path, [Map<String, dynamic>? body]) =>
      _send('DELETE', path, body: body);

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) => _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> _send(String method, String path, {Map<String, dynamic>? body}) async {
    final uri = _uri(path);
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null && token!.isNotEmpty) headers['Authorization'] = 'Bearer $token';

    http.Response res;
    try {
      // كل فعل بيتبعت بفعله الصح — السيرفر بيرفض PATCH/DELETE لو جاله POST
      const limit = Duration(seconds: 20);
      if (method == 'GET') {
        res = await _client.get(uri, headers: headers).timeout(limit);
      } else if (method == 'PATCH') {
        res = await _client
            .patch(uri, headers: headers, body: jsonEncode(body ?? <String, dynamic>{}))
            .timeout(limit);
      } else if (method == 'DELETE') {
        res = await _client
            .delete(uri, headers: headers, body: body == null ? null : jsonEncode(body))
            .timeout(limit);
      } else {
        res = await _client
            .post(uri, headers: headers, body: jsonEncode(body ?? <String, dynamic>{}))
            .timeout(limit);
      }
    } catch (_) {
      throw ApiException(0, 'network');
    }

    final text = utf8.decode(res.bodyBytes);
    dynamic decoded;
    try {
      decoded = text.isEmpty ? null : jsonDecode(text);
    } catch (_) {
      decoded = null;
    }

    if (res.statusCode >= 400) {
      final code = (decoded is Map && decoded['error'] is String) ? decoded['error'] as String : 'server_error';
      throw ApiException(res.statusCode, code, decoded is Map<String, dynamic> ? decoded : null);
    }
    // أي كتابة ناجحة بتلغّي الكاش القديم: الشاشات اللي بعدها بتقرأ من السيرفر
    if (method != 'GET') {
      _cacheGen++;
      syncTick.value++;
    }
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }
}
