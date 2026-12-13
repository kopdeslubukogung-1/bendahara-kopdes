import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import 'secure_screen_wrapper.dart';

/// Prompts the user for their 6-digit Transaction PIN with Android FLAG_SECURE active.
Future<String?> showTransactionPinDialog(
  BuildContext context, {
  required String title,
  required String description,
  String confirmLabel = 'Konfirmasi',
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _TransactionPinDialog(
      title: title,
      description: description,
      confirmLabel: confirmLabel,
    ),
  );
}

class _TransactionPinDialog extends StatefulWidget {
  const _TransactionPinDialog({
    required this.title,
    required this.description,
    required this.confirmLabel,
  });

  final String title;
  final String description;
  final String confirmLabel;

  @override
  State<_TransactionPinDialog> createState() => _TransactionPinDialogState();
}

class _TransactionPinDialogState extends State<_TransactionPinDialog> {
  final _pinController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _pinController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      setState(() => _errorText = 'PIN Transaksi wajib tepat 6 digit angka.');
      return;
    }
    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    return SecureScreenWrapper(
      child: AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.lock_outline, color: AppTheme.primaryRed),
            const SizedBox(width: 8),
            Expanded(child: Text(widget.title)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.description,
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _pinController,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'PIN Transaksi (6 digit)',
                errorText: _errorText,
                counterText: '',
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: _submit,
            child: Text(widget.confirmLabel),
          ),
        ],
      ),
    );
  }
}
