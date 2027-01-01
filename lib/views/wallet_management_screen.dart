import 'package:flutter/material.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/category.dart';
import '../models/wallet.dart';
import '../providers/finance_provider.dart';

/// Screen untuk mengelola daftar jenis uang / dompet (CRUD).
class WalletManagementScreen extends StatelessWidget {
  final FinanceProvider provider;

  const WalletManagementScreen({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.manageWalletsTitle),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: provider,
        builder: (context, _) {
          final wallets = provider.wallets;

          if (wallets.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.noWalletsYet,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: wallets.length,
            itemBuilder: (context, index) {
              final wallet = wallets[index];
              final usageCount = provider.getWalletUsageCount(wallet.id);
              final displayColor = wallet.adaptiveColor(context);

              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.3),
                  ),
                ),
                color: colorScheme.surfaceContainerLowest,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: displayColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          wallet.icon,
                          color: displayColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              wallet.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              usageCount > 0
                                  ? l10n.categoryTransactionCount(usageCount)
                                  : l10n.notUsed,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colorScheme.outline),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                        onPressed: () => _showWalletDialog(
                          context,
                          initialWallet: wallet,
                        ),
                        tooltip: l10n.edit,
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: usageCount > 0
                              ? colorScheme.outline
                              : colorScheme.error,
                        ),
                        onPressed: () => _confirmDelete(context, wallet),
                        tooltip: usageCount > 0
                            ? l10n.walletInUseTooltip
                            : l10n.delete,
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showWalletDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.addWallet),
      ),
    );
  }

  Future<void> _showWalletDialog(
    BuildContext context, {
    Wallet? initialWallet,
  }) async {
    final result = await showDialog<Wallet>(
      context: context,
      builder: (_) => _WalletFormDialog(
        provider: provider,
        initialWallet: initialWallet,
      ),
    );

    if (result != null && context.mounted) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              initialWallet != null
                  ? l10n.walletUpdated(result.name)
                  : l10n.walletAdded(result.name),
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
    }
  }

  Future<void> _confirmDelete(BuildContext context, Wallet wallet) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);

    final check = provider.canDeleteWallet(wallet);
    if (!check.canDelete) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.walletStillUsed(check.usageCount)),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.delete_outline_rounded,
          color: Colors.red,
          size: 48,
        ),
        title: Text(l10n.deleteWalletTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.deleteWalletMessage(wallet.name),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.deleteCategoryUnusedInfo,
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await provider.deleteWallet(wallet.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.walletDeleted(wallet.name)),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
    } catch (e) {
      final msg = e is WalletException && e.error == WalletError.inUse
          ? l10n.walletStillUsed(e.usageCount)
          : l10n.actionFailed('$e');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
    }
  }
}

class _WalletFormDialog extends StatefulWidget {
  final FinanceProvider provider;
  final Wallet? initialWallet;

  const _WalletFormDialog({
    required this.provider,
    this.initialWallet,
  });

  @override
  State<_WalletFormDialog> createState() => _WalletFormDialogState();
}

class _WalletFormDialogState extends State<_WalletFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late IconData _selectedIcon;
  late Color _selectedColor;

  bool get isEditing => widget.initialWallet != null;

  static const List<Color> _availableColors = [
    Color(0xFF2E7D32), // Green
    Color(0xFFEE4D2D), // Shopee Orange
    Color(0xFF1565C0), // Bank Blue
    Color(0xFF00897B), // Teal
    Color(0xFF8E24AA), // Purple
    Color(0xFFE53935), // Red
    Color(0xFFEF6C00), // Orange
    Color(0xFF3949AB), // Indigo
    Color(0xFFD81B60), // Pink
    Color(0xFF6D4C41), // Brown
    Color(0xFF546E7A), // Blue Grey
    Color(0xFF757575), // Grey
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialWallet?.name ?? '',
    );
    _selectedIcon = widget.initialWallet?.icon ?? availableWalletIcons.first;
    _selectedColor = widget.initialWallet?.color ?? _availableColors.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (isEditing) {
      final updated = widget.initialWallet!.copyWith(
        name: _nameController.text.trim(),
        icon: _selectedIcon,
        color: _selectedColor,
      );
      await widget.provider.updateWallet(updated);
      if (mounted) Navigator.pop(context, updated);
    } else {
      final created = await widget.provider.addWallet(
        name: _nameController.text.trim(),
        icon: _selectedIcon,
        color: _selectedColor,
      );
      if (mounted) Navigator.pop(context, created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final displayColor = TransactionCategory.adaptColor(
      _selectedColor,
      theme.brightness,
    );

    return AlertDialog(
      title: Text(isEditing ? l10n.editWalletTitle : l10n.addWallet),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: displayColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(_selectedIcon, color: displayColor, size: 32),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                l10n.walletNameLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: l10n.walletNameHint,
                  prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return l10n.walletNameRequired;
                  }
                  if (val.trim().length > 30) {
                    return l10n.categoryNameMax30;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Text(
                l10n.pickIcon,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 48,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: availableWalletIcons.length,
                  itemBuilder: (ctx, index) {
                    final icon = availableWalletIcons[index];
                    final isSelected = icon == _selectedIcon;
                    return InkWell(
                      onTap: () => setState(() => _selectedIcon = icon),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 40,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? displayColor.withValues(alpha: 0.2)
                              : null,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          icon,
                          size: 24,
                          color: isSelected
                              ? displayColor
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.pickColor,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _availableColors.map((color) {
                  final isSelected = color == _selectedColor;
                  final swatchColor = TransactionCategory.adaptColor(
                    color,
                    theme.brightness,
                  );
                  return InkWell(
                    onTap: () => setState(() => _selectedColor = color),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: swatchColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? colorScheme.onSurface
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 20,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(isEditing ? l10n.save : l10n.add),
        ),
      ],
    );
  }
}
