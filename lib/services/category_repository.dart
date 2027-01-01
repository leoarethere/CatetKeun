import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/category.dart';

/// Repository untuk persistensi kategori pengguna (termasuk kategori awal yang sudah tidak terkunci)
class CategoryRepository {
  static const String _storageKey = 'custom_categories_v1';
  static const String _seededKey = 'categories_seeded_v1';

  /// Load semua kategori dari storage.
  /// Pada first-run, kategori awal di-seed sebagai kategori yang bisa diedit/hapus.
  Future<List<TransactionCategory>> loadCustomCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_storageKey);
    final wasSeeded = prefs.getBool(_seededKey) ?? false;

    if (jsonString == null || jsonString.isEmpty) {
      if (wasSeeded) {
        return [];
      }
      final seeded = TransactionCategory.allDefaultCategories
          .map((c) => c.copyWith(isCustom: true))
          .toList();
      await saveCustomCategories(seeded);
      return seeded;
    }

    try {
      final List<dynamic> decodedList = jsonDecode(jsonString) as List<dynamic>;
      final categories = <TransactionCategory>[];

      for (final item in decodedList) {
        try {
          final cat = TransactionCategory.fromJson(item as Map<String, dynamic>);
          categories.add(cat.copyWith(isCustom: true));
        } catch (e) {
          debugPrint('Skip kategori rusak: $e');
        }
      }

      // Migrasi dari versi lama: tambahkan kategori bawaan yang belum ada
      // sebagai kategori yang dapat diedit/dihapus.
      if (!wasSeeded) {
        final existingIds = categories.map((c) => c.id).toSet();
        final toAdd = TransactionCategory.allDefaultCategories
            .where((c) => !existingIds.contains(c.id))
            .map((c) => c.copyWith(isCustom: true));
        final merged = [...toAdd, ...categories];
        await saveCustomCategories(merged);
        return merged;
      }

      return categories;
    } catch (e) {
      debugPrint('Error load custom categories: $e');
      return [];
    }
  }

  /// Simpan semua kategori ke storage
  Future<void> saveCustomCategories(List<TransactionCategory> categories) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = categories.map((c) => c.copyWith(isCustom: true).toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(jsonList));
    await prefs.setBool(_seededKey, true);
  }

  /// Buat ID unik untuk kategori baru
  String generateId(TransactionType type) {
    final prefix = type == TransactionType.income ? 'inc' : 'exp';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return '${prefix}_custom_$timestamp';
  }
}
