import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shopple/bottom_sheets/bottom_sheets.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/onboarding/labelled_option.dart';

import '../../widgets/shopping_lists/create_shopping_list_sheet.dart';
import '../../widgets/product_request/product_request_sheet.dart';
import '../../widgets/budget/budget_settings_sheet.dart';
import '../../screens/dashboard/timeline.dart';

class DashboardAddBottomSheet extends StatelessWidget {
  const DashboardAddBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    // Shrink-wrap column; _MaybeScrollable in showAppBottomSheet will allow scroll if needed.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSpaces.verticalSpace10,
        AppSpaces.verticalSpace10,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              LabelledOption(
                label: 'Create Shopping List',
                icon: Icons.shopping_cart,
                callback: _createShoppingList,
              ),
              LabelledOption(
                label: 'AI Assistant',
                icon: Icons.auto_awesome,
                callback: _openAIAssistant,
              ),
              LabelledOption(
                label: 'AI Vision Search',
                icon: Icons.camera_alt_outlined,
                callback: _openAIVision,
              ),
              LabelledOption(
                label: 'Set Budget Goal',
                icon: Icons.account_balance_wallet_outlined,
                callback: () => _openBudget(context),
              ),
              LabelledOption(
                label: 'Request a Product',
                icon: Icons.inventory_2_outlined,
                callback: _requestProduct,
              ),
              LabelledOption(
                label: 'Friends & Chat',
                icon: Icons.people_outline,
                callback: _openFriendsChat,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  void _createShoppingList() {
    showAppBottomSheet(
      const CreateShoppingListSheet(),
      title: 'Create Shopping List',
      isScrollControlled: true,
      popAndShow: true,
    );
  }

  void _openAIAssistant() {
    Get.back(); // Close sheet
    Get.offAll(() => const Timeline(initialTab: 5)); // AI tab
  }

  void _openAIVision() {
    Get.back(); // Close sheet
    // Navigate to search tab where camera/AI vision is available
    Get.offAll(() => const Timeline(initialTab: 2));
  }

  void _openBudget(BuildContext context) {
    Get.back(); // Close sheet first
    BudgetSettingsSheet.show(context);
  }

  void _requestProduct() {
    showAppBottomSheet(
      const ProductRequestSheet(),
      isScrollControlled: true,
      popAndShow: true,
    );
  }

  void _openFriendsChat() {
    Get.back(); // Close sheet
    // Navigate to Projects/Friends tab (index 1 → clipboard/projects)
    Get.offAll(() => const Timeline(initialTab: 1));
  }
}
