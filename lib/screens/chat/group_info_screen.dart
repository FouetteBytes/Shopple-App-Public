import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/services/friends/friend_service.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';
import 'package:shopple/widgets/common/liquid_glass_button.dart';
import 'package:shopple/widgets/common/liquid_snack.dart';
import 'package:shopple/widgets/dark_background/dark_radial_background.dart';
import 'package:shopple/widgets/unified_profile_avatar.dart';
import 'package:shopple/utils/app_logger.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

/// Group info & management screen — view members, add/remove members,
/// leave or delete the group.
class GroupInfoScreen extends StatefulWidget {
  final Channel channel;
  const GroupInfoScreen({super.key, required this.channel});

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  bool _isBusy = false;

  Channel get _channel => widget.channel;

  String get _groupName => _channel.name ?? 'Group Chat';

  String? get _currentUserId {
    try {
      return StreamChatCore.of(context).currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  List<Member> get _members => _channel.state?.members.toList() ?? [];

  bool get _isCurrentUserCreator {
    final uid = _currentUserId;
    if (uid == null) return false;
    return _channel.createdBy?.id == uid;
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          DarkRadialBackground(
              color: AppColors.background, position: "topLeft"),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    children: [
                      _buildGroupIcon(),
                      const SizedBox(height: 24),
                      _buildMembersSection(),
                      const SizedBox(height: 24),
                      _buildActions(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_isBusy)
            Container(
              color: Colors.black54,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  // ── Header ──

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
      child: Row(
        children: [
          LiquidGlassButton.icon(
            icon: Icons.arrow_back_ios,
            iconColor: AppColors.primaryText,
            onTap: () => Get.back(),
            size: 40,
            iconSize: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _groupName,
              style: GoogleFonts.lato(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // ── Group icon with stacked member avatars ──

  Widget _buildGroupIcon() {
    final members = _members;
    final displayCount = members.length.clamp(0, 4);
    final displayMembers = members.take(displayCount).toList();

    return Center(
      child: Column(
        children: [
          // Stacked circular avatars arranged in a 2×2 grid inside a circle
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryAccentColor.withValues(alpha: 0.15),
              border: Border.all(
                  color:
                      AppColors.primaryAccentColor.withValues(alpha: 0.3),
                  width: 2),
            ),
            child: ClipOval(
              child: displayMembers.isEmpty
                  ? const Icon(Icons.group,
                      color: Colors.white54, size: 36)
                  : GridView.count(
                      crossAxisCount: displayMembers.length <= 2 ? 2 : 2,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(8),
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      children: displayMembers.map((m) {
                        return UnifiedProfileAvatar(
                          userId: m.userId!,
                          radius: 14,
                          enableCache: true,
                        );
                      }).toList(),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${members.length} member${members.length == 1 ? '' : 's'}',
            style: GoogleFonts.lato(
                color: Colors.grey[400],
                fontSize: 14,
                fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // ── Members list ──

  Widget _buildMembersSection() {
    final members = _members;
    final uid = _currentUserId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Members',
                style: GoogleFonts.lato(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
            const Spacer(),
            LiquidGlassButton.icon(
              icon: Icons.person_add_alt_1,
              iconColor: AppColors.primaryAccentColor,
              onTap: _showAddMembersSheet,
              size: 36,
              iconSize: 20,
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...members.map((m) {
          final user = m.user;
          final isMe = user?.id == uid;
          final isCreator = _channel.createdBy?.id == user?.id;

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: LiquidGlass(
              borderRadius: 14,
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: user != null
                    ? UnifiedProfileAvatar(
                        userId: user.id,
                        radius: 20,
                        enableCache: true,
                      )
                    : CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.grey[800],
                        child: const Icon(Icons.person,
                            color: Colors.white54, size: 20),
                      ),
                title: Text(
                  '${user?.name ?? 'Unknown'}${isMe ? ' (You)' : ''}',
                  style: GoogleFonts.lato(
                      color: Colors.white, fontWeight: FontWeight.w500),
                ),
                subtitle: isCreator
                    ? Text('Group Admin',
                        style: GoogleFonts.lato(
                            color: AppColors.primaryAccentColor,
                            fontSize: 12))
                    : null,
                trailing: (!isMe && _isCurrentUserCreator)
                    ? IconButton(
                        icon: const Icon(Icons.remove_circle_outline,
                            color: Colors.redAccent, size: 22),
                        onPressed: () =>
                            _confirmRemoveMember(user?.id, user?.name),
                      )
                    : null,
              ),
            ),
          );
        }),
      ],
    );
  }

  // ── Bottom actions: Leave / Delete ──

  Widget _buildActions() {
    return Column(
      children: [
        // Leave group (always visible)
        LiquidGlass(
          borderRadius: 14,
          padding: EdgeInsets.zero,
          borderColor: Colors.redAccent.withValues(alpha: 0.3),
          child: ListTile(
            leading: const Icon(Icons.logout, color: Colors.redAccent),
            title: Text('Leave Group',
                style:
                    GoogleFonts.lato(color: Colors.redAccent, fontSize: 15)),
            onTap: _confirmLeaveGroup,
          ),
        ),
        if (_isCurrentUserCreator) ...[
          const SizedBox(height: 12),
          LiquidGlass(
            borderRadius: 14,
            padding: EdgeInsets.zero,
            borderColor: Colors.red.withValues(alpha: 0.4),
            child: ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: Text('Delete Group',
                  style: GoogleFonts.lato(color: Colors.red, fontSize: 15)),
              onTap: _confirmDeleteGroup,
            ),
          ),
        ],
      ],
    );
  }

  // ───────────────────────── Actions ─────────────────────────

  /// Show bottom sheet to pick friends to add
  Future<void> _showAddMembersSheet() async {
    final existingIds =
        _members.map((m) => m.userId).whereType<String>().toSet();

    final friends = await FriendService.getFriendsStream().first;
    final available =
        friends.where((f) => !existingIds.contains(f.userId)).toList();

    if (!mounted) return;

    if (available.isEmpty) {
      LiquidSnack.info(
          title: 'No friends available',
          message: 'All your friends are already in this group.');
      return;
    }

    final Set<String> selected = {};

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.65,
              ),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[600],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                    child: Row(
                      children: [
                        Text('Add Members',
                            style: GoogleFonts.lato(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        const Spacer(),
                        if (selected.isNotEmpty)
                          LiquidGlassButton.text(
                            text:
                                'Add ${selected.length}',
                            onTap: () {
                              Navigator.pop(ctx);
                              _addMembers(selected.toList());
                            },
                            accentColor: AppColors.primaryAccentColor,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                          ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(Icons.close,
                              color: Colors.white70),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView.builder(
                      itemCount: available.length,
                      itemBuilder: (_, i) {
                        final f = available[i];
                        final checked = selected.contains(f.userId);
                        return ListTile(
                          leading: UnifiedProfileAvatar(
                              userId: f.userId,
                              radius: 20,
                              enableCache: true),
                          title: Text(f.displayName,
                              style: GoogleFonts.lato(
                                  color: Colors.white)),
                          subtitle: Text(f.email,
                              style: GoogleFonts.lato(
                                  color: Colors.grey[400],
                                  fontSize: 12)),
                          trailing: Checkbox(
                            value: checked,
                            onChanged: (v) => setSheetState(() {
                              v == true
                                  ? selected.add(f.userId)
                                  : selected.remove(f.userId);
                            }),
                            activeColor:
                                AppColors.primaryAccentColor,
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(4)),
                          ),
                          onTap: () => setSheetState(() {
                            checked
                                ? selected.remove(f.userId)
                                : selected.add(f.userId);
                          }),
                        );
                      },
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

  Future<void> _addMembers(List<String> userIds) async {
    if (userIds.isEmpty) return;
    setState(() => _isBusy = true);
    try {
      await _channel.addMembers(userIds);
      if (mounted) {
        setState(() {});
        LiquidSnack.success(
            title: 'Added',
            message:
                '${userIds.length} member${userIds.length == 1 ? '' : 's'} added');
      }
    } catch (e) {
      AppLogger.e('Failed to add members', error: e);
      if (mounted) {
        LiquidSnack.error(
            title: 'Error', message: 'Failed to add members');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _confirmRemoveMember(String? userId, String? userName) {
    if (userId == null) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Text('Remove Member',
            style: GoogleFonts.lato(color: Colors.white)),
        content: Text(
            'Remove ${userName ?? 'this member'} from the group?',
            style: GoogleFonts.lato(color: Colors.grey[300])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: GoogleFonts.lato(color: Colors.grey))),
          TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _removeMember(userId);
              },
              child: Text('Remove',
                  style: GoogleFonts.lato(color: Colors.redAccent))),
        ],
      ),
    );
  }

  Future<void> _removeMember(String userId) async {
    setState(() => _isBusy = true);
    try {
      await _channel.removeMembers([userId]);
      if (mounted) {
        setState(() {});
        LiquidSnack.success(
            title: 'Removed', message: 'Member removed');
      }
    } catch (e) {
      AppLogger.e('Failed to remove member', error: e);
      if (mounted) {
        LiquidSnack.error(
            title: 'Error', message: 'Failed to remove member');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _confirmLeaveGroup() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Text('Leave Group',
            style: GoogleFonts.lato(color: Colors.white)),
        content: Text('Are you sure you want to leave "$_groupName"?',
            style: GoogleFonts.lato(color: Colors.grey[300])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: GoogleFonts.lato(color: Colors.grey))),
          TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _leaveGroup();
              },
              child: Text('Leave',
                  style: GoogleFonts.lato(color: Colors.redAccent))),
        ],
      ),
    );
  }

  Future<void> _leaveGroup() async {
    final uid = _currentUserId;
    if (uid == null) return;
    setState(() => _isBusy = true);
    try {
      await _channel.removeMembers([uid]);
      if (mounted) {
        LiquidSnack.success(
            title: 'Left', message: 'You left "$_groupName"');
        // Pop back to chat list
        Get.until((route) => route.isFirst);
      }
    } catch (e) {
      AppLogger.e('Failed to leave group', error: e);
      if (mounted) {
        LiquidSnack.error(
            title: 'Error', message: 'Failed to leave group');
        setState(() => _isBusy = false);
      }
    }
  }

  void _confirmDeleteGroup() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Group',
            style: GoogleFonts.lato(color: Colors.white)),
        content: Text(
            'This will permanently delete "$_groupName" for all members. This cannot be undone.',
            style: GoogleFonts.lato(color: Colors.grey[300])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: GoogleFonts.lato(color: Colors.grey))),
          TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _deleteGroup();
              },
              child: Text('Delete',
                  style: GoogleFonts.lato(color: Colors.red))),
        ],
      ),
    );
  }

  Future<void> _deleteGroup() async {
    setState(() => _isBusy = true);
    try {
      await _channel.delete();
      if (mounted) {
        LiquidSnack.success(
            title: 'Deleted', message: '"$_groupName" deleted');
        Get.until((route) => route.isFirst);
      }
    } catch (e) {
      AppLogger.e('Failed to delete group', error: e);
      if (mounted) {
        LiquidSnack.error(
            title: 'Error', message: 'Failed to delete group');
        setState(() => _isBusy = false);
      }
    }
  }
}
