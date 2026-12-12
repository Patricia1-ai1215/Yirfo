import 'dart:math' as math;

import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/ui/app_material.dart';

Future<String?> showQrCheckInScanner(BuildContext context) async {
  final result = await showDialog<String>(
    context: context,
    builder: (_) => const QrCheckInScannerDialog(),
  );
  if (result != '__manual_entry__' || !context.mounted) return result;
  return _showManualTokenDialog(context);
}

class QrCheckInScannerDialog extends StatefulWidget {
  const QrCheckInScannerDialog({super.key});

  @override
  State<QrCheckInScannerDialog> createState() => _QrCheckInScannerDialogState();
}

class _QrCheckInScannerDialogState extends State<QrCheckInScannerDialog> {
  late final MobileScannerController _controller;
  bool _detected = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: SizedBox(
      width: 380,
      height: math.min(500, MediaQuery.sizeOf(context).height * 0.8),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Scanner un QR code',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: MobileScanner(
                controller: _controller,
                errorBuilder: (context, error) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Caméra indisponible. Autorisez son accès ou saisissez le code manuellement.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                onDetect: (capture) {
                  if (_detected) return;
                  final token = capture.barcodes
                      .map((barcode) => barcode.rawValue?.trim())
                      .whereType<String>()
                      .firstWhere(
                        (value) => value.isNotEmpty,
                        orElse: () => '',
                      );
                  if (token.isEmpty) return;
                  _detected = true;
                  Navigator.pop(context, token);
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextButton.icon(
              onPressed: () => Navigator.pop(context, '__manual_entry__'),
              icon: const Icon(Icons.keyboard_alt_outlined),
              label: const Text('Saisir le code manuellement'),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<String?> _showManualTokenDialog(BuildContext context) async {
  final controller = TextEditingController();
  try {
    return await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Saisir le code QR'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Code du rendez-vous',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}
