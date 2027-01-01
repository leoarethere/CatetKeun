import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:catat_keuangan/models/category.dart';
import 'package:catat_keuangan/models/transaction.dart';
import 'package:catat_keuangan/providers/finance_provider.dart';
import 'package:catat_keuangan/utils/currency_helper.dart';
import 'package:catat_keuangan/utils/date_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CurrencyHelper Tests', () {
    test('Format rupiah works correctly', () {
      final formatted = CurrencyHelper.format(150000);
      expect(formatted.contains('150.000'), isTrue);
      expect(formatted.contains('Rp'), isTrue);
    });

    test('Parse string to number works', () {
      expect(CurrencyHelper.parse('Rp 50.000'), 50000.0);
      expect(CurrencyHelper.parse('100000'), 100000.0);
      expect(CurrencyHelper.parse(''), isNull);
    });
  });

  group('DateHelper Tests', () {
    setUpAll(() async {
      await DateHelper.ensureInitialized();
    });

    test('Format month year returns correct month name', () async {
      final date = DateTime(2026, 9, 29);
      final result = DateHelper.formatMonthYear(date);
      expect(result, 'September 2026');
    });

    test('isSameMonth checks month and year', () {
      final a = DateTime(2026, 9, 1);
      final b = DateTime(2026, 9, 29);
      final c = DateTime(2026, 8, 29);
      expect(DateHelper.isSameMonth(a, b), isTrue);
      expect(DateHelper.isSameMonth(a, c), isFalse);
    });
  });

  group('FinanceProvider Tests', () {
    test('Add, update, and delete transactions update calculations', () async {
      final provider = FinanceProvider();
      await provider.initialize();

      final initialCount = provider.allTransactions.length;
      final newTx = Transaction(
        id: 'test_1',
        title: 'Uji Coba Pemasukan',
        amount: 500000,
        type: TransactionType.income,
        category: TransactionCategory.getById('inc_salary'),
        date: DateTime.now(),
      );

      await provider.addTransaction(newTx);
      expect(provider.allTransactions.length, initialCount + 1);

      final updatedTx = newTx.copyWith(title: 'Uji Coba Pemasukan Diedit', amount: 600000);
      await provider.updateTransaction(updatedTx);
      expect(provider.allTransactions.first.title, 'Uji Coba Pemasukan Diedit');
      expect(provider.allTransactions.first.amount, 600000);

      await provider.deleteTransaction('test_1');
      expect(provider.allTransactions.length, initialCount);
    });

    test('Separates dynamic wallets while correctly calculating grand totals', () async {
      final provider = FinanceProvider();
      await provider.initialize();

      // Clear existing transactions to test pristine math
      for (final tx in List.of(provider.allTransactions)) {
        await provider.deleteTransaction(tx.id);
      }

      final now = DateTime.now();

      // Cash transactions: Masuk 200.000, Keluar 50.000 -> Saldo Cash 150.000
      await provider.addTransaction(Transaction(
        id: 'tx_cash_in',
        title: 'Cash Masuk',
        amount: 200000,
        type: TransactionType.income,
        category: TransactionCategory.getById('inc_salary'),
        date: now,
        walletId: 'cash',
      ));

      await provider.addTransaction(Transaction(
        id: 'tx_cash_out',
        title: 'Cash Keluar',
        amount: 50000,
        type: TransactionType.expense,
        category: TransactionCategory.getById('exp_food'),
        date: now,
        walletId: 'cash',
      ));

      // ShopeePay transactions: Masuk 500.000, Keluar 100.000 -> Saldo ShopeePay 400.000
      await provider.addTransaction(Transaction(
        id: 'tx_spay_in',
        title: 'ShopeePay Masuk',
        amount: 500000,
        type: TransactionType.income,
        category: TransactionCategory.getById('inc_salary'),
        date: now,
        walletId: 'shopeepay',
      ));

      await provider.addTransaction(Transaction(
        id: 'tx_spay_out',
        title: 'ShopeePay Keluar',
        amount: 100000,
        type: TransactionType.expense,
        category: TransactionCategory.getById('exp_shopping'),
        date: now,
        walletId: 'shopeepay',
      ));

      // Bank transactions: Masuk 1.000.000, Keluar 250.000 -> Saldo Bank 750.000
      await provider.addTransaction(Transaction(
        id: 'tx_bank_in',
        title: 'Bank Masuk',
        amount: 1000000,
        type: TransactionType.income,
        category: TransactionCategory.getById('inc_salary'),
        date: now,
        walletId: 'bank',
      ));

      await provider.addTransaction(Transaction(
        id: 'tx_bank_out',
        title: 'Bank Keluar',
        amount: 250000,
        type: TransactionType.expense,
        category: TransactionCategory.getById('exp_bills'),
        date: now,
        walletId: 'bank',
      ));

      // Check Cash metrics
      expect(provider.getWalletMonthIncome('cash'), 200000);
      expect(provider.getWalletMonthExpense('cash'), 50000);
      expect(provider.getWalletMonthBalance('cash'), 150000);
      expect(provider.getWalletTotalBalance('cash'), 150000);

      // Check ShopeePay metrics
      expect(provider.getWalletMonthIncome('shopeepay'), 500000);
      expect(provider.getWalletMonthExpense('shopeepay'), 100000);
      expect(provider.getWalletMonthBalance('shopeepay'), 400000);
      expect(provider.getWalletTotalBalance('shopeepay'), 400000);

      // Check Bank metrics
      expect(provider.getWalletMonthIncome('bank'), 1000000);
      expect(provider.getWalletMonthExpense('bank'), 250000);
      expect(provider.getWalletMonthBalance('bank'), 750000);
      expect(provider.getWalletTotalBalance('bank'), 750000);

      // Check Grand Totals (Cash + ShopeePay + Bank)
      expect(provider.currentMonthIncome, 1700000);
      expect(provider.currentMonthExpense, 400000);
      expect(provider.currentMonthBalance, 1300000);
      expect(provider.totalBalance, 1300000);

      // Check Filtering by walletId
      expect(provider.filteredTransactions.length, 6);

      provider.setWalletFilter('cash');
      expect(provider.filteredTransactions.length, 2);
      expect(provider.filteredTransactions.every((t) => t.walletId == 'cash'), isTrue);

      provider.setWalletFilter('shopeepay');
      expect(provider.filteredTransactions.length, 2);
      expect(provider.filteredTransactions.every((t) => t.walletId == 'shopeepay'), isTrue);

      provider.setWalletFilter('bank');
      expect(provider.filteredTransactions.length, 2);
      expect(provider.filteredTransactions.every((t) => t.walletId == 'bank'), isTrue);

      provider.setWalletFilter(null);
      expect(provider.filteredTransactions.length, 6);
    });

    test('Transaction serialization handles walletId with backward compatibility', () {
      final txCash = Transaction(
        id: '1',
        title: 'Tunai',
        amount: 10000,
        type: TransactionType.expense,
        category: TransactionCategory.getById('exp_food'),
        date: DateTime.now(),
        walletId: 'cash',
      );
      final jsonCash = txCash.toJson();
      expect(jsonCash['walletId'], 'cash');
      expect(Transaction.fromJson(jsonCash).walletId, 'cash');

      final txShopeePay = txCash.copyWith(walletId: 'shopeepay');
      final jsonShopeePay = txShopeePay.toJson();
      expect(jsonShopeePay['walletId'], 'shopeepay');
      expect(Transaction.fromJson(jsonShopeePay).walletId, 'shopeepay');

      final txBank = txCash.copyWith(walletId: 'bank');
      final jsonBank = txBank.toJson();
      expect(jsonBank['walletId'], 'bank');
      expect(Transaction.fromJson(jsonBank).walletId, 'bank');

      // Legacy 'paymentMethod': 'digital' maps to 'shopeepay'
      final legacyDigitalJson = {
        'id': 'legacy_dig',
        'title': 'Legacy Digital',
        'amount': 20000,
        'type': 'expense',
        'categoryId': 'exp_food',
        'date': DateTime.now().toIso8601String(),
        'paymentMethod': 'digital',
      };
      expect(Transaction.fromJson(legacyDigitalJson).walletId, 'shopeepay');

      // Legacy JSON without paymentMethod or walletId defaults to 'cash'
      final legacyJson = {
        'id': 'legacy_1',
        'title': 'Legacy Tx',
        'amount': 25000,
        'type': 'expense',
        'categoryId': 'exp_food',
        'date': DateTime.now().toIso8601String(),
      };
      final parsedLegacy = Transaction.fromJson(legacyJson);
      expect(parsedLegacy.walletId, 'cash');
    });

    test('Wallets can be added, renamed, and deleted when unused', () async {
      final provider = FinanceProvider();
      await provider.initialize();

      for (final tx in List.of(provider.allTransactions)) {
        await provider.deleteTransaction(tx.id);
      }

      final created = await provider.addWallet(
        name: 'BNI',
        icon: Icons.account_balance_rounded,
        color: const Color(0xFF1565C0),
      );
      expect(provider.hasWallet(created.id), isTrue);
      expect(provider.getWalletById(created.id).name, 'BNI');

      await provider.updateWallet(created.copyWith(name: 'BNI Taplus'));
      expect(provider.getWalletById(created.id).name, 'BNI Taplus');

      await provider.deleteWallet(created.id);
      expect(provider.hasWallet(created.id), isFalse);
    });

    test('Initial seeded categories are unlocked and can be edited or deleted when unused', () async {
      final provider = FinanceProvider();
      await provider.initialize();

      // Clear sample transactions so categories are unused
      for (final tx in List.of(provider.allTransactions)) {
        await provider.deleteTransaction(tx.id);
      }

      final expenseCategories = provider.getCategoriesByType(TransactionType.expense);
      expect(expenseCategories, isNotEmpty);

      final target = expenseCategories.first;
      expect(provider.canDeleteCategory(target).canDelete, isTrue);

      await provider.updateCategory(target.copyWith(name: 'Kuliner'));
      expect(provider.getCategoryById(target.id).name, 'Kuliner');

      await provider.deleteCategory(target.id);
      expect(provider.hasCategory(target.id), isFalse);
    });

    test('Category adaptive color brightens dark colors in dark mode', () {
      const darkBase = Color(0xFF3949AB); // Indigo 600
      final lightResolved = TransactionCategory.adaptColor(darkBase, Brightness.light);
      final darkResolved = TransactionCategory.adaptColor(darkBase, Brightness.dark);

      expect(lightResolved, darkBase);
      expect(HSLColor.fromColor(darkResolved).lightness, greaterThanOrEqualTo(0.67));
    });
  });
}
