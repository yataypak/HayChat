import 'dart:async';

import 'package:flutter/services.dart';

import 'package:collection/collection.dart';

import 'package:fluffychat/services/jami_bridge.dart';
import 'package:fluffychat/services/jami_session.dart';
import 'package:material_ui/material_ui.dart';

/// Jami-first HayChat home. The existing Matrix screens remain available while
/// the remaining features are migrated to the embedded Jami runtime.
class JamiHomePage extends StatefulWidget {
  const JamiHomePage({super.key});

  @override
  State<JamiHomePage> createState() => _JamiHomePageState();
}

class _JamiHomePageState extends State<JamiHomePage> {
  late final JamiSession _session;
  final _composer = TextEditingController();
  String? _selectedUri;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _session = JamiSession();
    unawaited(_session.start());
  }

  @override
  void dispose() {
    _composer.dispose();
    _session.dispose();
    super.dispose();
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('İşlem tamamlanamadı: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createAccount() async {
    final alias = TextEditingController();
    final username = TextEditingController();
    final password = TextEditingController();
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('HayChat hesabı oluştur'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: alias,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Görünen ad'),
              ),
              TextField(
                controller: username,
                decoration: const InputDecoration(
                  labelText: 'İsteğe bağlı kullanıcı adı',
                  hintText: 'ornek_kullanici',
                ),
              ),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Kullanıcı adı kayıt parolası',
                  helperText: 'Yalnızca kullanıcı adı kaydı için gereklidir.',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'alias': alias.text.trim(),
              'username': username.text.trim(),
              'password': password.text,
            }),
            child: const Text('Hesap oluştur'),
          ),
        ],
      ),
    );
    alias.dispose();
    username.dispose();
    password.dispose();
    if (values == null || values['alias']!.isEmpty) return;
    await _perform(() async {
      await JamiBridge.createAccount(
        alias: values['alias']!,
        username: values['username']!,
        password: values['password']!,
      );
      await _session.refresh();
    });
  }

  Future<void> _addContact() async {
    final peer = TextEditingController();
    final uri = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kişi ekle'),
        content: TextField(
          controller: peer,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Jami kullanıcı adı veya kimliği',
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, peer.text.trim()),
            child: const Text('Sohbeti aç'),
          ),
        ],
      ),
    );
    peer.dispose();
    if (uri == null || uri.isEmpty) return;
    await _perform(() async {
      await _session.addContact(uri);
      final conversation = await _session.openDirectConversation(uri);
      if (mounted) setState(() => _selectedUri = conversation.uri);
    });
  }

  Future<void> _createGroup() async {
    final channelName = TextEditingController();
    final description = TextEditingController();
    final members = TextEditingController();
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kanal oluştur'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: channelName,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Kanal adı',
                    hintText: 'Örn. HayChat Teknoloji',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: description,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Açıklama',
                    hintText: 'Kanalın amacı ve konusu',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: members,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Üye Jami kimlikleri',
                    hintText: 'Her satıra veya virgülle ayırarak yaz',
                    helperText: 'Kanalı başlatmak için en az bir üye ekle.',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'title': channelName.text.trim(),
              'description': description.text.trim(),
              'members': members.text,
            }),
            child: const Text('Kanalı oluştur'),
          ),
        ],
      ),
    );
    channelName.dispose();
    description.dispose();
    members.dispose();
    if (values == null || values['title']!.isEmpty) return;
    final memberUris = values['members']!.split(RegExp(r'[,\n]+'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    if (memberUris.isEmpty) return;
    await _perform(() async {
      final conversation = await _session.createGroup(
        memberUris: memberUris,
        title: values['title']!,
        description: values['description'] ?? '',
      );
      await _session.refreshConversations();
      if (mounted) setState(() => _selectedUri = conversation.uri);
    });
  }

  Future<void> _editChannelProfile(JamiConversation conversation) async {
    final channelName = TextEditingController(text: conversation.title);
    final description = TextEditingController(text: conversation.description);
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kanal bilgilerini düzenle'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: channelName,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Kanal adı'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: description,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'title': channelName.text.trim(),
              'description': description.text.trim(),
            }),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    channelName.dispose();
    description.dispose();
    if (values == null || values['title']!.isEmpty) return;
    await _perform(() => _session.updateChannelProfile(
          conversationUri: conversation.uri,
          title: values['title']!,
          description: values['description'] ?? '',
        ));
  }

  Future<void> _addChannelMembers(JamiConversation conversation) async {
    final contacts = _session.contacts
        .where((contact) => !contact.isBlocked && contact.uri.isNotEmpty)
        .toList(growable: false);
    if (contacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Önce Jami kişilerinizi ekleyin; ardından kanala davet edebilirsiniz.'),
        ),
      );
      return;
    }

    final selectedUris = <String>{};
    final memberUris = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Kanala üye ekle'),
          content: SizedBox(
            width: 440,
            height: 360,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: contacts.length,
              itemBuilder: (context, index) {
                final contact = contacts[index];
                final label = contact.username.isNotEmpty
                    ? contact.username
                    : contact.ringId;
                return CheckboxListTile(
                  value: selectedUris.contains(contact.uri),
                  title: Text(
                    label.isEmpty ? contact.uri : label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    contact.uri,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onChanged: (checked) => setDialogState(() {
                    if (checked == true) {
                      selectedUris.add(contact.uri);
                    } else {
                      selectedUris.remove(contact.uri);
                    }
                  }),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: selectedUris.isEmpty
                  ? null
                  : () => Navigator.pop(
                        dialogContext,
                        selectedUris.toList(growable: false),
                      ),
              child: const Text('Seçilenleri davet et'),
            ),
          ],
        ),
      ),
    );
    if (memberUris == null || memberUris.isEmpty) return;
    await _perform(() => _session.addChannelMembers(
          conversationUri: conversation.uri,
          memberUris: memberUris,
        ));
  }

  Future<void> _openConversation(JamiConversation conversation) async {
    await _perform(() async {
      await _session.loadMessages(conversation.uri);
      if (mounted) setState(() => _selectedUri = conversation.uri);
    });
  }

  Future<void> _showMessageActions(String messageText) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.copy_rounded),
          title: const Text('Mesajı kopyala'),
          onTap: () => Navigator.pop(sheetContext, 'copy'),
        ),
      ),
    );
    if (action != 'copy' || messageText.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: messageText));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mesaj panoya kopyalandı.')),
      );
    }
  }

  Future<void> _sendMessage() async {
    final uri = _selectedUri;
    final text = _composer.text.trim();
    if (uri == null || text.isEmpty) return;
    await _perform(() async {
      await _session.sendText(uri, text);
      _composer.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _session,
      builder: (context, _) {
        final account = _session.activeAccount;
        final selected = _session.conversations.where(
          (item) => item.uri == _selectedUri,
        ).firstOrNull;
        return DefaultTabController(
          length: 2,
          child: Scaffold(
          appBar: AppBar(
            leading: _selectedUri != null
                ? IconButton(
                    tooltip: 'Sohbetlere dön',
                    onPressed: () => setState(() => _selectedUri = null),
                    icon: const Icon(Icons.arrow_back),
                  )
                : Padding(
                    padding: const EdgeInsets.all(10),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Text(
                          'HC',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(selected == null
                    ? 'HayChat'
                    : _conversationTitle(selected)),
                if (selected == null)
                  Text(
                    account == null
                        ? 'Jami bağlantısı'
                        : 'Jami • ${account.alias}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
            actions: [
              if (_session.accounts.length > 1)
                PopupMenuButton<String>(
                  tooltip: 'Hesap değiştir',
                  icon: const Icon(Icons.switch_account),
                  onSelected: (accountId) => _perform(
                    () => _session.selectAccount(accountId),
                  ),
                  itemBuilder: (context) => _session.accounts
                      .where((item) => item.enabled)
                      .map(
                        (item) => PopupMenuItem<String>(
                          value: item.id,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.alias.isEmpty ? item.id : item.alias,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (item.id == account?.id)
                                const Icon(Icons.check_rounded, size: 18),
                            ],
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              IconButton(
                tooltip: 'Yenile',
                onPressed: _busy ? null : () => _perform(_session.refresh),
                icon: const Icon(Icons.refresh),
              ),
              if (account != null && _selectedUri == null)
                IconButton(
                  tooltip: 'Kanal oluştur',
                  onPressed: _busy ? null : _createGroup,
                  icon: const Icon(Icons.group_add),
                ),
              if (selected?.isGroup == true)
                IconButton(
                  tooltip: 'Kanal bilgilerini düzenle',
                  onPressed: _busy ? null : () => _editChannelProfile(selected!),
                  icon: const Icon(Icons.edit_outlined),
                ),
              if (selected?.isGroup == true)
                IconButton(
                  tooltip: 'Kanala üye ekle',
                  onPressed: _busy ? null : () => _addChannelMembers(selected!),
                  icon: const Icon(Icons.person_add_alt_1),
                ),
              if (account != null && _selectedUri == null)
                IconButton(
                  tooltip: 'Kişi ekle',
                  onPressed: _busy ? null : _addContact,
                  icon: const Icon(Icons.person_add_alt_1),
                ),
              if (account == null)
                IconButton(
                  tooltip: 'Hesap oluştur',
                  onPressed: _busy ? null : _createAccount,
                  icon: const Icon(Icons.add),
                ),
            ],
            bottom: selected == null && account != null
                ? const TabBar(
                    tabs: [
                      Tab(text: 'Sohbetler'),
                      Tab(text: 'Kanallar'),
                    ],
                  )
                : null,
          ),
          body: _session.isLoading && _session.accounts.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : account == null
                  ? _buildWelcome(context)
                  : selected != null
                      ? _buildChat(context, selected)
                      : TabBarView(
                          children: [
                            _buildConversationList(context, channels: false),
                            _buildConversationList(context, channels: true),
                          ],
                        ),
          floatingActionButton: account != null && _selectedUri == null
              ? FloatingActionButton.extended(
                  onPressed: _busy ? null : _addContact,
                  icon: const Icon(Icons.chat),
                  label: const Text('Yeni sohbet'),
                )
              : null,
          ),
        );
      },
    );
  }

  Widget _buildWelcome(BuildContext context) {
    final error = _session.lastError;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.forum_rounded,
                size: 64,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                'HayChat’e hoş geldin',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                'Mesajlaşma altyapısı uygulamanın içine gömülü Jami motoruyla çalışır. Başlamak için kendi hesabını oluştur.',
                textAlign: TextAlign.center,
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Jami durumu: $error',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _busy ? null : _createAccount,
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Jami hesabı oluştur'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConversationList(BuildContext context, {required bool channels}) {
    final conversations = _session.conversations
        .where((conversation) => conversation.isGroup == channels)
        .toList(growable: false);
    if (conversations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.forum_outlined, size: 52),
              const SizedBox(height: 12),
              Text(
                channels ? 'Henüz kanal yok' : 'Henüz sohbet yok',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(channels
                  ? 'Üyeleri davet ederek ilk kanalını oluştur.'
                  : 'Bir Jami kişisi ekleyerek ilk sohbetini başlat.'),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _busy ? null : (channels ? _createGroup : _addContact),
                icon: Icon(channels ? Icons.group_add : Icons.person_add_alt_1),
                label: Text(channels ? 'Kanal oluştur' : 'Kişi ekle'),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _session.refresh,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 88, top: 8),
        itemCount: conversations.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 76),
        itemBuilder: (context, index) {
          final conversation = conversations[index];
          return ListTile(
            leading: CircleAvatar(
              child: Icon(conversation.isGroup ? Icons.groups : Icons.person),
            ),
            title: Text(
              _conversationTitle(conversation),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              conversation.lastMessage.isEmpty
                  ? (conversation.isGroup ? 'Grup sohbeti' : conversation.uri)
                  : conversation.lastMessage,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy ? null : () => _openConversation(conversation),
          );
        },
      ),
    );
  }

  Widget _buildChat(BuildContext context, JamiConversation conversation) {
    final messages = _session.messagesFor(conversation.uri);
    return Column(
      children: [
        Expanded(
          child: messages.isEmpty
              ? const Center(child: Text('Henüz mesaj yok. İlk mesajı gönder.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isIncoming = message.incoming;
                    final time = _messageTime(message.timestamp);
                    final author = message.author.trim();
                    final colors = Theme.of(context).colorScheme;
                    return GestureDetector(
                      onLongPress: () => _showMessageActions(message.text),
                      child: Align(
                      alignment: isIncoming
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 560),
                        margin: const EdgeInsets.symmetric(vertical: 5),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isIncoming
                              ? colors.surfaceContainerHighest
                              : colors.primaryContainer,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: Radius.circular(isIncoming ? 4 : 16),
                            bottomRight: Radius.circular(isIncoming ? 16 : 4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isIncoming && author.isNotEmpty) ...[
                              Text(
                                author,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                            ],
                            SelectableText(message.text),
                            if (time.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  time,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _composer,
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: 'Mesaj yaz...',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Gönder',
                  onPressed: _busy ? null : _sendMessage,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _messageTime(int timestamp) {
    if (timestamp <= 0) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(
      timestamp * 1000,
      isUtc: true,
    ).toLocal();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _conversationTitle(JamiConversation conversation) {
    final contact = _session.contacts.where(
      (item) => item.uri == conversation.uri || item.ringId == conversation.uri,
    ).firstOrNull;
    if (conversation.isGroup && conversation.title.isNotEmpty) {
      return conversation.title;
    }
    if (contact != null && contact.username.isNotEmpty) {
      return contact.username;
    }
    return conversation.isGroup ? 'Grup sohbeti' : conversation.uri;
  }
}
