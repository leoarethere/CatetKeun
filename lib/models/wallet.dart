import 'package:flutter/material.dart';
import 'category.dart';

/// Daftar ikon yang boleh dipakai jenis uang / dompet.
///
/// Dipakai bersama oleh pemilih ikon (UI) dan [walletIconFromCodePoint]
/// agar ikon tetap aman untuk tree-shaking.
const List<IconData> availableWalletIcons = [
  Icons.payments_rounded,
  Icons.account_balance_wallet_rounded,
  Icons.account_balance_rounded,
  Icons.credit_card_rounded,
  Icons.qr_code_2_rounded,
  Icons.savings_rounded,
  Icons.smartphone_rounded,
  Icons.storefront_rounded,
  Icons.currency_exchange_rounded,
  Icons.wallet_rounded,
  Icons.monetization_on_rounded,
  Icons.local_atm_rounded,
];

IconData walletIconFromCodePoint(int cp) => availableWalletIcons.firstWhere(
      (i) => i.codePoint == cp,
      orElse: () => Icons.account_balance_wallet_rounded,
    );

enum WalletError {
  inUse,
  notFound,
}

class WalletException implements Exception {
  final WalletError error;
  final int usageCount;

  const WalletException(this.error, {this.usageCount = 0});

  @override
  String toString() => 'WalletException(${error.name}, usage: $usageCount)';
}

class WalletDeleteCheck {
  final WalletError? error;
  final int usageCount;

  const WalletDeleteCheck({this.error, this.usageCount = 0});

  bool get canDelete => error == null;
}

class Wallet {
  final String id;
  final String name;
  final IconData icon;
  final Color color;

  const Wallet({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
  });

  /// Mengembalikan warna dompet yang disesuaikan dengan tema (terang/gelap).
  Color adaptiveColor(BuildContext context) {
    return TransactionCategory.adaptColor(color, Theme.of(context).brightness);
  }

  Wallet copyWith({
    String? id,
    String? name,
    IconData? icon,
    Color? color,
  }) {
    return Wallet(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      color: color ?? this.color,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'iconCodePoint': icon.codePoint,
      'colorValue': color.toARGB32(),
    };
  }

  factory Wallet.fromJson(Map<String, dynamic> json) {
    final iconCodePoint = json['iconCodePoint'] as int;
    final colorValue = json['colorValue'] as int;
    return Wallet(
      id: json['id'] as String,
      name: json['name'] as String,
      icon: walletIconFromCodePoint(iconCodePoint),
      color: Color(colorValue),
    );
  }

  static const List<Wallet> defaultWallets = [
    Wallet(
      id: 'cash',
      name: 'Cash',
      icon: Icons.payments_rounded,
      color: Color(0xFF2E7D32),
    ),
    Wallet(
      id: 'shopeepay',
      name: 'ShopeePay',
      icon: Icons.account_balance_wallet_rounded,
      color: Color(0xFFEE4D2D),
    ),
    Wallet(
      id: 'bank',
      name: 'Bank',
      icon: Icons.account_balance_rounded,
      color: Color(0xFF1565C0),
    ),
  ];

  /// Memetakan nilai lama (`PaymentMethod` enum name) ke `walletId` baru.
  static String normalizeLegacyId(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'cash';
    final lower = raw.trim().toLowerCase();
    if (lower == 'digital' || lower == 'shopeepay') return 'shopeepay';
    if (lower == 'bank') return 'bank';
    if (lower == 'cash') return 'cash';
    return raw.trim();
  }

  static Wallet getById(String id, {List<Wallet>? wallets}) {
    if (wallets != null) {
      for (final w in wallets) {
        if (w.id == id) return w;
      }
    }
    for (final w in defaultWallets) {
      if (w.id == id) return w;
    }
    if (wallets != null && wallets.isNotEmpty) {
      return wallets.first;
    }
    return defaultWallets.first;
  }
}
