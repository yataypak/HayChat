import 'package:flutter/material.dart';

import '../domain/chat_message.dart';
import '../domain/chat_repository.dart';

class ChatThreadPage extends StatefulWidget {
  const ChatThreadPage({
    super.key,
    required this.conversationId,
    required this.title,
    required this.repository,
  });

  final String conversationId;
  final String title;
  final ChatRepository repository;

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends State<ChatThreadPage> {
  final _composerController = TextEditingController();
  late final Stream<List<ChatMessage>> _messageStream =
      widget.repository.watchMessages(widget.conversationId);
  bool _sending = false;
  ChatMessage? _replyTo;

  @override
  void dispose() {
    _composerController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _composerController.text;
    if (text.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.repository.sendText(
        conversationId: widget.conversationId,
        text: text,
        replyToMessageId: _replyTo?.id,
      );
      _composerController.clear();
      if (mounted) setState(() => _replyTo = null);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mesaj gönderilemedi: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title),
            Text(
              'Cihazda kayıtlı sohbet',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Material(
            color: colors.secondaryContainer,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mesajlar bu cihazda şifreli saklanır. Karşı cihaza iletim, P2P bağlantısı tamamlandığında etkinleşecek.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _messageStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Mesajlar yüklenemedi.'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data!;
                final messageById = {for (final item in messages) item.id: item};
                if (messages.isEmpty) {
                  return const Center(child: Text('Henüz mesaj yok. İlk mesajı sen gönder.'));
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[messages.length - 1 - index];
                    final isMine = message.senderId == 'local-user';
                    final reply = message.replyToMessageId == null ? null : messageById[message.replyToMessageId];
                    return _MessageBubble(
                      message: message,
                      isMine: isMine,
                      repository: widget.repository,
                      replyPreview: reply?.text ?? (message.replyToMessageId == null ? null : 'Yanıtlanan mesaj artık görünmüyor'),
                      onReply: () => setState(() => _replyTo = message),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_replyTo != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                        border: Border(left: BorderSide(color: colors.primary, width: 3)),
                      ),
                      child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Yanıtlanıyor', style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold)),
                          Text(_replyTo!.text ?? '[${_replyTo!.kind.name}]', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ])),
                        IconButton(tooltip: 'Yanıtı iptal et', onPressed: () => setState(() => _replyTo = null), icon: const Icon(Icons.close, size: 18)),
                      ]),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('chat-message-composer'),
                      controller: _composerController,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Mesaj yaz',
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Gönder',
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.isMine, required this.repository, required this.onReply, this.replyPreview});

  final ChatMessage message;
  final bool isMine;
  final ChatRepository repository;
  final VoidCallback onReply;
  final String? replyPreview;

  Future<void> _selectAction(BuildContext context, String action) async {
    try {
      if (action == 'edit') {
        final controller = TextEditingController(text: message.text ?? '');
        final updated = await showDialog<String>(context: context, builder: (context) => AlertDialog(
          title: const Text('Mesajı düzenle'),
          content: TextField(controller: controller, autofocus: true, minLines: 1, maxLines: 5),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Kaydet'))],
        ));
        controller.dispose();
        if (updated != null && updated.trim().isNotEmpty) await repository.editText(message.id, updated);
      } else if (action == 'reply') {
        onReply();
      } else if (action == 'delete') {
        await repository.deleteMessageForMe(message.id);
      } else if (action.startsWith('react:')) {
        await repository.toggleReaction(message.id, action.substring(6), 'local-user');
      }
    } catch (error) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('İşlem başarısız: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final time = TimeOfDay.fromDateTime(message.createdAt.toLocal()).format(context);
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: PopupMenuButton<String>(
        tooltip: 'Mesaj seçenekleri',
        onSelected: (action) => _selectAction(context, action),
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'react:👍', child: Text('👍 Beğen')),
          const PopupMenuItem(value: 'react:❤️', child: Text('❤️ Kalp')),
          const PopupMenuItem(value: 'react:😂', child: Text('😂 Gül')),
          const PopupMenuItem(value: 'react:😮', child: Text('😮 Şaşır')),
          const PopupMenuItem(value: 'react:🙏', child: Text('🙏 Teşekkür')),
          const PopupMenuItem(value: 'reply', child: Text('Yanıtla')),
          if (isMine && message.kind == MessageKind.text) const PopupMenuItem(value: 'edit', child: Text('Düzenle')),
          const PopupMenuItem(value: 'delete', child: Text('Benim için sil')),
        ],
        child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(13, 9, 10, 7),
        decoration: BoxDecoration(
          color: isMine ? colors.primaryContainer : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(17),
            topRight: const Radius.circular(17),
            bottomLeft: Radius.circular(isMine ? 17 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 17),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.replyToMessageId != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(color: colors.surface.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(7)),
                child: Text(replyPreview ?? 'Yanıtlanan mesaj', maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                message.text ?? '[${message.kind.name}]',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
            if (message.isEdited) const Align(alignment: Alignment.centerLeft, child: Text('düzenlendi', style: TextStyle(fontSize: 10))),
            if (message.reactions.isNotEmpty) ...[
              const SizedBox(height: 5),
              Wrap(spacing: 4, runSpacing: 3, children: message.reactions.entries.map((entry) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: colors.surface.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(12)),
                child: Text('${entry.key} ${entry.value.length}', style: Theme.of(context).textTheme.labelSmall),
              )).toList()),
            ],
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time, style: Theme.of(context).textTheme.labelSmall),
                if (isMine) ...[
                  const SizedBox(width: 4),
                  Icon(
                    switch (message.deliveryState) {
                      MessageDeliveryState.pending => Icons.schedule,
                      MessageDeliveryState.sent => Icons.check,
                      MessageDeliveryState.delivered => Icons.done_all,
                      MessageDeliveryState.read => Icons.done_all,
                      MessageDeliveryState.failed => Icons.error_outline,
                    },
                    size: 15,
                    color: switch (message.deliveryState) {
                      MessageDeliveryState.read => colors.primary,
                      MessageDeliveryState.failed => colors.error,
                      _ => colors.onSurfaceVariant,
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}
