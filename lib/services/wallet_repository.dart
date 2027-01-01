import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/wallet.dart';

/// Repository untuk persistensi daftar jenis uang / dompet pengguna.
class WalletRepository {
  static const String _storageKey = 'wallets_v1';
  static const String _seededKey = 'wallets_seeded_v1';

  Future<List<Wallet>> loadWallets() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_storageKey);
    final wasSeeded = prefs.getBool(_seededKey) ?? false;

    if (jsonString == null || jsonString.isEmpty) {
      if (wasSeeded) {
        return [];
      }
      final seeded = List<Wallet>.from(Wallet.defaultWallets);
      await saveWallets(seeded);
      return seeded;
    }

    try {
      final List<dynamic> decodedList = jsonDecode(jsonString) as List<dynamic>;
      final wallets = <Wallet>[];

      for (final item in decodedList) {
        try {
          wallets.add(Wallet.fromJson(item as Map<String, dynamic>));
        } catch (e) {
          debugPrint('Skip dompet rusak: $e');
        }
      }

      return wallets;
    } catch (e) {
      debugPrint('Error load wallets: $e');
      return List<Wallet>.from(Wallet.defaultWallets);
    }
  }

  Future<void> saveWallets(List<Wallet> wallets) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = wallets.map((w) => w.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(jsonList));
    await prefs.setBool(_seededKey, true);
  }

  String generateId() {
    return 'wallet_${DateTime.now().millisecondsSinceEpoch}';
  }
}
