import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/device_identity_service.dart';

class DevicePairingPage extends StatefulWidget {
  const DevicePairingPage({super.key});

  @override
  State<DevicePairingPage> createState() => _DevicePairingPageState();
}

class _DevicePairingPageState extends State<DevicePairingPage> {
  final _identity = DeviceIdentityService();
  late final Future<String> _invitation = _identity.createQrInvitation();
  bool _processing = false;
  String? _scanMessage;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    String? raw;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value != null && value.isNotEmpty) {
        raw = value;
        break;
      }
    }
    if (raw == null) return;
    setState(() => _processing = true);
    try {
      final invitation = await DeviceInvitationCodec.verify(raw);
      if (!mounted) return;
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Cihaz imzası doğrulandı'),
          content: SelectableText(
            'Cihaz kimliği: ' + invitation.deviceId + '\n\n'
            'Parmak izini karşı tarafla başka bir kanaldan karşılaştır. '
            'Onay, cihazın açık anahtarını güvenilir listeye kaydeder; '
            'tek başına mesajlaşma bağlantısı kurmaz.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Güvenilir olarak ekle'),
            ),
          ],
        ),
      );
      if (approved == true) {
        await _identity.trustDevice(invitation);
        if (mounted) {
          setState(() => _scanMessage =
              'Cihaz güvenilir listeye eklendi: ' + invitation.deviceId);
        }
      } else if (mounted) {
        setState(() => _scanMessage = 'Cihaz eklenmedi.');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _scanMessage = 'QR daveti geçersiz: $error');
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Güvenli cihaz daveti'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.qr_code_2), text: 'QR kodum'),
              Tab(icon: Icon(Icons.qr_code_scanner), text: 'QR tara'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Center(
              child: FutureBuilder<String>(
                future: _invitation,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Cihaz anahtarı oluşturulamadı. Güvenli depolama ayarlarını kontrol et.'),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const CircularProgressIndicator();
                  }
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Bu QR kodu cihaz davetini ve açık anahtarını içerir.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        QrImageView(
                          data: snapshot.data!,
                          version: QrVersions.auto,
                          size: 270,
                          backgroundColor: Colors.white,
                          errorCorrectionLevel: QrErrorCorrectLevel.H,
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'QR kodu tek başına mesajlaşma bağlantısı kurmaz. İlk eşleştirmede parmak izini karşılaştır.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Column(
              children: [
                Expanded(
                  child: MobileScanner(
                    onDetect: _onDetect,
                    errorBuilder: (context, error, child) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('Kamera açılamadı: ${error.errorCode}'),
                      ),
                    ),
                  ),
                ),
                if (_processing) const LinearProgressIndicator(),
                if (_scanMessage != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_scanMessage!, textAlign: TextAlign.center),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
