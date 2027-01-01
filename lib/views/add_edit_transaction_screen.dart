import 'package:flutter/material.dart';
import '../l10n/category_l10n.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/transaction.dart';
import '../providers/finance_provider.dart';
import '../utils/currency_helper.dart';
import '../utils/date_helper.dart';
import '../utils/thousands_input_formatter.dart';

class AddEditTransactionScreen extends StatefulWidget {
  final FinanceProvider provider;
  final Transaction? initialTransaction;

  const AddEditTransactionScreen({
    super.key,
    required this.provider,
    this.initialTransaction,
  });

  @override
  State<AddEditTransactionScreen> createState() => _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState extends State<AddEditTransactionScreen> {
  final _formKey = GlobalKey<FormState>();

  late TransactionType _selectedType;
  String? _selectedWalletId;
  late TextEditingController _titleController;
  late TextEditingController _amountController;
  late TextEditingController _noteController;
  late DateTime _selectedDate;
  TransactionCategory? _selectedCategory;

  bool get isEditing => widget.initialTransaction != null;

  @override
  void initState() {
    super.initState();
    final provider = widget.provider;
    final initial = widget.initialTransaction;

    if (initial != null) {
      _selectedType = initial.type;
      _selectedWalletId = provider.hasWallet(initial.walletId)
          ? initial.walletId
          : (provider.wallets.isNotEmpty ? provider.wallets.first.id : null);
      _titleController = TextEditingController(text: initial.title);
      _amountController = TextEditingController(
        text: CurrencyHelper.formatNumber(initial.amount),
      );
      _noteController = TextEditingController(text: initial.note ?? '');
      _selectedDate = initial.date;
      // Re-resolve lewat provider: kategori custom hanya dikenali lewat
      // daftar custom saat ini, bukan objek kategori yang dibawa transaksi.
      _selectedCategory = provider.getCategoryById(initial.category.id);
      // Kalau ID kategorinya sudah tidak dikenal (yatim), kembalikan ke
      // kategori default pertama agar chip kategori tetap valid.
      if (!provider.hasCategory(initial.category.id)) {
        final fallbacks = provider.getCategoriesByType(_selectedType);
        if (fallbacks.isNotEmpty) {
          _selectedCategory = fallbacks.first;
        }
      }
    } else {
      _selectedType = TransactionType.expense;
      _selectedWalletId =
          provider.wallets.isNotEmpty ? provider.wallets.first.id : null;
      _titleController = TextEditingController();
      _amountController = TextEditingController();
      _noteController = TextEditingController();
      _selectedDate = DateTime.now();
      final categories = provider.getCategoriesByType(_selectedType);
      _selectedCategory = categories.isNotEmpty ? categories.first : null;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onTypeChanged(Set<TransactionType> newSelection) {
    final newType = newSelection.first;
    if (newType != _selectedType) {
      setState(() {
        _selectedType = newType;
        final categories = widget.provider.getCategoriesByType(_selectedType);
        _selectedCategory = categories.isNotEmpty ? categories.first : null;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );

    if (picked != null) {
      setState(() {
        // Pertahankan jam/menit saat ini jika tanggal sama
        final now = DateTime.now();
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          now.hour,
          now.minute,
        );
      });
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final l10n = AppLocalizations.of(context)!;
    final amount = CurrencyHelper.parse(_amountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.amountMustBePositive)),
      );
      return;
    }

    final selectedCategory = _selectedCategory;
    if (selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.noCategoriesForType)),
      );
      return;
    }

    final selectedWalletId = _selectedWalletId;
    if (selectedWalletId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.noWalletsYet)),
      );
      return;
    }

    final newTransaction = Transaction(
      id: widget.initialTransaction?.id ?? 'tx_${DateTime.now().millisecondsSinceEpoch}',
      title: _titleController.text.trim(),
      amount: amount,
      type: _selectedType,
      category: selectedCategory,
      date: _selectedDate,
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
      walletId: selectedWalletId,
    );

    if (isEditing) {
      widget.provider.updateTransaction(newTransaction);
    } else {
      widget.provider.addTransaction(newTransaction);
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Gunakan kategori dinamis dari provider (default + custom)
    final currentCategories = widget.provider.getCategoriesByType(_selectedType);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? l10n.editRecordTitle : l10n.addRecordTitle),
        centerTitle: true,
        actions: [
          if (isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: l10n.deleteRecordAction,
              onPressed: () async {
                final navigator = Navigator.of(context);
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(l10n.deleteRecordTitle),
                    content: Text(l10n.deleteRecordMessage),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(l10n.cancel),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.error,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(l10n.delete),
                      ),
                    ],
                  ),
                );

                if (!mounted) return;
                if (confirm == true) {
                  widget.provider.deleteTransaction(widget.initialTransaction!.id);
                  navigator.pop();
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              // Segmented Button Tipe Transaksi
              SegmentedButton<TransactionType>(
                segments: [
                  ButtonSegment<TransactionType>(
                    value: TransactionType.income,
                    label: Text(l10n.income),
                    icon: const Icon(Icons.arrow_downward_rounded),
                  ),
                  ButtonSegment<TransactionType>(
                    value: TransactionType.expense,
                    label: Text(l10n.expense),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ],
                selected: {_selectedType},
                onSelectionChanged: _onTypeChanged,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: _selectedType == TransactionType.expense
                      ? Colors.redAccent.withValues(alpha: 0.15)
                      : Colors.teal.withValues(alpha: 0.15),
                  selectedForegroundColor: _selectedType == TransactionType.expense
                      ? Colors.redAccent
                      : Colors.teal,
                ),
              ),
              const SizedBox(height: 16),

              // Pilih Jenis Uang / Dompet (dinamis sesuai daftar user)
              Text(
                l10n.paymentMethod,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final wallets = widget.provider.wallets;
                  if (wallets.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        l10n.noWalletsYet,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.error,
                        ),
                      ),
                    );
                  }
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: wallets.map((w) {
                      final isSelected = _selectedWalletId == w.id;
                      final displayColor = w.adaptiveColor(context);
                      return ChoiceChip(
                        avatar: Icon(
                          w.icon,
                          size: 18,
                          color:
                              isSelected ? colorScheme.onPrimary : displayColor,
                        ),
                        label: Text(w.name),
                        selected: isSelected,
                        selectedColor: displayColor,
                        // Centang selalu hijau (bukan abu-abu bawaan Material 3).
                        // Gunakan hijau terang agar tetap kontras di atas warna
                        // dompet yang gelap (mis. Cash hijau tua).
                        checkmarkColor: Colors.greenAccent,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? colorScheme.onPrimary
                              : colorScheme.onSurface,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _selectedWalletId = w.id);
                          }
                        },
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 24),

              // Input Nominal
              Text(
                l10n.amountLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: const [
                  ThousandsSeparatorInputFormatter(),
                ],
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: _selectedType == TransactionType.expense
                      ? Colors.redAccent
                      : Colors.teal,
                ),
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  prefixStyle: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: _selectedType == TransactionType.expense
                        ? Colors.redAccent
                        : Colors.teal,
                  ),
                  hintText: '0',
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return l10n.amountRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Input Judul
              Text(
                l10n.transactionTitleLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: l10n.transactionTitleHint,
                  prefixIcon: const Icon(Icons.edit_note_rounded),
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return l10n.transactionTitleRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Pilih Kategori
              Text(
                l10n.categoryLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              if (currentCategories.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.noCategoriesForType,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: currentCategories.map((cat) {
                    final isSelected = _selectedCategory?.id == cat.id;
                    return ChoiceChip(
                      avatar: Icon(
                        cat.icon,
                        size: 18,
                        color: isSelected
                            ? colorScheme.onPrimary
                            : cat.adaptiveColor(context),
                      ),
                      label: Text(cat.localized(context)),
                      selected: isSelected,
                      selectedColor: colorScheme.primary,
                      labelStyle: TextStyle(
                        color: isSelected ? colorScheme.onPrimary : colorScheme.onSurface,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedCategory = cat);
                        }
                      },
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 24),

              // Pemilih Tanggal
              Text(
                l10n.dateLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today_rounded, size: 20, color: colorScheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          DateHelper.formatFullDate(_selectedDate),
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Input Catatan Tambahan (Opsional)
              Text(
                l10n.noteOptionalLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: l10n.noteHint,
                  prefixIcon: const Icon(Icons.notes_rounded),
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Tombol Simpan
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(isEditing ? l10n.updateRecord : l10n.saveTransaction),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
