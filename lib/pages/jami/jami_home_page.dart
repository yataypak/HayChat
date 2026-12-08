import 'package:collection/collection.dart';
import 'package:fluffychat/services/jami_bridge.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class JamiHomePage extends StatefulWidget {
  final SharedPreferences store;
  const JamiHomePage({super.key, required this.store});

  @override
  State<JamiHomePage> createState() => _JamiHomePageState();
}

class _JamiHomePageState extends State<JamiHomePage> {
  List<Map<String, dynamic>> accounts = [];
  List<Map<String, dynamic>> conversations = [];
  String? accountId;
  String? error;
  bool loading = true;
  bool working = false;
  int section = 0;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() { loading = true; error = null; });
    try {
      final found = await JamiBridge.accounts();
      final selected = accountId ?? (found.isEmpty ? null : found.first['accountId'] as String?);
      final chats = selected == null ? <Map<String, dynamic>>[] : await JamiBridge.conversations(selected);
      if (!mounted) return;
      setState(() {
        accounts = found;
        accountId = selected;
        conversations = chats;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> createAccount() async {
    final controller = TextEditingController();
    final alias = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('HayChat hesabını oluştur'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Görünen ad'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Oluştur')),
        ],
      ),
    );
    if (alias == null || alias.isEmpty) return;
    setState(() => working = true);
    try {
      final config = await JamiBridge.accountTemplate();
      config['Account.alias'] = alias;
      final created = await JamiBridge.createAccount(config);
      accountId = created['accountId'] as String?;
      await reload();
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> createConversation({required bool group}) async {
    final controller = TextEditingController();
    final ids = await showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(group ? 'Yeni kanal oluştur' : 'Yeni sohbet başlat'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: group ? 'Üyelerin Jami kimlikleri' : 'Jami kimliği',
            hintText: group ? 'Kimlikleri virgülle ayır' : 'Kişinin Jami kimliği',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              controller.text.split(RegExp(r'[,;\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList(),
            ),
            child: Text(group ? 'Kanal oluştur' : 'Sohbet başlat'),
          ),
        ],
      ),
    );
    if (ids == null || ids.isEmpty || accountId == null) return;
    if (group && ids.length < 2) {
      showError('Kanal için en az iki üye kimliği gir.');
      return;
    }
    setState(() => working = true);
    try {
      final chat = await JamiBridge.createConversation(accountId: accountId!, members: ids);
      await reload();
      if (mounted) await openConversation(chat);
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> openConversation(Map<String, dynamic> chat) async {
    if (accountId == null) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => JamiConversationPage(accountId: accountId!, conversation: chat),
    ));
    await reload();
  }

  void showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }

  @override
  Widget build(BuildContext context) {
    final isChannels = section == 1;
    final account = accounts.where((a) => a['accountId'] == accountId).firstOrNull;
    final items = conversations.where((c) => (c['isGroup'] == true) == isChannels).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('HayChat'),
          if (account != null) Text(
            (account['alias'] as String?)?.isNotEmpty == true ? account['alias'] as String : 'Jami hesabı',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ]),
        actions: [IconButton(onPressed: reload, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: loading || working
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? _ErrorPanel(error: error!, retry: reload)
              : accounts.isEmpty
                  ? _WelcomePanel(create: createAccount)
                  : section == 2
                      ? _SettingsPanel(account: account, refresh: reload)
                      : items.isEmpty
                          ? _EmptyPanel(groups: isChannels, create: () => createConversation(group: isChannels))
                          : RefreshIndicator(
                              onRefresh: reload,
                              child: ListView.separated(
                                itemCount: items.length,
                                separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                                itemBuilder: (context, index) {
                                  final item = items[index];
                                  final uri = item['uri'] as String? ?? '';
                                  final group = item['isGroup'] == true;
                                  final label = group ? 'Kanal ' + (uri.length > 8 ? uri.substring(0, 8) : uri) : uri;
                                  return ListTile(
                                    autofocus: index == 0,
                                    leading: CircleAvatar(child: Icon(group ? Icons.forum_rounded : Icons.person_rounded)),
                                    title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    subtitle: Text(group ? 'Jami grup sohbeti' : 'Birebir sohbet'),
                                    trailing: const Icon(Icons.chevron_right_rounded),
                                    onTap: () => openConversation(item),
                                  );
                                },
                              ),
                            ),
      bottomNavigationBar: accounts.isEmpty ? null : NavigationBar(
        selectedIndex: section,
        onDestinationSelected: (value) => setState(() => section = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Sohbetler'),
          NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'Kanallar'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Ayarlar'),
        ],
      ),
      floatingActionButton: accounts.isEmpty || section == 2 ? null : FloatingActionButton.extended(
        onPressed: () => createConversation(group: isChannels),
        icon: const Icon(Icons.add),
        label: Text(isChannels ? 'Kanal oluştur' : 'Yeni sohbet'),
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  final VoidCallback create;
  const _WelcomePanel({required this.create});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.forum_rounded, size: 64),
          const SizedBox(height: 20),
          Text('HayChat’e hoş geldin', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 10),
          const Text('Mesajlaşmaya başlamak için cihazında çalışan Jami motoruyla bir hesap oluştur.', textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton.icon(onPressed: create, icon: const Icon(Icons.person_add_alt_1), label: const Text('Hesap oluştur')),
        ]),
      ),
    ),
  );
}

class _EmptyPanel extends StatelessWidget {
  final bool groups;
  final VoidCallback create;
  const _EmptyPanel({required this.groups, required this.create});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(groups ? Icons.forum_outlined : Icons.chat_bubble_outline, size: 54),
        const SizedBox(height: 16),
        Text(groups ? 'Henüz kanal yok' : 'Henüz sohbet yok', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(groups ? 'Üyeleri davet ederek ilk kanalını oluştur.' : 'Jami kimliğiyle yeni bir sohbet başlat.', textAlign: TextAlign.center),
        const SizedBox(height: 20),
        FilledButton.icon(onPressed: create, icon: const Icon(Icons.add), label: Text(groups ? 'Kanal oluştur' : 'Sohbet başlat')),
      ]),
    ),
  );
}

class _SettingsPanel extends StatelessWidget {
  final Map<String, dynamic>? account;
  final VoidCallback refresh;
  const _SettingsPanel({required this.account, required this.refresh});

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    ListTile(
      leading: const CircleAvatar(child: Icon(Icons.person)),
      title: Text(account?['alias'] as String? ?? 'HayChat kullanıcısı'),
      subtitle: Text(account?['uri'] as String? ?? ''),
    ),
    const Divider(),
    const ListTile(leading: Icon(Icons.security_rounded), title: Text('Mesajlaşma motoru'), subtitle: Text('Jami • HayChat içine gömülü')),
    const ListTile(leading: Icon(Icons.cloud_off_rounded), title: Text('Merkezi sohbet sunucusu kullanılmıyor')),
    ListTile(leading: const Icon(Icons.refresh_rounded), title: const Text('Hesap ve sohbetleri yenile'), onTap: refresh),
  ]);
}

class _ErrorPanel extends StatelessWidget {
  final String error;
  final VoidCallback retry;
  const _ErrorPanel({required this.error, required this.retry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline_rounded, size: 48),
        const SizedBox(height: 12),
        Text(error, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: retry, child: const Text('Tekrar dene')),
      ]),
    ),
  );
}

class JamiConversationPage extends StatefulWidget {
  final String accountId;
  final Map<String, dynamic> conversation;
  const JamiConversationPage({super.key, required this.accountId, required this.conversation});

  @override
  State<JamiConversationPage> createState() => _JamiConversationPageState();
}

class _JamiConversationPageState extends State<JamiConversationPage> {
  final controller = TextEditingController();
  List<Map<String, dynamic>> messages = [];
  bool loading = true;
  bool sending = false;
  String? error;

  String get uri => widget.conversation['uri'] as String? ?? '';

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> reload() async {
    try {
      final items = await JamiBridge.messageHistory(accountId: widget.accountId, conversationUri: uri);
      if (!mounted) return;
      setState(() { messages = items; loading = false; error = null; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  Future<void> send() async {
    final body = controller.text.trim();
    if (body.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await JamiBridge.sendText(accountId: widget.accountId, conversationUri: uri, body: body);
      controller.clear();
      await reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.conversation['isGroup'] == true;
    final shortUri = uri.length > 14 ? uri.substring(0, 14) : uri;
    return Scaffold(
      appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text((group ? 'Kanal ' : '') + shortUri),
        Text(group ? 'Jami grup sohbeti' : 'Jami birebir sohbeti', style: Theme.of(context).textTheme.labelSmall),
      ]), actions: [IconButton(onPressed: reload, icon: const Icon(Icons.refresh_rounded))]),
      body: Column(children: [
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : error != null
                  ? _ErrorPanel(error: error!, retry: reload)
                  : RefreshIndicator(
                      onRefresh: reload,
                      child: ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final message = messages[messages.length - 1 - index];
                          final incoming = message['incoming'] == true;
                          return Align(
                            alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 620),
                              margin: const EdgeInsets.symmetric(vertical: 5),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: incoming ? Theme.of(context).colorScheme.surfaceContainerHighest : Theme.of(context).colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(message['body'] as String? ?? ''),
                            ),
                          );
                        },
                      ),
                    ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => send(),
                  decoration: const InputDecoration(hintText: 'Mesaj yaz...', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: sending ? null : send,
                icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
