import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/chat/data/encrypted_chat_repository.dart';
import 'features/chat/domain/conversation.dart';
import 'features/backup/data/backup_document.dart';
import 'features/backup/data/local_backup_file_service.dart';
import 'features/identity/presentation/device_pairing_page.dart';
import 'features/transport/presentation/direct_peer_link_page.dart';
import 'features/chat/presentation/chat_thread_page.dart';

void main() => runApp(const HayChatApp());

class HayChatApp extends StatefulWidget {
  const HayChatApp({super.key});

  @override
  State<HayChatApp> createState() => _HayChatAppState();
}

class _HayChatAppState extends State<HayChatApp> {
  ThemeMode _themeMode = ThemeMode.system;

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
      home: HayChatHome(onThemeChanged: _setTheme, themeMode: _themeMode),
    );
  }
}

class HayChatHome extends StatefulWidget {
  const HayChatHome({
    super.key,
    required this.onThemeChanged,
    required this.themeMode,
  });

  final ValueChanged<ThemeMode> onThemeChanged;
  final ThemeMode themeMode;

  @override
  State<HayChatHome> createState() => _HayChatHomeState();
}

class _HayChatHomeState extends State<HayChatHome> {
  int _tab = 0;
  final _searchController = TextEditingController();
  final _chatRepository = EncryptedChatRepository();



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
      _communityPage(),
      const _FeaturePage(
        icon: Icons.explore_outlined,
        title: 'Keşfet',
        description: 'İlgi alanlarına göre kanalları ve herkese açık toplulukları keşfet.',
        features: ['Kategori ve kanal arama', 'Öne çıkan topluluklar', 'İçerik ve spam bildirme'],
      ),
      SettingsPage(
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
        repository: _chatRepository,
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
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'profile', child: Text('Profilim')),
              PopupMenuItem(value: 'settings', child: Text('Ayarlar')),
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
          child: StreamBuilder<List<Conversation>>(
            stream: _chatRepository.watchConversations(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(child: Text('Şifreli sohbet kasası açılamadı.'));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final query = _searchController.text.trim().toLowerCase();
              final conversations = snapshot.data!
                  .where((item) => item.title.toLowerCase().contains(query))
                  .toList();
              if (conversations.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.forum_outlined, size: 48),
                        const SizedBox(height: 12),
                        Text(query.isEmpty ? 'Henüz sohbetin yok' : 'Aramanla eşleşen sohbet yok'),
                        const SizedBox(height: 6),
                        const Text(
                          'Yeni sohbet oluşturabilir veya ileride QR davetiyle güvenli cihaz eşleştirebilirsin.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _showNewChatInfo,
                          icon: const Icon(Icons.add),
                          label: const Text('Sohbet oluştur'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return ListView.separated(
                itemCount: conversations.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 82),
                itemBuilder: (context, index) {
                  final chat = conversations[index];
                  final last = chat.lastMessage;
                  final subtitle = last?.text ?? 'Henüz mesaj yok';
                  final time = chat.updatedAt.toLocal();
                  final clock = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                    leading: CircleAvatar(
                      radius: 26,
                      backgroundColor: const Color(0xFFE0F1EC),
                      child: Text(
                        chat.title.isEmpty ? '?' : chat.title.characters.first.toUpperCase(),
                        style: const TextStyle(color: Color(0xFF087F67), fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(chat.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(clock, style: Theme.of(context).textTheme.labelSmall),
                        const SizedBox(height: 6),
                        if (chat.unreadCount > 0)
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: const Color(0xFF087F67),
                            child: Text('${chat.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                          ),
                      ],
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ChatThreadPage(
                          conversationId: chat.id,
                          title: chat.title,
                          repository: _chatRepository,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _communityPage() {
    final conversations = _chatRepository.watchConversations();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Gruplar ve kanallar', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    SizedBox(height: 3),
                    Text('Bu cihazda oluşturduğun alanlar'),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Grup veya kanal oluştur',
                onPressed: _showNewChatInfo,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Conversation>>(
            stream: conversations,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(child: Text('Topluluk verileri açılamadı.'));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = snapshot.data!
                  .where((item) => item.kind != ConversationKind.direct)
                  .toList();
              if (items.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.groups_2_outlined, size: 52),
                        const SizedBox(height: 12),
                        const Text('Henüz grup veya kanalın yok'),
                        const SizedBox(height: 6),
                        const Text(
                          'Grup sohbeti veya duyuru kanalı oluşturabilirsin. Şimdilik bu alanlar yalnızca cihazında saklanır.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _showNewChatInfo,
                          icon: const Icon(Icons.add),
                          label: const Text('Oluştur'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isChannel = item.kind == ConversationKind.channel;
                  return ListTile(
                    leading: CircleAvatar(
                      child: Icon(isChannel ? Icons.campaign_outlined : Icons.groups_outlined),
                    ),
                    title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(isChannel ? 'Kanal · cihazda yerel' : 'Grup · cihazda yerel'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ChatThreadPage(
                          conversationId: item.id,
                          title: item.title,
                          repository: _chatRepository,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _showNewChatInfo() async {
    final kind = await showModalBottomSheet<ConversationKind>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_add_alt_1),
              title: const Text('Yeni özel sohbet'),
              subtitle: const Text('Bir kişiyle bire bir sohbet alanı'),
              onTap: () => Navigator.pop(context, ConversationKind.direct),
            ),
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: const Text('Grup oluştur'),
              subtitle: const Text('Birden fazla kişi için grup alanı'),
              onTap: () => Navigator.pop(context, ConversationKind.group),
            ),
            ListTile(
              leading: const Icon(Icons.campaign_outlined),
              title: const Text('Kanal oluştur'),
              subtitle: const Text('Duyuru ve yayın kanalı alanı'),
              onTap: () => Navigator.pop(context, ConversationKind.channel),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;

    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(switch (kind) {
          ConversationKind.direct => 'Yeni özel sohbet',
          ConversationKind.group => 'Yeni grup',
          ConversationKind.channel => 'Yeni kanal',
        }),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            labelText: switch (kind) {
              ConversationKind.direct => 'Kişi adı',
              ConversationKind.group => 'Grup adı',
              ConversationKind.channel => 'Kanal adı',
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.trim().isEmpty || !mounted) return;

    final id = 'local-${DateTime.now().microsecondsSinceEpoch}';
    final memberIds = switch (kind) {
      ConversationKind.direct => const ['local-user', 'unverified-peer'],
      ConversationKind.group => const ['local-user', 'members-pending'],
      ConversationKind.channel => const ['local-user'],
    };
    await _chatRepository.addConversation(
      id: id,
      kind: kind,
      title: title.trim(),
      memberIds: memberIds,
    );
    if (!mounted) return;
    if (kind == ConversationKind.direct) setState(() => _tab = 0);
    if (kind != ConversationKind.direct) setState(() => _tab = 1);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatThreadPage(
          conversationId: id,
          title: title.trim(),
          repository: _chatRepository,
        ),
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Alan cihazına kaydedildi. Üye daveti ve ağ üzerinden paylaşım henüz etkin değil.'),
      ),
    );
  }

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
  const SettingsPage({super.key, required this.themeMode, required this.onThemeChanged, required this.repository});
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final EncryptedChatRepository repository;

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
            _settingsTile(Icons.devices_outlined, 'Cihazı QR ile eşleştir', 'İmzalı cihaz davetini göster veya tara', _openDevicePairing),
            const Divider(height: 1),
            _settingsTile(Icons.wifi_tethering, 'Doğrudan bağlantı testi', 'İki cihaz arasında WebRTC veri kanalı', _openDirectPeerLink),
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
            _settingsTile(Icons.backup_outlined, 'Şifreli yedekleme', 'Dosyaya yedekle veya dosyadan geri yükle', _openBackup),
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

  void _openDirectPeerLink() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const DirectPeerLinkPage(),
      ),
    );
  }

  void _openDevicePairing() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const DevicePairingPage(),
      ),
    );
  }

  Future<void> _openBackup() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: const Text('Şifreli yedek oluştur'),
              subtitle: const Text('Yedeği cihazına dosya olarak kaydet'),
              onTap: () => Navigator.pop(context, 'export'),
            ),
            ListTile(
              leading: const Icon(Icons.restore_outlined),
              title: const Text('Yedekten geri yükle'),
              subtitle: const Text('Daha önce oluşturduğun .hcb dosyasını seç'),
              onTap: () => Navigator.pop(context, 'import'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final password = TextEditingController();
    final confirm = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(choice == 'export' ? 'Yedekleme parolası' : 'Yedek kurtarma parolası'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'En az 12 karakter'),
            ),
            if (choice == 'export')
              TextField(
                controller: confirm,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Parolayı tekrar gir'),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('İptal')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Devam')),
        ],
      ),
    );
    if (accepted != true || !mounted) {
      password.dispose();
      confirm.dispose();
      return;
    }
    try {
      if (password.text.trim().length < 12) {
        throw ArgumentError('Yedekleme parolası en az 12 karakter olmalı.');
      }
      final service = LocalBackupFileService();
      if (choice == 'export') {
        if (password.text != confirm.text) {
          throw ArgumentError('Parolalar eşleşmiyor.');
        }
        final snapshot = await widget.repository.exportSnapshot();
        final document = HayChatBackupDocument(
          exportedAt: DateTime.now().toUtc(),
          conversations: snapshot.conversations,
          messages: snapshot.messages,
          settings: {'themeMode': widget.themeMode.name},
        );
        final saved = await service.exportEncrypted(
          payload: document.encode(),
          passphrase: password.text,
        );
        if (saved && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Şifreli yedek oluşturuldu. ${snapshot.conversations.length} sohbet, ${snapshot.messages.length} mesaj.')),
          );
        }
      } else {
        final payload = await service.importEncrypted(passphrase: password.text);
        if (payload == null) return;
        final document = HayChatBackupDocument.decode(payload);
        if (!mounted) return;
        final replace = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Yedeği geri yükle?'),
            content: Text(
              '${document.conversations.length} sohbet ve ${document.messages.length} mesaj geri yüklenecek. Mevcut sohbet verilerinin üzerine yazılacak.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('İptal')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Geri yükle')),
            ],
          ),
        );
        if (replace == true) {
          await widget.repository.restoreSnapshot(document);
          final savedTheme = document.settings['themeMode'];
          if (savedTheme is String) {
            final mode = ThemeMode.values.firstWhere(
              (item) => item.name == savedTheme,
              orElse: () => ThemeMode.system,
            );
            widget.onThemeChanged(mode);
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Yedek bu cihaza geri yüklendi.')),
            );
          }
        }
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Yedekleme işlemi başarısız: $error')),
        );
      }
    } finally {
      password.dispose();
      confirm.dispose();
    }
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
