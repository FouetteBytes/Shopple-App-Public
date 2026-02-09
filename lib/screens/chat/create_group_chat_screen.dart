import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/controllers/chat/chat_management_controller.dart';
import 'package:shopple/models/friends/friend.dart';
import 'package:shopple/models/friends/friend_group.dart';
import 'package:shopple/services/friends/friend_service.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';
import 'package:shopple/widgets/common/liquid_glass_button.dart';
import 'package:shopple/widgets/common/liquid_snack.dart';
import 'package:shopple/widgets/dark_background/dark_radial_background.dart';
import 'package:shopple/widgets/common/page_header.dart';
import 'package:shopple/widgets/unified_profile_avatar.dart';

class CreateGroupChatScreen extends StatefulWidget {
  const CreateGroupChatScreen({super.key});
  @override
  State<CreateGroupChatScreen> createState() => _CreateGroupChatScreenState();
}

class _CreateGroupChatScreenState extends State<CreateGroupChatScreen> {
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();
  final Set<String> _selectedMemberIds = {};
  bool _isCreating = false;
  String _searchQuery = '';

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          DarkRadialBackground(color: AppColors.background, position: "topLeft"),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios, color: Colors.white)),
                      Expanded(child: PageHeader(title: "New Group Chat", actions: [
                        PageHeaderAction.iconButton(
                          icon: Icons.check,
                          onPressed: () { if (!_isCreating) _createGroupChat(); },
                          tooltip: 'Create',
                        ),
                      ])),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Group Name
                  TextField(
                    controller: _nameController,
                    style: GoogleFonts.lato(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Group name',
                      hintStyle: GoogleFonts.lato(color: Colors.grey[500]),
                      prefixIcon: Icon(Icons.group, color: AppColors.primaryAccentColor),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: Colors.grey[600]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppColors.primaryAccentColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Selected Members Chips
                  if (_selectedMemberIds.isNotEmpty)
                    SizedBox(
                      height: 50,
                      child: StreamBuilder<List<Friend>>(
                        stream: FriendService.getFriendsStream(),
                        builder: (context, snap) {
                          final friends = snap.data ?? [];
                          final selected = friends.where((f) => _selectedMemberIds.contains(f.userId)).toList();
                          return ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: selected.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final f = selected[i];
                              return Chip(
                                avatar: UnifiedProfileAvatar(userId: f.userId, radius: 14, enableCache: true),
                                label: Text(f.displayName, style: GoogleFonts.lato(color: Colors.white, fontSize: 12)),
                                deleteIcon: const Icon(Icons.close, size: 16, color: Colors.white70),
                                onDeleted: () => setState(() => _selectedMemberIds.remove(f.userId)),
                                backgroundColor: AppColors.primaryAccentColor.withValues(alpha: 0.2),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                side: BorderSide(color: AppColors.primaryAccentColor.withValues(alpha: 0.4)),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  if (_selectedMemberIds.isNotEmpty) const SizedBox(height: 12),
                  // Quick add from friend groups
                  _buildFriendGroupsRow(),
                  const SizedBox(height: 12),
                  // Search friends
                  TextField(
                    controller: _searchController,
                    style: GoogleFonts.lato(color: Colors.white),
                    onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search friends...',
                      hintStyle: GoogleFonts.lato(color: Colors.grey[500]),
                      prefixIcon: const Icon(Icons.search, color: Colors.grey),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: Colors.grey[700]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppColors.primaryAccentColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('${_selectedMemberIds.length} selected',
                      style: GoogleFonts.lato(color: Colors.grey[400], fontSize: 12)),
                  const SizedBox(height: 8),
                  // Friends list
                  Expanded(child: _buildFriendsList()),
                ],
              ),
            ),
          ),
          if (_isCreating)
            Container(
              color: Colors.black54,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildFriendGroupsRow() {
    return StreamBuilder<List<FriendGroup>>(
      stream: FriendService.getFriendGroupsStream(),
      builder: (context, snap) {
        final groups = snap.data ?? [];
        if (groups.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quick Add from Groups', style: GoogleFonts.lato(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: groups.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final g = groups[i];
                  return LiquidGlassButton.text(
                    onTap: () => setState(() => _selectedMemberIds.addAll(g.memberIds)),
                    text: '${g.name} (${g.memberIds.length})',
                    accentColor: g.color,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFriendsList() {
    return StreamBuilder<List<Friend>>(
      stream: FriendService.getFriendsStream(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final friends = snap.data ?? [];
        final filtered = _searchQuery.isEmpty
            ? friends
            : friends.where((f) =>
                f.displayName.toLowerCase().contains(_searchQuery) ||
                f.email.toLowerCase().contains(_searchQuery)).toList();
        if (filtered.isEmpty) {
          return Center(child: Text('No friends found', style: GoogleFonts.lato(color: Colors.grey[400])));
        }
        return ListView.builder(
          itemCount: filtered.length,
          itemBuilder: (_, i) {
            final f = filtered[i];
            final isSelected = _selectedMemberIds.contains(f.userId);
            return LiquidGlass(
              borderRadius: 12,
              padding: EdgeInsets.zero,
              borderColor: isSelected ? AppColors.primaryAccentColor.withValues(alpha: 0.4) : Colors.transparent,
              child: ListTile(
                leading: UnifiedProfileAvatar(userId: f.userId, radius: 22, enableCache: true),
                title: Text(f.displayName, style: GoogleFonts.lato(color: Colors.white)),
                subtitle: Text(f.email, style: GoogleFonts.lato(color: Colors.grey[400], fontSize: 12)),
                trailing: Checkbox(
                  value: isSelected,
                  onChanged: (v) => setState(() => v == true ? _selectedMemberIds.add(f.userId) : _selectedMemberIds.remove(f.userId)),
                  activeColor: AppColors.primaryAccentColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
                onTap: () => setState(() => isSelected ? _selectedMemberIds.remove(f.userId) : _selectedMemberIds.add(f.userId)),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _createGroupChat() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      LiquidSnack.error(title: 'Validation', message: 'Group name is required');
      return;
    }
    if (_selectedMemberIds.length < 2) {
      LiquidSnack.error(title: 'Validation', message: 'Select at least 2 members');
      return;
    }
    setState(() => _isCreating = true);
    try {
      final success = await ChatManagementController.instance.createGroupChat(
        memberIds: _selectedMemberIds.toList(),
        groupName: name,
      );
      if (success && mounted) {
        LiquidSnack.success(title: 'Created', message: 'Group chat "$name" created!');
        Navigator.pop(context);
      } else if (mounted) {
        LiquidSnack.error(title: 'Error', message: 'Failed to create group chat');
      }
    } catch (e) {
      if (mounted) LiquidSnack.error(title: 'Error', message: 'Error: $e');
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }
}
