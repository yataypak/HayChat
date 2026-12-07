import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/webrtc_data_link.dart';

/// Diagnostic direct-link screen. It deliberately does not route private chat
/// messages until app-level E2EE and peer authentication are implemented.
class DirectPeerLinkPage extends StatefulWidget {
  const DirectPeerLinkPage({super.key});

  @override
  State<DirectPeerLinkPage> createState() => _DirectPeerLinkPageState();
}

class _DirectPeerLinkPageState extends State<DirectPeerLinkPage> {
  final _link = WebRtcDataLink();
  final _offerController = TextEditingController();
  final _answerController = TextEditingController();
  final _messageController = TextEditingController();
  final _expectedPeerIdController = TextEditingController();
  final _received = <String>[];
  StreamSubscription<String>? _incomingSubscription;
  StreamSubscription<String>? _stateSubscription;
  String _state = 'Bağlantı kurulmadı';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _incomingSubscription = _link.incomingMessages.listen((message) {
      if (mounted) setState(() => _received.insert(0, message));
    });
    _stateSubscription = _link.connectionStates.listen((state) {
      if (mounted) setState(() => _state = state);
    });
  }

  @override
  void dispose() {
    _incomingSubscription?.cancel();
    _stateSubscription?.cancel();
    _offerController.dispose();
    _answerController.dispose();
    _messageController.dispose();
    _expectedPeerIdController.dispose();
    unawaited(_link.close());
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('İşlem başarısız: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createOffer() async {
    final offer = await _link.createOffer();
    _offerController.text = offer;
    await Clipboard.setData(ClipboardData(text: offer));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bağlantı teklifi oluşturuldu ve kopyalandı.')),
      );
    }
  }

  Future<void> _createAnswer() async {
    final answer = await _link.acceptOffer(
      _offerController.text.trim(),
      expectedDeviceId: _expectedPeerIdController.text.trim(),
    );
    _answerController.text = answer;
    await Clipboard.setData(ClipboardData(text: answer));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yanıt oluşturuldu ve kopyalandı. Teklifi gönderen cihaza ilet.')),
      );
    }
  }

  Future<void> _applyAnswer() async {
    await _link.acceptAnswer(
      _answerController.text.trim(),
      expectedDeviceId: _expectedPeerIdController.text.trim(),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yanıt uygulandı. ICE bağlantısı kurulmaya çalışılıyor.')),
      );
    }
  }

  Future<void> _sendTestMessage() async {
    final value = _messageController.text.trim();
    if (value.isEmpty) return;
    await _link.sendText(value);
    _messageController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Doğrudan cihaz bağlantısı')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Bağlantı durumu', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(_state),
                  const SizedBox(height: 8),
                  const Text(
                    'Bu ekran deneysel WebRTC veri kanalı testidir. Teklif ve yanıtlar cihazın Ed25519 anahtarıyla imzalanır. Karşı tarafın QR davetinden doğruladığın cihaz kimliğini aşağıya girmen gerekir. Bu, uygulama düzeyinde uçtan uca mesaj şifrelemesi sağlamaz; gerçek özel mesajları bu test kanalından göndermeyin.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _expectedPeerIdController,
            decoration: const InputDecoration(
              labelText: 'Karşı cihaz kimliği (QR parmak izi)',
              hintText: 'QR davetini tarayıp doğruladığın deviceId',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'B cihazı: teklifi yanıtlarken A cihazının kimliğini gir. A cihazı: yanıtı uygularken B cihazının kimliğini gir.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : () => _run(_createOffer),
            icon: const Icon(Icons.call_made),
            label: const Text('Bağlantı teklifi oluştur (A cihazı)'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _offerController,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Teklif (SDP JSON)',
              hintText: 'Diğer cihazdan aldığın teklifi buraya yapıştır',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(_createAnswer),
            icon: const Icon(Icons.reply),
            label: const Text('Teklifi yanıtla (B cihazı)'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _answerController,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Yanıt (SDP JSON)',
              hintText: 'Diğer cihazdan aldığın yanıtı buraya yapıştır',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(_applyAnswer),
            icon: const Icon(Icons.link),
            label: const Text('Yanıtı uygula (A cihazı)'),
          ),
          const Divider(height: 28),
          const Text('Test veri kanalı', style: TextStyle(fontWeight: FontWeight.bold)),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  decoration: const InputDecoration(hintText: 'Test mesajı'),
                ),
              ),
              IconButton.filled(
                onPressed: _busy || !_link.isOpen ? null : () => _run(_sendTestMessage),
                icon: const Icon(Icons.send),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._received.map((message) => ListTile(
                dense: true,
                leading: const Icon(Icons.south_west),
                title: Text(message),
              )),
        ],
      ),
    );
  }
}
