import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/models/shopping_lists/shopping_list_item_model.dart';
import 'package:shopple/models/shopping_lists/shopping_list_model.dart';
import 'package:shopple/screens/shopping_lists/list_detail_screen.dart';
import 'package:shopple/services/shopping_lists/shopping_list_service.dart';
import 'package:shopple/utils/app_logger.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/common/liquid_snack.dart';
import 'package:shopple/widgets/dark_background/dark_radial_background.dart';
import 'package:shopple/widgets/navigation/back_button.dart';
import 'package:shopple/widgets/shopping_lists/shopping_list_task_card.dart';

class AssignedItemsScreen extends StatelessWidget {
  const AssignedItemsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    return Scaffold(
      body: Stack(
        children: [
          DarkRadialBackground(
            color: HexColor.fromHex("#181a1f"),
            position: "topLeft",
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Row(
                    children: [
                      AppBackButton(),
                      const SizedBox(width: 20),
                      Text(
                        'Assigned to Me',
                        style: GoogleFonts.lato(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20.0,
                    vertical: 10,
                  ),
                  child: Text(
                    'Items assigned to you across all shopping lists.',
                    style: GoogleFonts.lato(
                      color: AppColors.primaryText,
                      fontSize: 14,
                    ),
                  ),
                ),
                Expanded(
                  child: currentUser == null
                      ? _buildEmptyState()
                      : StreamBuilder<QuerySnapshot>(
                        stream:
                            FirebaseFirestore.instance
                                .collectionGroup('items')
                                .where(
                                  'assignedToUserId',
                                  isEqualTo: currentUser.uid,
                                )
                                .orderBy('updatedAt', descending: true)
                                .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (!snapshot.hasData ||
                              snapshot.data!.docs.isEmpty) {
                            return _buildEmptyState();
                          }

                          final items =
                              snapshot.data!.docs
                                  .map((doc) {
                                    final item =
                                        ShoppingListItem.fromFirestore(doc);
                                    final derivedListId =
                                        doc.reference.parent.parent?.id ?? '';
                                    if (item.listId.isEmpty &&
                                        derivedListId.isNotEmpty) {
                                      return item.copyWith(
                                        listId: derivedListId,
                                      );
                                    }
                                    return item;
                                  })
                                  .where((i) => !i.isCompleted) // Show only active
                                  .toList();

                          if (items.isEmpty) {
                            return _buildEmptyState(
                              message: "No active tasks!",
                            );
                          }

                          return ListView.builder(
                            padding: const EdgeInsets.symmetric( horizontal: 20, vertical: 10),
                            itemCount: items.length,
                            itemBuilder: (context, index) {
                              final item = items[index];
                              return ShoppingListTaskCard(
                                item: item,
                                onToggle: () async {
                                  // Toggle completion
                                  await ShoppingListService.toggleItemCompletion(item.listId, item.id);
                                },
                                onEdit: () async {
                                  if (item.listId.isEmpty) {
                                    LiquidSnack.error(
                                      title: 'Missing List',
                                      message:
                                          'Unable to open the list for this item.',
                                    );
                                    return;
                                  }
                                  try {
                                    final listDoc = await FirebaseFirestore
                                        .instance
                                        .collection('shopping_lists')
                                        .doc(item.listId)
                                        .get();
                                    if (!listDoc.exists) {
                                      LiquidSnack.error(
                                        title: 'Not Found',
                                        message:
                                            'The list for this item no longer exists.',
                                      );
                                      return;
                                    }
                                    final list =
                                        ShoppingList.fromFirestore(listDoc);
                                    Get.to(() => ListDetailScreen(
                                          shoppingList: list,
                                        ));
                                  } catch (e) {
                                    AppLogger.w(
                                      'AssignedItemsScreen: Failed to open list: $e',
                                    );
                                    LiquidSnack.error(
                                      title: 'Error',
                                      message:
                                          'Failed to open the list for this item.',
                                    );
                                  }
                                },
                                onDelete: () {
                                  LiquidSnack.info(
                                    title: 'Manage in List',
                                    message:
                                        'Open the list to review or delete assigned items.',
                                  );
                                },
                                isSelected: false,
                              );
                            },
                          );
                        },
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({String message = "No items assigned to you yet."}) {
    return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment_turned_in_outlined, size: 64, color: AppColors.inactive),
            const SizedBox(height: 16),
            Text(
              message,
              style: GoogleFonts.lato(color: AppColors.inactive, fontSize: 16),
            ),
          ],
        ),
      );
  }
}
