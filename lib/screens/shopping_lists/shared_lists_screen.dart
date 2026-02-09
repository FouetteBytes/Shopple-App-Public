import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/screens/shopping_lists/list_detail_screen.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/dark_background/dark_radial_background.dart';
import 'package:shopple/widgets/navigation/back_button.dart';
import 'package:shopple/models/shopping_lists/shopping_list_model.dart';
import 'package:shopple/widgets/unified_profile_avatar.dart';

String _timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w ago';
  return '${(diff.inDays / 30).floor()}mo ago';
}

class SharedListsScreen extends StatelessWidget {
  const SharedListsScreen({super.key});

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
                        'Shared Lists',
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
                    'Shopping lists you share with friends and family.',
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
                                .collection('shopping_lists')
                                .where(
                                  'memberIds',
                                  arrayContains: currentUser.uid,
                                )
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

                          // Filter locally for 'isShared' or derived from members.length > 1
                          final docs = snapshot.data!.docs.where((doc) {
                             final data = doc.data() as Map<String, dynamic>;
                             final members = data['memberIds'] as List<dynamic>? ?? [];
                             // Or check collaboration.isShared
                             final collab = data['collaboration'] as Map<String, dynamic>?;
                             final isShared = collab?['isShared'] == true || members.length > 1;
                             return isShared;
                          }).toList();

                          if (docs.isEmpty) {
                             return _buildEmptyState(message: "No shared lists found.");
                          }

                          return ListView.builder(
                            padding: const EdgeInsets.symmetric( horizontal: 20, vertical: 10),
                            itemCount: docs.length,
                            itemBuilder: (context, index) {
                              final doc = docs[index];

                              final listModel = ShoppingList.fromFirestore(doc);
                              
                              final name = listModel.name;
                              final color = HexColor.fromHex(listModel.colorTheme);
                              final memberCount = listModel.memberIds.length;
                              final totalItems = listModel.totalItems;
                              final completedItems = listModel.completedItems;
                              final progress = totalItems > 0 ? completedItems / totalItems : 0.0;
                              final lastActivityTime = listModel.lastActivity;
                              final memberIds = listModel.memberIds;
                              // Show up to 4 member avatars
                              final displayMembers = memberIds.length > 4
                                  ? memberIds.sublist(0, 4)
                                  : memberIds;
                              final extraMembers = memberIds.length > 4
                                  ? memberIds.length - 4
                                  : 0;

                              return GestureDetector(
                                onTap: () {
                                  Get.to(() => ListDetailScreen(shoppingList: listModel));
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: HexColor.fromHex("#262A34"),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.white10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Top row: icon + name + chevron
                                      Row(
                                        children: [
                                          Container(
                                            width: 44, height: 44,
                                            decoration: BoxDecoration(
                                              color: color.withValues(alpha: 0.2),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Icon(Icons.group, color: color, size: 22),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  name,
                                                  style: GoogleFonts.lato(
                                                    color: Colors.white,
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  'Updated ${_timeAgo(lastActivityTime)}',
                                                  style: GoogleFonts.lato(
                                                    color: Colors.white38,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      // Progress bar for items
                                      Row(
                                        children: [
                                          Expanded(
                                            child: ClipRRect(
                                              borderRadius: BorderRadius.circular(4),
                                              child: LinearProgressIndicator(
                                                value: progress,
                                                backgroundColor: Colors.white10,
                                                valueColor: AlwaysStoppedAnimation<Color>(color),
                                                minHeight: 5,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            '$completedItems/$totalItems items',
                                            style: GoogleFonts.lato(
                                              color: Colors.white54,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      // Bottom row: member avatars + member count
                                      Row(
                                        children: [
                                          // Stacked member avatars
                                          SizedBox(
                                            width: displayMembers.length * 22.0 + 10,
                                            height: 28,
                                            child: Stack(
                                              children: [
                                                for (int i = 0; i < displayMembers.length; i++)
                                                  Positioned(
                                                    left: i * 20.0,
                                                    child: UnifiedProfileAvatar(
                                                      userId: displayMembers[i],
                                                      radius: 14,
                                                      enableCache: true,
                                                      showBorder: true,
                                                      borderColor: HexColor.fromHex("#262A34"),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          if (extraMembers > 0)
                                            Text(
                                              '+$extraMembers',
                                              style: GoogleFonts.lato(
                                                color: Colors.white54,
                                                fontSize: 12,
                                              ),
                                            ),
                                          const Spacer(),
                                          Text(
                                            '$memberCount members',
                                            style: GoogleFonts.lato(
                                              color: Colors.white38,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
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
   Widget _buildEmptyState({String message = "No shared lists."}) {
    return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 64, color: AppColors.inactive),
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
