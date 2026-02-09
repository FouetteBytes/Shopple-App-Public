import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/models/product_model.dart';
import 'package:shopple/models/shopping_lists/shopping_list_item_model.dart';
import 'package:shopple/services/product/enhanced_product_service.dart';
import 'package:shopple/widgets/buttons/progress_card_close_button.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';

class TaskProgressCard extends StatelessWidget {
  final String cardTitle;
  final String rating;
  final String progressFigure;
  final int percentageGap;
  /// Optional list items to show stacked product icon avatars
  final List<ShoppingListItem>? items;
  /// Optional pre-resolved product cache to avoid re-fetching.
  final Map<String, Product>? productCache;
  const TaskProgressCard({
    super.key,
    required this.rating,
    required this.cardTitle,
    required this.progressFigure,
    required this.percentageGap,
    this.items,
    this.productCache,
  });

  @override
  Widget build(BuildContext context) {
    // Get screen dimensions for dynamic sizing
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return LiquidGlass(
      enableBlur: true,
      borderRadius: screenWidth * 0.05,
      gradientColors: [
        Colors.greenAccent.withValues(alpha: 0.12),
        Colors.white.withValues(alpha: 0.05),
        Colors.greenAccent.withValues(alpha: 0.06),
      ],
      borderColor: Colors.greenAccent.withValues(alpha: 0.25),
      boxShadow: [
        BoxShadow(
          color: Colors.greenAccent.withValues(alpha: 0.10),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.25),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ],
      child: SizedBox(
        height: screenHeight * 0.16,
        child: Stack(
        children: [
          // Close button - dynamic positioning
          Positioned(
            top: screenHeight * 0.01, // Dynamic top position
            right: screenWidth * 0.025, // Dynamic right position
            child: ProgressCardCloseButton(),
          ),

          // Main content - reduced padding to prevent overflow
          Padding(
            padding: EdgeInsets.only(
              top: screenHeight * 0.015,
              bottom: screenHeight * 0.015,
              left: screenWidth * 0.05,
              right: screenWidth * 0.13,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Title
                Flexible(
                  flex: 2,
                  child: Text(
                    cardTitle,
                    style: GoogleFonts.lato(
                      fontWeight: FontWeight.bold,
                      fontSize: screenWidth * 0.042,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),

                // Rating text
                Flexible(
                  flex: 1,
                  child: Text(
                    '$rating is completed',
                    style: GoogleFonts.lato(
                      fontWeight: FontWeight.w500,
                      fontSize: screenWidth * 0.032,
                      color: Colors.white70,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),

                // Stacked product icon avatars
                if (items != null && items!.isNotEmpty)
                  Flexible(
                    flex: 2,
                    child: _StackedProductAvatars(
                      items: items!,
                      avatarSize: screenWidth * 0.065,
                      overlapFactor: 0.55,
                      productCache: productCache,
                    ),
                  ),

                // Progress bar row
                Flexible(
                  flex: 1,
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: screenHeight * 0.008,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(
                              Radius.circular(screenWidth * 0.04),
                            ),
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: double.parse(progressFigure).round(),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Colors.greenAccent, Color(0xFF00E676)],
                                    ),
                                    borderRadius: BorderRadius.only(
                                      topLeft: Radius.circular(screenWidth * 0.04),
                                      bottomLeft: Radius.circular(screenWidth * 0.04),
                                      topRight: double.parse(progressFigure) >= 100
                                          ? Radius.circular(screenWidth * 0.04)
                                          : Radius.zero,
                                      bottomRight: double.parse(progressFigure) >= 100
                                          ? Radius.circular(screenWidth * 0.04)
                                          : Radius.zero,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 100 - double.parse(progressFigure).round(),
                                child: Container(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: screenWidth * 0.02),
                      Text(
                        "$progressFigure%",
                        style: GoogleFonts.lato(
                          fontWeight: FontWeight.bold,
                          fontSize: screenWidth * 0.028,
                          color: Colors.greenAccent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Stacked row of circular product avatars with completed checkmark overlay.
/// Products that overflow the available width are stacked behind.
class _StackedProductAvatars extends StatefulWidget {
  final List<ShoppingListItem> items;
  final double avatarSize;
  final double overlapFactor;
  /// Optional pre-resolved product cache from parent.
  final Map<String, Product>? productCache;

  const _StackedProductAvatars({
    required this.items,
    this.avatarSize = 28,
    this.overlapFactor = 0.55,
    this.productCache,
  });

  @override
  State<_StackedProductAvatars> createState() => _StackedProductAvatarsState();
}

class _StackedProductAvatarsState extends State<_StackedProductAvatars> {
  late List<ShoppingListItem> _sorted;
  late Future<Map<String, Product>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _sortAndFetch();
  }

  @override
  void didUpdateWidget(covariant _StackedProductAvatars oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only re-fetch if the items list actually changed
    if (!_sameItems(oldWidget.items, widget.items)) {
      _sortAndFetch();
    }
  }

  bool _sameItems(List<ShoppingListItem> a, List<ShoppingListItem> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].isCompleted != b[i].isCompleted) return false;
    }
    return true;
  }

  void _sortAndFetch() {
    _sorted = List<ShoppingListItem>.from(widget.items)
      ..sort((a, b) {
        if (a.isCompleted == b.isCompleted) return 0;
        return a.isCompleted ? 1 : -1;
      });

    // If a product cache was provided by the parent, use it directly
    // instead of making a new Firestore query.
    if (widget.productCache != null) {
      _productsFuture = Future.value(widget.productCache!);
      return;
    }

    final productIds = _sorted
        .where((i) => i.productId != null)
        .map((i) => i.productId!)
        .toSet()
        .toList();
    _productsFuture = productIds.isNotEmpty
        ? EnhancedProductService.getProductsByIds(productIds).then((products) {
            // Precache images so they're instant when card is swiped into view
            for (final p in products.values) {
              if (p.imageUrl.isNotEmpty && mounted) {
                precacheImage(CachedNetworkImageProvider(p.imageUrl), context);
              }
            }
            return products;
          })
        : Future.value({});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, Product>>(
      future: _productsFuture,
      builder: (context, snapshot) {
        final products = snapshot.data ?? {};
        return LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final step = widget.avatarSize * widget.overlapFactor;
            final maxVisible = step > 0
                ? ((maxWidth - widget.avatarSize) / step).floor() + 1
                : _sorted.length;
            final visibleCount = maxVisible.clamp(1, _sorted.length);
            final hasOverflow = _sorted.length > visibleCount;
            final displayItems = _sorted.take(visibleCount).toList();

            return SizedBox(
              height: widget.avatarSize,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (int i = 0; i < displayItems.length; i++)
                    Positioned(
                      left: i * step,
                      child: _ProductAvatarItem(
                        item: displayItems[i],
                        product: displayItems[i].productId != null
                            ? products[displayItems[i].productId]
                            : null,
                        size: widget.avatarSize,
                      ),
                    ),
                  if (hasOverflow)
                    Positioned(
                      left: displayItems.length * step,
                      child: Container(
                        width: widget.avatarSize,
                        height: widget.avatarSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black54,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '+${_sorted.length - visibleCount}',
                          style: GoogleFonts.lato(
                            color: Colors.white,
                            fontSize: widget.avatarSize * 0.35,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Single circular avatar for a product item with completed checkmark overlay.
class _ProductAvatarItem extends StatelessWidget {
  final ShoppingListItem item;
  final Product? product;
  final double size;

  const _ProductAvatarItem({
    required this.item,
    this.product,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = product != null && product!.imageUrl.isNotEmpty;

    return Stack(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: item.isCompleted
                ? Colors.green.withValues(alpha: 0.2)
                : Colors.grey.withValues(alpha: 0.3),
            border: Border.all(
              color: item.isCompleted ? Colors.green : Colors.white,
              width: 1.5,
            ),
          ),
          child: ClipOval(
            child: hasImage
                ? CachedNetworkImage(
                    imageUrl: product!.imageUrl,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Center(
                      child: Text(
                        item.name.isNotEmpty
                            ? item.name[0].toUpperCase()
                            : '?',
                        style: GoogleFonts.lato(
                          fontSize: size * 0.4,
                          fontWeight: FontWeight.bold,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                    errorWidget: (_, __, ___) => Center(
                      child: Text(
                        item.name.isNotEmpty
                            ? item.name[0].toUpperCase()
                            : '?',
                        style: GoogleFonts.lato(
                          fontSize: size * 0.4,
                          fontWeight: FontWeight.bold,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  )
                : Center(
                    child: Text(
                      item.name.isNotEmpty
                          ? item.name[0].toUpperCase()
                          : '?',
                      style: GoogleFonts.lato(
                        fontSize: size * 0.4,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
          ),
        ),
        // Checkmark overlay for completed items
        if (item.isCompleted)
          Positioned(
            bottom: -1,
            right: -1,
            child: Container(
              width: size * 0.38,
              height: size * 0.38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.green,
                border: Border.all(color: Colors.white, width: 1),
              ),
              child: Icon(
                Icons.check,
                size: size * 0.22,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );
  }
}
