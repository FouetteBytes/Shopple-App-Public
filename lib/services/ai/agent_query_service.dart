import 'package:shopple/models/product_model.dart';
import 'package:shopple/services/product/enhanced_product_service.dart';
import 'package:shopple/services/product/product_image_cache.dart';
import 'package:shopple/services/shopping_lists/shopping_list_cache.dart';
import 'package:shopple/services/shopping_lists/shopping_list_service.dart';
import 'package:shopple/models/shopping_lists/shopping_list_model.dart';
import 'package:shopple/models/shopping_lists/shopping_list_item_model.dart';

class AgentQueryService {

  // ── Helpers ─────────────────────────────────────────────────────────

  /// Parse a user size string like "500ml", "1kg", "250g" into a normalised gram/ml value.
  static double? _parseSizeToBaseUnit(String raw) {
    final match = RegExp(r'(\d+(?:\.\d+)?)\s*(ml|l|g|kg|ltr)').firstMatch(raw.toLowerCase());
    if (match == null) return null;
    final value = double.tryParse(match.group(1)!) ?? 0;
    final unit = match.group(2)!;
    switch (unit) {
      case 'kg': return value * 1000;
      case 'l': case 'ltr': return value * 1000;
      default: return value; // g, ml
    }
  }

  /// Sort products so that sizes closest to [desiredSize] appear first.
  /// Returns products grouped: exact size first, then nearest sizes.
  static List<T> _sortByClosestSize<T>(
    List<T> items,
    String desiredSize,
    String Function(T) getSizeRaw,
  ) {
    final target = _parseSizeToBaseUnit(desiredSize);
    if (target == null || target <= 0) return items;

    final scored = items.map((item) {
      final raw = getSizeRaw(item);
      final parsed = _parseSizeToBaseUnit(raw);
      final distance = parsed != null ? (parsed - target).abs() : double.maxFinite;
      return (item: item, distance: distance, hasSize: parsed != null);
    }).toList()
      ..sort((a, b) => a.distance.compareTo(b.distance));

    return scored.map((e) => e.item).toList();
  }

  /// Extract a supermarket name from the user phrase 
  static String? _extractSupermarket(String phrase) {
    final lower = phrase.toLowerCase();
    const stores = {
      'keells': 'keells',
      'cargills': 'cargills',
    };
    for (final entry in stores.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return null;
  }

  /// Remove supermarket name from search phrase for cleaner product matching.
  static String _cleanPhraseOfStore(String phrase) {
    var clean = phrase;
    for (final store in ['keells', 'cargills', 'at ', 'in ', 'from ']) {
      clean = clean.replaceAll(RegExp(store, caseSensitive: false), '');
    }
    return clean.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Extract a size request from the phrase (e.g. "500ml milk" → "500ml").
  static String? _extractSizeFromPhrase(String phrase) {
    final match = RegExp(r'(\d+(?:\.\d+)?\s*(?:ml|l|g|kg|ltr))', caseSensitive: false).firstMatch(phrase);
    return match?.group(1)?.replaceAll(' ', '');
  }

  // ── Price Query ─────────────────────────────────────────────────────

  Future<void> executeGetProductPrice(String phrase, Function(String, String, {bool success, Map<String, dynamic>? meta}) log) async {
    try {
      log('query', 'Looking up prices for "$phrase"');

      final requestedSize = _extractSizeFromPhrase(phrase);
      final cleanPhrase = phrase.replaceAll(RegExp(r'\d+(?:\.\d+)?\s*(?:ml|l|g|kg|ltr)', caseSensitive: false), '').trim();
      final searchTerm = cleanPhrase.isNotEmpty ? cleanPhrase : phrase;

      final results = await EnhancedProductService.searchProductsWithPrices(searchTerm);
      if (results.isEmpty) {
        log('query', 'No product match for "$phrase"', success: false);
        return;
      }

      var matches = results.take(8).toList();

      // Sort by closest size if a specific size was requested
      if (requestedSize != null) {
        matches = _sortByClosestSize(
          matches,
          requestedSize,
          (m) => m.product.sizeRaw,
        );
      }

      final productsList = <Map<String, dynamic>>[];
      final buffer = StringBuffer();
      buffer.writeln('Found ${matches.length} product${matches.length > 1 ? "s" : ""} matching "$phrase":');
      buffer.writeln('');

      for (final match in matches) {
        final p = match.product;
        final priceList = <Map<String, dynamic>>[];
        final sizeNote = p.sizeRaw.isNotEmpty ? ' (${p.sizeRaw})' : '';
        final sizeMatch = requestedSize != null && p.sizeRaw.isNotEmpty
            ? (p.sizeRaw.toLowerCase().contains(requestedSize.toLowerCase()) ? ' ✓ exact size' : '')
            : '';

        if (match.prices.isEmpty) {
          buffer.writeln('• ${p.name}$sizeNote$sizeMatch — No price data');
        } else {
          final sorted = match.prices.values.toList()
            ..sort((a, b) => a.price.compareTo(b.price));
          final best = sorted.first;
          buffer.writeln('• ${p.name}$sizeNote$sizeMatch');
          for (final s in sorted) {
            final tag = s == best && sorted.length > 1 ? ' ⭐' : '';
            buffer.writeln('  ${s.supermarketId}: Rs. ${s.price.toStringAsFixed(2)}$tag');
            priceList.add({'store': s.supermarketId, 'price': s.price});
          }
        }
        productsList.add({
          'id': p.id,
          'name': p.name,
          'imageUrl': p.imageUrl,
          'size': p.sizeRaw,
          'brand': p.brandName,
          'prices': priceList,
        });
        buffer.writeln('');
      }

      if (requestedSize != null && matches.isNotEmpty) {
        final exactMatch = matches.any((m) =>
            m.product.sizeRaw.toLowerCase().contains(requestedSize.toLowerCase()));
        if (!exactMatch) {
          final availSizes = matches
              .where((m) => m.product.sizeRaw.isNotEmpty)
              .map((m) => m.product.sizeRaw)
              .toSet();
          if (availSizes.isNotEmpty) {
            buffer.writeln('ℹ️ No exact $requestedSize match found. Available sizes: ${availSizes.join(', ')}');
          }
        }
      }

      log(
        'query_result',
        buffer.toString().trim(),
        meta: {
          'imageUrl': matches.first.product.imageUrl,
          'productName': matches.first.product.name,
          'products': productsList,
        },
      );
    } catch (e) {
      log('query', 'Price lookup failed: $e', success: false);
    }
  }

  Future<void> executeGetListItemCount(String listName, Function(String, String, {bool success, Map<String, dynamic>? meta}) log) async {
    try {
      log('query', 'Counting items in list "$listName"');
      final lists = await ShoppingListService.getUserShoppingLists();
      final target = listName.toLowerCase();
      ShoppingList? exact;
      for (final l in lists) {
        if (l.name.toLowerCase() == target) {
          exact = l;
          break;
        }
      }
      ShoppingList? partial;
      if (exact == null) {
        for (final l in lists) {
          if (l.name.toLowerCase().contains(target)) {
            partial = l;
            break;
          }
        }
      }
      final match = exact ?? partial;
      if (match == null) {
        log('query', 'No list found matching "$listName"', success: false);
        return;
      }
      final items = await ShoppingListService.getListItems(match.id);
      log('query_result', 'List "${match.name}" has ${items.length} items');
    } catch (e) {
      log('query', 'Item count failed: $e', success: false);
    }
  }

  Future<void> executeGetProductListCount(String phrase, Function(String, String, {bool success, Map<String, dynamic>? meta}) log) async {
    try {
      log('query', 'Counting lists containing "$phrase"');
      final lists = await ShoppingListService.getUserShoppingLists();
      int hit = 0;
      for (final l in lists) {
        final items = await ShoppingListService.getListItems(l.id);
        if (items.any(
          (it) => it.name.toLowerCase().contains(phrase.toLowerCase()),
        )) {
          hit++;
        }
      }
      log('query_result', 'Product phrase "$phrase" appears in $hit list(s)');
    } catch (e) {
      log('query', 'Product list count failed: $e', success: false);
    }
  }

  Future<void> executeGetListItems(String listName, Function(String, String, {bool success, Map<String, dynamic>? meta}) log) async {
    try {
      log('query', 'Listing items in "$listName"');
      final lists = await ShoppingListService.getUserShoppingLists();
      final target = listName.toLowerCase();
      ShoppingList? exact;
      for (final l in lists) {
        if (l.name.toLowerCase() == target) {
          exact = l;
          break;
        }
      }
      ShoppingList? partial;
      if (exact == null) {
        for (final l in lists) {
          if (l.name.toLowerCase().contains(target)) {
            partial = l;
            break;
          }
        }
      }
      final match = exact ?? partial;
      if (match == null) {
        log('query', 'No list found for "$listName"', success: false);
        return;
      }
      final items = await ShoppingListService.getListItems(match.id);
      final names = items.map((i) => i.name).take(15).join(', ');
      log(
        'query_result',
        'Items in ${match.name}: $names${items.length > 15 ? ' …' : ''}',
        meta: {'count': items.length},
      );
    } catch (e) {
      log('query', 'List items query failed: $e', success: false);
    }
  }

  /// Check which stores/supermarkets have a product available
  Future<void> executeCheckAvailability(String phrase, Function(String, String, {bool success, Map<String, dynamic>? meta}) log) async {
    try {
      log('query', '🔍 Checking availability for "$phrase"...');

      final targetStore = _extractSupermarket(phrase);
      final requestedSize = _extractSizeFromPhrase(phrase);
      final cleanPhrase = _cleanPhraseOfStore(phrase);
      final searchTerm = cleanPhrase.isNotEmpty ? cleanPhrase : phrase;

      final results = await EnhancedProductService.searchProductsWithPrices(searchTerm);
      if (results.isEmpty) {
        log('query_result', '❌ No products found matching "$searchTerm". Try a different search term.', success: false);
        return;
      }

      var matches = results.take(8).toList();

      // Sort by closest size if requested
      if (requestedSize != null) {
        matches = _sortByClosestSize(matches, requestedSize, (m) => m.product.sizeRaw);
      }

      final productsList = <Map<String, dynamic>>[];
      final buffer = StringBuffer();

      if (targetStore != null) {
        buffer.writeln('📦 Availability at ${_storeDisplayName(targetStore)} for "$searchTerm":');
      } else {
        buffer.writeln('📦 Found ${matches.length} matching product${matches.length > 1 ? "s" : ""} for "$searchTerm":');
      }
      buffer.writeln('');

      for (final match in matches) {
        final p = match.product;
        final priceList = <Map<String, dynamic>>[];
        final sizeInfo = p.sizeRaw.isNotEmpty ? ' (${p.sizeRaw})' : '';

        buffer.writeln('• ${p.name}$sizeInfo');

        if (match.prices.isEmpty) {
          buffer.writeln('  ⚠️ No current price data available');
        } else {
          if (targetStore != null) {
            // User asked about a specific store
            final storePrice = match.prices[targetStore];
            if (storePrice != null) {
              buffer.writeln('  ✅ Available at ${_storeDisplayName(targetStore)}: Rs. ${storePrice.price.toStringAsFixed(2)}');
              priceList.add({'store': targetStore, 'price': storePrice.price});
            } else {
              buffer.writeln('  ❌ Not available at ${_storeDisplayName(targetStore)}');
              // Show where it IS available
              final otherStores = match.prices.entries.toList()
                ..sort((a, b) => a.value.price.compareTo(b.value.price));
              if (otherStores.isNotEmpty) {
                buffer.writeln('  💡 Available at:');
                for (final entry in otherStores) {
                  buffer.writeln('     ✅ ${_storeDisplayName(entry.key)}: Rs. ${entry.value.price.toStringAsFixed(2)}');
                  priceList.add({'store': entry.key, 'price': entry.value.price});
                }
              }
            }
          } else {
            // Show all stores
            final stores = match.prices.entries.toList()
              ..sort((a, b) => a.value.price.compareTo(b.value.price));
            for (final entry in stores) {
              buffer.writeln('  ✅ ${_storeDisplayName(entry.key)}: Rs. ${entry.value.price.toStringAsFixed(2)}');
              priceList.add({'store': entry.key, 'price': entry.value.price});
            }
          }
        }
        productsList.add({
          'id': p.id,
          'name': p.name,
          'imageUrl': p.imageUrl,
          'size': p.sizeRaw,
          'brand': p.brandName,
          'prices': priceList,
        });
        buffer.writeln('');
      }

      if (requestedSize != null) {
        final exactMatch = matches.any((m) =>
            m.product.sizeRaw.toLowerCase().contains(requestedSize.toLowerCase()));
        if (!exactMatch) {
          final sizes = matches.where((m) => m.product.sizeRaw.isNotEmpty).map((m) => m.product.sizeRaw).toSet();
          if (sizes.isNotEmpty) {
            buffer.writeln('ℹ️ No exact $requestedSize match. Available sizes: ${sizes.join(', ')}');
          }
        }
      }

      log('query_result', buffer.toString().trim(), meta: {
        'matches': matches.length,
        'imageUrl': matches.first.product.imageUrl,
        'productName': matches.first.product.name,
        'products': productsList,
      });
    } catch (e) {
      log('query', 'Availability check failed: $e', success: false);
    }
  }

  static String _storeDisplayName(String id) {
    switch (id.toLowerCase()) {
      case 'keells': return 'Keells Super';
      case 'cargills': return 'Cargills Food City';
      default: return id;
    }
  }

  /// Compare prices of a product across all available stores
  Future<void> executeCompareProductPrices(String phrase, Function(String, String, {bool success, Map<String, dynamic>? meta}) log) async {
    try {
      log('query', '💰 Comparing prices for "$phrase"...');

      final requestedSize = _extractSizeFromPhrase(phrase);
      final results = await EnhancedProductService.searchProductsWithPrices(phrase);
      if (results.isEmpty) {
        log('query_result', '❌ No products found for "$phrase"', success: false);
        return;
      }

      var allMatches = results.take(10).toList();

      // Sort by closest size if a size was requested
      if (requestedSize != null) {
        allMatches = _sortByClosestSize(allMatches, requestedSize, (m) => m.product.sizeRaw);
      }

      // Take top 6 after sorting
      allMatches = allMatches.take(6).toList();

      final first = allMatches.first;
      if (first.prices.isEmpty) {
        log('query_result', 'Product "${first.product.name}" has no price data currently available');
        return;
      }

      final productsList = <Map<String, dynamic>>[];
      final buffer = StringBuffer();
      buffer.writeln('💰 Price comparison for "$phrase":');
      buffer.writeln('');

      // Group products by size for clearer comparison
      final sizeGroups = <String, List<ProductWithPrices>>{};
      for (final match in allMatches) {
        if (match.prices.isEmpty) continue;
        final sizeKey = match.product.sizeRaw.isNotEmpty ? match.product.sizeRaw : 'unknown';
        sizeGroups.putIfAbsent(sizeKey, () => []).add(match);
      }

      for (final entry in sizeGroups.entries) {
        if (sizeGroups.length > 1) {
          buffer.writeln('📏 Size: ${entry.key}');
        }

        for (final match in entry.value) {
          final p = match.product;
          final priceList = <Map<String, dynamic>>[];
          final stores = match.prices.entries.toList()
            ..sort((a, b) => a.value.price.compareTo(b.value.price));
          final cheapest = stores.first;
          final priciest = stores.last;
          final sizeTag = requestedSize != null && p.sizeRaw.toLowerCase().contains(requestedSize.toLowerCase())
              ? ' ✓ exact size'
              : '';

          buffer.writeln('• ${p.name} (${p.sizeRaw.isNotEmpty ? p.sizeRaw : "N/A"})$sizeTag');
          if (p.brandName.isNotEmpty) buffer.writeln('  Brand: ${p.brandName}');
          for (final store in stores) {
            final tag = store.key == cheapest.key && stores.length > 1 ? ' ⭐ Best Price' : '';
            buffer.writeln('  ${_storeDisplayName(store.key)}: Rs. ${store.value.price.toStringAsFixed(2)}$tag');
            priceList.add({'store': store.key, 'price': store.value.price});
          }
          if (stores.length > 1) {
            final savings = priciest.value.price - cheapest.value.price;
            buffer.writeln('  💡 Save Rs. ${savings.toStringAsFixed(2)} at ${_storeDisplayName(cheapest.key)}');
          }
          productsList.add({
            'id': p.id,
            'name': p.name,
            'imageUrl': p.imageUrl,
            'size': p.sizeRaw,
            'brand': p.brandName,
            'prices': priceList,
          });
          buffer.writeln('');
        }
      }

      // Size mismatch warning
      if (requestedSize != null) {
        final exactMatch = allMatches.any((m) =>
            m.product.sizeRaw.toLowerCase().contains(requestedSize.toLowerCase()));
        if (!exactMatch) {
          final sizes = allMatches.where((m) => m.product.sizeRaw.isNotEmpty).map((m) => m.product.sizeRaw).toSet();
          buffer.writeln('⚠️ You asked for $requestedSize but no exact match was found.');
          if (sizes.isNotEmpty) {
            buffer.writeln('📏 Available sizes: ${sizes.join(', ')}');
          }
          buffer.writeln('Showing closest matches above.');
        }
      }

      log('query_result', buffer.toString().trim(), meta: {
        'productId': first.product.id,
        'cheapest': first.prices.entries.toList().reduce((a, b) => a.value.price <= b.value.price ? a : b).key,
        'cheapestPrice': first.prices.entries.toList().reduce((a, b) => a.value.price <= b.value.price ? a : b).value.price,
        'imageUrl': first.product.imageUrl,
        'productName': first.product.name,
        'products': productsList,
      });
    } catch (e) {
      log('query', 'Price comparison failed: $e', success: false);
    }
  }

  /// Find matching items in a shopping list — returns candidates for user confirmation
  /// (does NOT delete — deletion happens via confirmRemoveItem)
  Future<void> executeRemoveItem(String phrase, String listId, Function(String, String, {bool success, Map<String, dynamic>? meta}) log) async {
    try {
      log('query', '🔍 Looking for "$phrase" in your list...');
      final items = await ShoppingListService.getListItems(listId);
      final lower = phrase.toLowerCase();

      // Score each item for relevance
      final scored = <MapEntry<ShoppingListItem, int>>[];
      for (final item in items) {
        final itemLower = item.name.toLowerCase();
        int score = 0;
        if (itemLower == lower) {
          score = 100; // exact match
        } else if (itemLower.contains(lower)) {
          score = 80; // contains search term
        } else if (lower.contains(itemLower)) {
          score = 70; // search term contains item name
        } else {
          // Word overlap scoring
          final searchWords = lower.split(RegExp(r'\s+'));
          final itemWords = itemLower.split(RegExp(r'\s+'));
          int overlap = 0;
          for (final sw in searchWords) {
            if (itemWords.any((iw) => iw.contains(sw) || sw.contains(iw))) {
              overlap++;
            }
          }
          if (overlap > 0) {
            score = (overlap / searchWords.length * 60).round();
          }
        }
        if (score > 0) {
          scored.add(MapEntry(item, score));
        }
      }

      if (scored.isEmpty) {
        log('remove_item', '❌ No item matching "$phrase" found in this list. Check the name and try again.', success: false);
        return;
      }

      // Sort by score descending, take top 5
      scored.sort((a, b) => b.value.compareTo(a.value));
      final candidates = scored.take(5).map((e) => e.key).toList();

      // Build structured candidate list for UI to show confirmation
      // Fetch product images for items that have productId
      final candidateList = <Map<String, dynamic>>[];
      for (final item in candidates) {
        String? imageUrl;
        if (item.productId != null && item.productId!.isNotEmpty) {
          try {
            imageUrl = await ProductImageCache.instance.getImageUrl(item.productId!);
          } catch (_) {}
        }
        candidateList.add({
          'id': item.id,
          'name': item.name,
          'quantity': item.quantity,
          'isCompleted': item.isCompleted,
          'category': item.category,
          'imageUrl': imageUrl ?? '',
          'productId': item.productId ?? '',
        });
      }

      final buffer = StringBuffer();
      if (candidates.length == 1) {
        buffer.writeln('🗑️ Found this item matching "$phrase":');
      } else {
        buffer.writeln('🗑️ Found ${candidates.length} items matching "$phrase":');
      }
      buffer.writeln('');
      for (final item in candidates) {
        final qty = item.quantity > 1 ? ' (×${item.quantity})' : '';
        final checked = item.isCompleted ? ' ✓' : '';
        buffer.writeln('• ${item.name}$qty$checked');
      }
      buffer.writeln('');
      buffer.writeln('Tap to confirm which item to remove.');

      log('pending_removal', buffer.toString().trim(), meta: {
        'listId': listId,
        'candidates': candidateList,
      });
    } catch (e) {
      log('remove_item', '❌ Failed to search items: $e', success: false);
    }
  }

  /// Actually remove an item after user confirmation
  Future<void> confirmRemoveItem(String listId, String itemId, String itemName, Function(String, String, {bool success, Map<String, dynamic>? meta}) log) async {
    try {
      await ShoppingListService.deleteItem(listId: listId, itemId: itemId);
      log('remove_item', '✅ Removed "$itemName" from the list', meta: {'itemId': itemId});
    } catch (e) {
      log('remove_item', '❌ Failed to remove item: $e', success: false);
    }
  }

  // ── Add-item search (returns candidates for user confirmation) ────

  /// Search for products matching [phrase] and return candidates for the user
  /// to confirm before adding to the list. Mirrors the pending_removal pattern.
  Future<void> executeAddItemSearch(
    String phrase,
    String listId,
    int quantity,
    Function(String, String, {bool success, Map<String, dynamic>? meta}) log,
  ) async {
    try {
      log('query', '🔍 Searching for "$phrase"...');

      final requestedSize = _extractSizeFromPhrase(phrase);
      final cleanPhrase = _cleanPhraseOfStore(
        phrase.replaceAll(RegExp(r'\d+(?:\.\d+)?\s*(?:ml|l|g|kg|ltr)', caseSensitive: false), '').trim(),
      );
      final searchTerm = cleanPhrase.isNotEmpty ? cleanPhrase : phrase;

      final results = await EnhancedProductService.searchProductsWithPrices(searchTerm);
      if (results.isEmpty) {
        log('add_item', '❌ No products found matching "$phrase". Try different keywords.', success: false);
        return;
      }

      var matches = results.take(5).toList();

      // Sort by closest size if a specific size was requested
      if (requestedSize != null) {
        matches = _sortByClosestSize(matches, requestedSize, (m) => m.product.sizeRaw);
      }

      final candidateList = <Map<String, dynamic>>[];
      for (final match in matches) {
        final p = match.product;
        final prices = <Map<String, dynamic>>[];
        for (final entry in match.prices.entries) {
          prices.add({
            'store': entry.key,
            'price': entry.value.price,
          });
        }
        candidateList.add({
          'productId': p.id,
          'name': p.name,
          'imageUrl': p.imageUrl,
          'size': p.sizeRaw,
          'brand': p.brandName,
          'prices': prices,
        });
      }

      final buffer = StringBuffer();
      if (matches.length == 1) {
        buffer.writeln('🛒 Found this product for "$phrase":');
      } else {
        buffer.writeln('🛒 Found ${matches.length} products for "$phrase":');
      }
      buffer.writeln('');
      for (final match in matches) {
        final sizeNote = match.product.sizeRaw.isNotEmpty ? ' (${match.product.sizeRaw})' : '';
        buffer.writeln('• ${match.product.name}$sizeNote');
      }
      buffer.writeln('');
      buffer.writeln('Tap the one you\'d like to add.');

      log('pending_add', buffer.toString().trim(), meta: {
        'listId': listId,
        'quantity': quantity,
        'candidates': candidateList,
      });
    } catch (e) {
      log('add_item', '❌ Failed to search products: $e', success: false);
    }
  }

  /// Actually add a product to the list after user confirmation
  Future<void> confirmAddItem(
    String listId,
    String productId,
    String productName,
    int quantity,
    Function(String, String, {bool success, Map<String, dynamic>? meta}) log,
  ) async {
    try {
      // Look up the full product record for proper add
      final results = await EnhancedProductService.searchProductsWithPrices(productName);
      final match = results.where((r) => r.product.id == productId).firstOrNull
          ?? (results.isNotEmpty ? results.first : null);

      if (match == null) {
        log('add_item', '❌ Could not find product details to add', success: false);
        return;
      }

      final product = match.product;
      final bestPrice = match.getBestPrice()?.price ?? 0.0;

      final itemId = await ShoppingListService.addProductItemToList(
        listId: listId,
        product: product,
        quantity: quantity,
        estimatedPrice: bestPrice,
      );

      if (itemId != null) {
        log('add_item', '✅ Added "${product.name}"${quantity > 1 ? ' ×$quantity' : ''} to your list', meta: {
          'imageUrl': product.imageUrl,
          'productName': product.name,
          'productId': product.id,
        });
        try {
          await ShoppingListCache.instance.forceRefreshHydration();
        } catch (_) {}
      } else {
        log('add_item', '❌ Failed to add "${product.name}"', success: false);
      }
    } catch (e) {
      log('add_item', '❌ Failed to add item: $e', success: false);
    }
  }
}
