import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginPage extends StatefulWidget {
  static Future<void> clearSession() async {
    const storage = FlutterSecureStorage();
    final refresh = await storage.read(key: 'refresh_token');
    final prefs = await SharedPreferences.getInstance();
    final base = prefs.getString('haychat_api_base_url');
    if (refresh != null && refresh.isNotEmpty && base != null && base.isNotEmpty) {
      final uri = Uri.tryParse(base);
      if (uri != null && uri.scheme == 'https' && uri.hasAuthority) {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
        try {
          final request = await client.postUrl(uri.resolve('/v1/auth/logout')).timeout(const Duration(seconds: 6));
          request.headers.contentType = ContentType.json;
          request.add(utf8.encode(jsonEncode({'refresh_token': refresh})));
          final response = await request.close().timeout(const Duration(seconds: 6));
          await response.drain<void>();
        } catch (_) {
          // Local credentials are cleared even when the server is unreachable.
        } finally {
          client.close(force: true);
        }
      }
    }
    await storage.delete(key: 'access_token');
    await storage.delete(key: 'refresh_token');
  }

  const LoginPage({super.key, required this.onAuthenticated});
  final VoidCallback onAuthenticated;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const _storage = FlutterSecureStorage();
  static const _apiKey = 'haychat_api_base_url';
  final _server = TextEditingController();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  @override
  void dispose() {
    _server.dispose();
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_apiKey) ?? const String.fromEnvironment('HAYCHAT_API_BASE_URL');
    if (savedUrl.isNotEmpty) _server.text = savedUrl;
    final refresh = await _storage.read(key: 'refresh_token');
    if (refresh == null || refresh.isEmpty || savedUrl.isEmpty) return;
    try {
      final session = await _request(savedUrl, '/v1/auth/refresh', {'refresh_token': refresh});
      await _saveSession(session, savedUrl);
      if (mounted) widget.onAuthenticated();
    } catch (_) {
      await _storage.delete(key: 'access_token');
      await _storage.delete(key: 'refresh_token');
    }
  }

  Future<Map<String, dynamic>> _request(String base, String path, Map<String, dynamic> body) async {
    final uri = Uri.tryParse(base.trim());
    if (uri == null || !uri.hasAuthority || uri.scheme != 'https') {
      throw const HttpException('Sunucu adresi HTTPS olmalıdır.');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.postUrl(uri.resolve(path)).timeout(const Duration(seconds: 15));
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.add(utf8.encode(jsonEncode(body)));
      final response = await request.close().timeout(const Duration(seconds: 15));
      final text = await response.transform(utf8.decoder).join();
      Map<String, dynamic> data = {};
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {}
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final code = data['error']?.toString() ?? 'request_failed';
        throw HttpException(_friendlyError(code, response.statusCode));
      }
      return data;
    } finally {
      client.close(force: true);
    }
  }

  String _friendlyError(String code, int status) {
    switch (code) {
      case 'invalid_credentials': return 'Giriş bilgileri hatalı.';
      case 'rate_limited': return 'Çok fazla deneme yapıldı. Bir süre sonra tekrar deneyin.';
      case 'device_limit_reached': return 'Hesabınızda izin verilen cihaz sayısına ulaşıldı.';
      case 'auth_unavailable': return 'Hesap servisi şu anda kullanılamıyor.';
      case 'login_unavailable': return 'Giriş servisine şu anda ulaşılamıyor.';
      default: return 'Giriş başarısız (HTTP $status). Sunucu adresini ve bağlantıyı kontrol edin.';
    }
  }

  Future<void> _saveSession(Map<String, dynamic> data, String base) async {
    final access = data['access_token']?.toString() ?? '';
    final refresh = data['refresh_token']?.toString() ?? '';
    if (access.isEmpty || refresh.isEmpty) throw const HttpException('Sunucu geçerli oturum bilgisi döndürmedi.');
    await _storage.write(key: 'access_token', value: access);
    await _storage.write(key: 'refresh_token', value: refresh);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKey, base.trim());
  }

  Future<void> _login() async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final base = _server.text.trim().replaceFirst(RegExp(r'/+$'), '');
      final data = await _request(base, '/v1/auth/login', {
        'identifier': _identifier.text.trim(),
        'password': _password.text,
        'device_name': 'Android Telefon',
        'platform': 'android',
      });
      await _saveSession(data, base);
      if (mounted) widget.onAuthenticated();
    } on TimeoutException {
      if (mounted) setState(() => _error = 'Sunucu zaman aşımına uğradı. İnternet bağlantınızı kontrol edin.');
    } on SocketException {
      if (mounted) setState(() => _error = 'Sunucuya bağlanılamadı. Adresi ve internet bağlantısını kontrol edin.');
    } on HttpException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Beklenmeyen bir hata oluştu. Tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 30),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 76, height: 76,
                    decoration: BoxDecoration(color: colors.primary, borderRadius: BorderRadius.circular(24)),
                    child: const Icon(Icons.forum_rounded, color: Colors.white, size: 40),
                  ),
                  const SizedBox(height: 24),
                  Text('HayChat’e hoş geldin', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text('Telefon numaran, e-posta adresin veya kullanıcı adınla giriş yap.', style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 30),
                  TextField(
                    controller: _server,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'API sunucu adresi', hintText: 'https://api.ornek.com', prefixIcon: Icon(Icons.dns_outlined), border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _identifier,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Telefon / E-posta / Kullanıcı adı', prefixIcon: Icon(Icons.person_outline), border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, style: TextStyle(color: colors.error)),
                  ],
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _busy ? null : _login,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Giriş yap'),
                  ),
                  const SizedBox(height: 18),
                  Text('Güvenli bağlantı kullanılır. Oturum anahtarları Android güvenli depolamasında saklanır.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  Text('Hesap oluşturma ve şifre kurtarma ekranları henüz etkin değil.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
