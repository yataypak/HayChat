import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/auth/presentation/login_page.dart';

import 'features/chat/data/demo_chat_repository.dart';
import 'features/chat/presentation/chat_thread_page.dart';

void main() => runApp(const HayChatApp());

class HayChatApp extends StatefulWidget {
  const HayChatApp({super.key});

  @override
  State<HayChatApp> createState() => _HayChatAppState();
}

class _HayChatAppState extends State<HayChatApp> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _authenticated = false;

  @override
  void initState() {
    super.initState();
    _restoreTheme();
  }

  Future<void> _restoreTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('themeMode');
    if (mounted && saved != null) {
      final mode = ThemeMode.values.firstWhere(
        (item) => item.name == saved,
        orElse: () => ThemeMode.system,
      );
      setState(() => _themeMode = mode);
    }
  }

  Future<void> _setTheme(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', mode.name);
  }

  @override
  Widget build(BuildContext context) {
    const emerald = Color(0xFF087F67);
    return MaterialApp(
      title: 'HayChat',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: emerald),
        scaffoldBackgroundColor: const Color(0xFFF7F9F8),
        appBarTheme: const AppBarTheme(centerTitle: false),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: emerald,
          brightness: Brightness.dark,
        ),
      ),
      home: _authenticated
          ? HayChatHome(onThemeChanged: _setTheme, themeMode: _themeMode, onLogout: () { if (mounted) setState(() => _authenticated = false); })
          : LoginPage(onAuthenticated: () { if (mounted) setState(() => _authenticated = true); }),
    );
  }
}

class HayChatHome extends StatefulWidget {
  const HayChatHome({
    super.key,
    required this.onThemeChanged,
    required this.themeMode,
    required this.onLogout,
  });

  final ValueChanged<ThemeMode> onThemeChanged;
  final ThemeMode themeMode;
  final VoidCallback onLogout;

  @override
  State<HayChatHome> createState() => _HayChatHomeState();
}

class _HayChatHomeState extends State<HayChatHome> {
  int _tab = 0;
  final _searchController = TextEditingController();
  final _chatRepository = DemoChatRepository();

  static const _chats = [
    _Chat('HayChat Ekibi', 'Yeni özellikler yakında burada!', '09:42', 'H', 3, 'demo-team'),
    _Chat('Ayşe', 'Fotoğrafları gönderdim 🙂', '08:56', 'A', 0, 'demo-ayse'),
    _Chat('Mehmet', 'Tamamdır, görüşürüz.', 'Dün', 'M', 0, 'demo-mehmet'),
    _Chat('Yazılım Topluluğu', 'Ali: Harika olmuş 🚀', 'Dün', 'Y', 12),
    _Chat('Aile', 'Akşam kaçta geliyorsun?', 'Pzt', 'A', 1),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    unawaited(_chatRepository.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _chatPage(),
      const _FeaturePage(
        icon: Icons.groups_2_outlined,
        title: 'Topluluklar',
        description: 'Gruplarını, duyuru kanallarını ve topluluklarını tek yerde yönet.',
        features: ['Grup rolleri ve yönetici izinleri', 'Davet bağlantıları ve QR kodu', 'Konu başlıkları ve duyurular', 'Üye şikâyeti ve moderasyon'],
      ),
      const _FeaturePage(
        icon: Icons.explore_outlined,
        title: 'Keşfet',
        description: 'İlgi alanlarına göre kanalları ve herkese açık toplulukları keşfet.',
        features: ['Kategori ve kanal arama', 'Öne çıkan topluluklar', 'İçerik ve spam bildirme'],
      ),
      SettingsPage(
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('HayChat', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        actions: [
          IconButton(
            tooltip: 'Ara',
            onPressed: () => setState(() => _tab = 0),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Yeni sohbet',
            onPressed: _showNewChatInfo,
            icon: const Icon(Icons.edit_square),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'settings') setState(() => _tab = 3);
              if (value == 'profile') _showInfo('Profil', 'Profil ve hesap yönetimi, hesap servisi bağlandığında etkinleştirilecek.');
              if (value == 'logout') _logout();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'profile', child: Text('Profilim')),
              PopupMenuItem(value: 'settings', child: Text('Ayarlar')),
              PopupMenuItem(value: 'logout', child: Text('Çıkış yap')),
            ],
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      floatingActionButton: _tab == 0
          ? FloatingActionButton(
              onPressed: _showNewChatInfo,
              backgroundColor: const Color(0xFF087F67),
              foregroundColor: Colors.white,
              child: const Icon(Icons.chat_rounded),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Sohbetler'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Topluluk'),
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Keşfet'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Ayarlar'),
        ],
      ),
    );
  }

  Widget _chatPage() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Sohbetlerde ara',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(onPressed: () => setState(_searchController.clear), icon: const Icon(Icons.close)),
              filled: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            ),
          ),
        ),
        SizedBox(
          height: 98,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: const [
              _Status(label: 'Durumum', icon: Icons.add),
              _Status(label: 'Ayşe'),
              _Status(label: 'Mehmet'),
              _Status(label: 'Zeynep'),
              _Status(label: 'Can'),
              _Status(label: 'Elif'),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Son mesajlar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ),
        Expanded(
          child: Builder(builder: (context) {
            final filtered = _chats.where((chat) => chat.name.toLowerCase().contains(_searchController.text.toLowerCase())).toList();
            if (filtered.isEmpty) {
              return const Center(child: Text('Aramanla eşleşen sohbet yok.'));
            }
            return ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 82),
              itemBuilder: (context, index) {
                final chat = filtered[index];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  leading: CircleAvatar(
                    radius: 26,
                    backgroundColor: const Color(0xFFE0F1EC),
                    child: Text(chat.initial, style: const TextStyle(color: Color(0xFF087F67), fontWeight: FontWeight.bold)),
                  ),
                  title: Text(chat.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(chat.message, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(chat.time, style: Theme.of(context).textTheme.labelSmall),
                      const SizedBox(height: 6),
                      if (chat.unread > 0)
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: const Color(0xFF087F67),
                          child: Text('${chat.unread}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                        ),
                    ],
                  ),
                  onTap: chat.conversationId == null
                      ? () => _showInfo(chat.name, 'Bu sohbet örnek liste kaydıdır; henüz mesaj akışına bağlı değildir.')
                      : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ChatThreadPage(
                                conversationId: chat.conversationId!,
                                title: chat.name,
                                repository: _chatRepository,
                              ),
                            ),
                          ),
                );
              },
            );
          }),
        ),
      ],
    );
  }

  Future<void> _logout() async {
    const storage = FlutterSecureStorage();
    await storage.delete(key: 'access_token');
    await storage.delete(key: 'refresh_token');
    widget.onLogout();
  }

  void _showNewChatInfo() => _showInfo('Yeni sohbet', 'Kişi arama ve güvenli sohbet başlatma, hesap ve kişi servisi eklendiğinde etkinleştirilecek.');

  void _showInfo(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam'))],
      ),
    );
  }
}

class _Chat {
  const _Chat(this.name, this.message, this.time, this.initial, this.unread, [this.conversationId]);
  final String name;
  final String message;
  final String time;
  final String initial;
  final int unread;
  final String? conversationId;
}

class _Status extends StatelessWidget {
  const _Status({required this.label, this.icon = Icons.person_outline});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 74,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF18A582), width: 2)),
              child: CircleAvatar(
                radius: 25,
                backgroundColor: const Color(0xFFE4F1EC),
                child: Icon(icon, color: const Color(0xFF087F67)),
              ),
            ),
            const SizedBox(height: 5),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      );
}

class _FeaturePage extends StatelessWidget {
  const _FeaturePage({required this.icon, required this.title, required this.description, required this.features});
  final IconData icon;
  final String title;
  final String description;
  final List<String> features;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Icon(icon, size: 54, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(description, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          ...features.map((feature) => Card(
                child: ListTile(leading: const Icon(Icons.check_circle_outline), title: Text(feature)),
              )),
          const SizedBox(height: 12),
          const Text('Bu bölümün gerçek zamanlı işlevleri sunucu ve hesap altyapısı bağlandığında açılacaktır.', textAlign: TextAlign.center),
        ],
      );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.themeMode, required this.onThemeChanged});
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _messagePreview = true;
  bool _readReceipts = true;
  bool _lastSeen = false;
  bool _biometricLock = false;
  bool _autoDownloadWifi = true;
  bool _autoDownloadMobile = false;
  bool _dataSaver = false;
  bool _quietHours = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _restoreSettings();
  }

  Future<void> _restoreSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _messagePreview = prefs.getBool('messagePreview') ?? true;
      _readReceipts = prefs.getBool('readReceipts') ?? true;
      _lastSeen = prefs.getBool('lastSeen') ?? false;
      _biometricLock = prefs.getBool('biometricLock') ?? false;
      _autoDownloadWifi = prefs.getBool('autoDownloadWifi') ?? true;
      _autoDownloadMobile = prefs.getBool('autoDownloadMobile') ?? false;
      _dataSaver = prefs.getBool('dataSaver') ?? false;
      _quietHours = prefs.getBool('quietHours') ?? false;
      _reduceMotion = prefs.getBool('reduceMotion') ?? false;
    });
  }

  Future<void> _saveBool(String key, bool value, ValueChanged<bool> update) async {
    setState(() => update(value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: const Text('Hesap ve profil', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Profil, telefon, kullanıcı adı ve bağlı cihazlar'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _info('Hesap ve profil', 'Profil düzenleme, telefon doğrulama ve cihaz yönetimi hesap servisiyle etkinleşecek.'),
          ),
        ),
        const _SettingsHeader('GÖRÜNÜM'),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Tema'),
              subtitle: Text(_themeLabel(widget.themeMode)),
              trailing: DropdownButton<ThemeMode>(
                value: widget.themeMode,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: ThemeMode.system, child: Text('Sistem')),
                  DropdownMenuItem(value: ThemeMode.light, child: Text('Açık')),
                  DropdownMenuItem(value: ThemeMode.dark, child: Text('Koyu')),
                ],
                onChanged: (value) { if (value != null) widget.onThemeChanged(value); },
              ),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: const Icon(Icons.motion_photos_off_outlined),
              title: const Text('Animasyonları azalt'),
              value: _reduceMotion,
              onChanged: (value) => _saveBool('reduceMotion', value, (v) => _reduceMotion = v),
            ),
          ]),
        ),
        const _SettingsHeader('GİZLİLİK VE GÜVENLİK'),
        Card(
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.done_all),
              title: const Text('Okundu bilgisi'),
              subtitle: const Text('Okundu bilgisini paylaş'),
              value: _readReceipts,
              onChanged: (value) => _saveBool('readReceipts', value, (v) => _readReceipts = v),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_outlined),
              title: const Text('Son görülme ve çevrimiçi'),
              subtitle: const Text('Son görülme durumunu göster'),
              value: _lastSeen,
              onChanged: (value) => _saveBool('lastSeen', value, (v) => _lastSeen = v),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint),
              title: const Text('Uygulama kilidi'),
              subtitle: const Text('Biyometrik kilit (arayüz ayarı)'),
              value: _biometricLock,
              onChanged: (value) => _saveBool('biometricLock', value, (v) => _biometricLock = v),
            ),
            const Divider(height: 1),
            _settingsTile(Icons.block_outlined, 'Engellenen kişiler', 'Engel listeni yönet', () => _info('Engellenen kişiler', 'Engelleme servisi henüz bağlı değil.')),
            const Divider(height: 1),
            _settingsTile(Icons.devices_outlined, 'Bağlı cihazlar', 'Açık oturumları görüntüle', () => _info('Bağlı cihazlar', 'Çoklu cihaz oturum yönetimi sonraki aşamada eklenecek.')),
            const Divider(height: 1),
            _settingsTile(Icons.verified_user_outlined, 'Güvenlik merkezi', 'Şifreleme ve güvenlik kontrolleri', () => _info('Güvenlik merkezi', 'Uçtan uca şifreleme entegrasyonu tamamlanmadan sohbetler şifreli olarak tanımlanmayacaktır.')),
          ]),
        ),
        const _SettingsHeader('BİLDİRİMLER'),
        Card(
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('Mesaj önizlemesi'),
              subtitle: const Text('Bildirimlerde mesaj içeriğini göster'),
              value: _messagePreview,
              onChanged: (value) => _saveBool('messagePreview', value, (v) => _messagePreview = v),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: const Icon(Icons.nightlight_outlined),
              title: const Text('Sessiz saatler'),
              subtitle: const Text('Zamanlanmış rahatsız etmeyin'),
              value: _quietHours,
              onChanged: (value) => _saveBool('quietHours', value, (v) => _quietHours = v),
            ),
            const Divider(height: 1),
            _settingsTile(Icons.notifications_none, 'Sohbet bildirimleri', 'Ses, titreşim ve özel bildirimler', () => _info('Sohbet bildirimleri', 'Kişi ve grup bazlı bildirim kanalları push servisiyle etkinleşecek.')),
          ]),
        ),
        const _SettingsHeader('DEPOLAMA VE VERİ'),
        Card(
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.wifi),
              title: const Text('Wi-Fi ile otomatik indirme'),
              value: _autoDownloadWifi,
              onChanged: (value) => _saveBool('autoDownloadWifi', value, (v) => _autoDownloadWifi = v),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: const Icon(Icons.network_cell),
              title: const Text('Mobil veriyle otomatik indirme'),
              value: _autoDownloadMobile,
              onChanged: (value) => _saveBool('autoDownloadMobile', value, (v) => _autoDownloadMobile = v),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: const Icon(Icons.data_saver_on_outlined),
              title: const Text('Veri tasarrufu'),
              subtitle: const Text('Medya kalitesini ve arka plan trafiğini azalt'),
              value: _dataSaver,
              onChanged: (value) => _saveBool('dataSaver', value, (v) => _dataSaver = v),
            ),
            const Divider(height: 1),
            _settingsTile(Icons.storage_outlined, 'Depolama yönetimi', 'Medya ve önbellek kullanımını incele', () => _info('Depolama yönetimi', 'Sohbet bazlı medya temizliği ve güvenli önbellek yönetimi depolama katmanı eklendiğinde açılacak.')),
            const Divider(height: 1),
            _settingsTile(Icons.backup_outlined, 'Şifreli yedekleme', 'Yedek oluşturma ve geri yükleme', () => _info('Şifreli yedekleme', 'Yedekler yalnızca uçtan uca şifreleme ve kurtarma anahtarı tasarımı tamamlandıktan sonra etkinleştirilecek.')),
          ]),
        ),
        const _SettingsHeader('YARDIM VE UYGULAMA'),
        Card(
          child: Column(children: [
            _settingsTile(Icons.help_outline, 'Yardım merkezi', 'Sık sorulan sorular ve destek', () => _info('Yardım merkezi', 'Destek kanalı daha sonra yapılandırılacak.')),
            const Divider(height: 1),
            _settingsTile(Icons.system_update_alt, 'Güncellemeler', 'Sürüm bilgisi ve yenilikler', () => _info('HayChat 1.0.0', 'Güncelleme altyapısı: Play In-App Updates veya imza doğrulamalı, kullanıcı onaylı Android yükleyici.')),
            const Divider(height: 1),
            _settingsTile(Icons.info_outline, 'HayChat hakkında', 'Sürüm 1.0.0 • Gizlilik odaklı mesajlaşma', () => _info('HayChat', 'HayChat şu anda başlangıç arayüz prototipidir. Gerçek hesap, mesajlaşma ve şifreleme servisleri henüz bağlı değildir.')),
          ]),
        ),
      ],
    );
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light: return 'Açık';
      case ThemeMode.dark: return 'Koyu';
      case ThemeMode.system: return 'Sistem varsayılanı';
    }
  }

  Widget _settingsTile(IconData icon, String title, String subtitle, VoidCallback onTap) => ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );

  void _info(String title, String text) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat'))],
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 22, 8, 8),
        child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1.1)),
      );
}
