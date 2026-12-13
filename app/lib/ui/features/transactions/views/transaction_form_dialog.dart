import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/feature_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/ledger_models.dart';
import '../../../core/pin_input_dialog.dart';

Future<bool?> showTransactionFormDialog(
  BuildContext context,
  WidgetRef ref, {
  TxType initialType = TxType.outflow,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _TransactionFormDialog(initialType: initialType),
  );
}

class _TransactionFormDialog extends ConsumerStatefulWidget {
  const _TransactionFormDialog({required this.initialType});

  final TxType initialType;

  @override
  ConsumerState<_TransactionFormDialog> createState() =>
      _TransactionFormDialogState();
}

class _TransactionFormDialogState
    extends ConsumerState<_TransactionFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  late TxType _type;
  late String _dateIso;
  late String _idempotencyKey;

  List<CategoryModel> _categories = [];
  String? _selectedCategoryId;
  bool _loadingCategories = true;
  bool _submitting = false;
  String? _error;
  bool _lastErrorWasNetwork = false;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _dateIso = Formatters.todayIsoWib();
    _idempotencyKey = ref.read(ledgerApiServiceProvider).newIdempotencyKey();
    _loadCategories();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() => _loadingCategories = true);
    try {
      final list = await ref
          .read(ledgerApiServiceProvider)
          .fetchCategories(includeInactive: false);
      if (!mounted) return;
      setState(() {
        _categories = list;
        _syncSelectedCategory();
      });
    } on ApiException catch (err) {
      if (mounted) {
        setState(() {
          _error = err.message;
          _lastErrorWasNetwork = err.isNetworkError;
        });
      }
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  List<CategoryModel> get _filteredCategories =>
      _categories.where((c) => c.type == _type).toList();

  void _syncSelectedCategory() {
    final matches = _filteredCategories;
    if (matches.isEmpty) {
      _selectedCategoryId = null;
    } else if (!matches.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = matches.first.id;
    }
  }

  Future<void> _pickDate() async {
    final initial = DateTime.tryParse(_dateIso) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      final y = picked.year.toString().padLeft(4, '0');
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      setState(() => _dateIso = '$y-$m-$d');
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      setState(() => _error = 'Pilih kategori terlebih dahulu.');
      return;
    }

    final amount = int.tryParse(_amountCtrl.text.trim()) ?? 0;
    final pin = await showTransactionPinDialog(
      context,
      title: 'Konfirmasi ${_type.label}',
      description:
          'Simpan ${_type.label} sebesar ${Formatters.rupiah(amount)} pada Kas Tunai?',
      confirmLabel: 'Simpan Transaksi',
    );
    if (pin == null || !mounted) return;

    setState(() {
      _submitting = true;
      _error = null;
      _lastErrorWasNetwork = false;
    });

    try {
      await ref.read(ledgerApiServiceProvider).createTransaction(
            type: _type,
            categoryId: _selectedCategoryId!,
            amount: amount,
            transactionDate: _dateIso,
            description: _descCtrl.text.trim(),
            referenceNo: _refCtrl.text.trim(),
            pin: pin,
            idempotencyKey: _idempotencyKey,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (err) {
      if (mounted) {
        setState(() {
          _error = err.message;
          _lastErrorWasNetwork = err.isNetworkError;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _saveAsOfflineDraft() async {
    if (!_formKey.currentState!.validate() || _selectedCategoryId == null) {
      return;
    }
    final cat = _filteredCategories.firstWhere(
      (c) => c.id == _selectedCategoryId,
    );
    final draft = OfflineDraftModel(
      idempotencyKey: _idempotencyKey,
      type: _type,
      categoryId: cat.id,
      categoryName: cat.name,
      amount: int.parse(_amountCtrl.text.trim()),
      transactionDate: _dateIso,
      description: _descCtrl.text.trim(),
      referenceNo: _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
      createdAtIso: DateTime.now().toUtc().toIso8601String(),
    );
    await ref.read(ledgerRepositoryProvider).saveOfflineDraft(draft);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tersimpan sebagai Draft Lokal Terenkripsi.'),
        ),
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = _filteredCategories;

    return AlertDialog(
      title: const Text('Catat Transaksi Kas Tunai'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<TxType>(
                  segments: const [
                    ButtonSegment(
                      value: TxType.inflow,
                      label: Text('Kas Masuk'),
                      icon: Icon(Icons.arrow_downward),
                    ),
                    ButtonSegment(
                      value: TxType.outflow,
                      label: Text('Pengeluaran'),
                      icon: Icon(Icons.arrow_upward),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (set) {
                    setState(() {
                      _type = set.first;
                      _syncSelectedCategory();
                    });
                  },
                ),
                const SizedBox(height: 14),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.expenseRed.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: AppTheme.expenseRed,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_loadingCategories)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategoryId,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: cats
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedCategoryId = v),
                    validator: (v) =>
                        v == null ? 'Kategori wajib dipilih.' : null,
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Nominal (Rupiah)',
                    prefixText: 'Rp ',
                  ),
                  validator: (v) {
                    final parsed = int.tryParse(v ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Masukkan nominal bulat lebih dari 0.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tanggal Transaksi',
                      suffixIcon: Icon(Icons.calendar_today, size: 18),
                    ),
                    child: Text(Formatters.accountingDate(_dateIso)),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Uraian / Keterangan',
                  ),
                  validator: (v) => (v == null || v.trim().length < 3)
                      ? 'Uraian minimal 3 karakter.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _refCtrl,
                  decoration: const InputDecoration(
                    labelText: 'No. Kwitansi / Nota Fisik (Opsional)',
                    hintText: 'Misal: KW-2026-12-001',
                  ),
                ),
                if (_lastErrorWasNetwork && _selectedCategoryId != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saveAsOfflineDraft,
                    icon: const Icon(Icons.save_alt),
                    label: const Text('Simpan sebagai Draft Lokal (Offline)'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: (_submitting || _loadingCategories) ? null : _submit,
          child: Text(_submitting ? 'Menyimpan...' : 'Lanjut PIN & Simpan'),
        ),
      ],
    );
  }
}
