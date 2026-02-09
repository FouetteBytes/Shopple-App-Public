import 'package:flutter/material.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/onboarding/toggle_option.dart';

class DashboardSettingsBottomSheet extends StatelessWidget {
  final ValueNotifier<bool> totalTaskNotifier;
  final ValueNotifier<bool> totalDueNotifier;
  final ValueNotifier<bool> totalCompletedNotifier;
  final ValueNotifier<bool> workingOnNotifier;
  const DashboardSettingsBottomSheet({
    super.key,
    required this.totalTaskNotifier,
    required this.totalDueNotifier,
    required this.totalCompletedNotifier,
    required this.workingOnNotifier,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSpaces.verticalSpace10,
        AppSpaces.verticalSpace20,
        ToggleLabelOption(
          label: '    Shopping Lists',
          notifierValue: totalTaskNotifier,
          icon: Icons.shopping_cart_outlined,
        ),
        ToggleLabelOption(
          label: '    Items Purchased',
          notifierValue: totalCompletedNotifier,
          icon: Icons.check_circle,
        ),
        ToggleLabelOption(
          label: '    Budget Remaining',
          notifierValue: workingOnNotifier,
          icon: Icons.account_balance_wallet_outlined,
        ),
        ToggleLabelOption(
          label: '    Budget Summary',
          notifierValue: totalDueNotifier,
          icon: Icons.analytics_outlined,
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(left: 20, right: 20, bottom: 20),
          child: Text(
            'Changes take effect instantly',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
