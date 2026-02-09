import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/friends/friend_group.dart';
import '../../models/friends/friend.dart';
import '../../services/friends/friend_service.dart';
import '../../values/values.dart';
import '../../widgets/unified_profile_avatar.dart';
import 'package:shopple/widgets/common/liquid_glass_button.dart';
import 'package:shopple/widgets/common/liquid_snack.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';
import 'package:shopple/widgets/dark_background/dark_radial_background.dart';
import 'package:shopple/widgets/common/page_header.dart';

class FriendGroupsScreen extends StatefulWidget {
  const FriendGroupsScreen({super.key});

  @override
  State<FriendGroupsScreen> createState() => _FriendGroupsScreenState();
}

class _FriendGroupsScreenState extends State<FriendGroupsScreen> {
  bool _isCreatingGroup = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          DarkRadialBackground(color: AppColors.background, position: "topLeft"),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PageHeader(
                    title: "Friend Groups",
                    actions: [
                      PageHeaderAction.iconButton(
                        icon: Icons.add,
                        onPressed: _showCreateGroupDialog,
                        tooltip: 'Create Group',
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: StreamBuilder<List<FriendGroup>>(
                      stream: FriendService.getFriendGroupsStream(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.error, size: 64, color: Colors.red),
                                const SizedBox(height: 16),
                                Text('Error loading groups', style: GoogleFonts.lato(color: Colors.white)),
                                const SizedBox(height: 8),
                                LiquidGlassButton.text(onTap: () => setState(() {}), text: 'Retry'),
                              ],
                            ),
                          );
                        }
                        final groups = snapshot.data ?? [];
                        if (groups.isEmpty) return _buildEmptyState();
                        return ListView.builder(
                          itemCount: groups.length,
                          itemBuilder: (context, index) => _buildGroupTile(groups[index]),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_outlined, size: 64, color: Colors.grey[600]),
          const SizedBox(height: 16),
          Text('No Friend Groups',
              style: GoogleFonts.lato(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 8),
          Text('Create groups to organize your friends\nby family, work, school, etc.',
              textAlign: TextAlign.center, style: GoogleFonts.lato(color: Colors.grey[400])),
          const SizedBox(height: 24),
          LiquidGlassButton.primary(
            onTap: _createDefaultGroups,
            icon: Icons.auto_awesome,
            text: 'Create Default Groups',
            gradientColors: [AppColors.primaryAccentColor, AppColors.primaryAccentColor.withValues(alpha: 0.8)],
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          const SizedBox(height: 12),
          LiquidGlassButton.text(
            onTap: _showCreateGroupDialog,
            text: 'Create Custom Group',
            accentColor: AppColors.primaryAccentColor,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupTile(FriendGroup group) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LiquidGlass(
        borderRadius: 16,
        padding: EdgeInsets.zero,
        gradientColors: [group.color.withValues(alpha: 0.08), group.color.withValues(alpha: 0.03)],
        borderColor: group.color.withValues(alpha: 0.2),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            width: 48, height: 48,
            decoration: BoxDecoration(color: group.color, borderRadius: BorderRadius.circular(14)),
            child: Icon(_getIconDataStatic(group.iconName), color: Colors.white, size: 24),
          ),
          title: Text(group.name,
              style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (group.description?.isNotEmpty == true) ...[
                const SizedBox(height: 2),
                Text(group.description!, style: GoogleFonts.lato(color: Colors.grey[400], fontSize: 13),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 4),
              Text('${group.memberIds.length} member${group.memberIds.length != 1 ? 's' : ''}',
                  style: GoogleFonts.lato(color: group.color.withValues(alpha: 0.8), fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (group.memberIds.isNotEmpty)
                SizedBox(
                  width: (group.memberIds.length.clamp(0, 3) * 20.0) + 10,
                  height: 30,
                  child: Stack(
                    children: [
                      ...group.memberIds.take(3).toList().asMap().entries.map(
                        (entry) => Positioned(
                          left: entry.key * 20.0,
                          child: UnifiedProfileAvatar(userId: entry.value, radius: 15, enableCache: true),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, color: Colors.grey[500]),
            ],
          ),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => GroupDetailScreen(group: group))),
        ),
      ),
    );
  }

  void _showCreateGroupDialog() {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    Color selectedColor = AppColors.primaryAccentColor;
    String selectedIcon = 'group';
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Create Friend Group', style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              _field(nameController, 'Group Name'),
              const SizedBox(height: 16),
              _field(descController, 'Description (Optional)', maxLines: 2),
              const SizedBox(height: 16),
              Text('Color', style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: _colorOptions.map((c) => GestureDetector(
                onTap: () => setState(() => selectedColor = c),
                child: Container(width: 36, height: 36, decoration: BoxDecoration(
                  color: c, shape: BoxShape.circle,
                  border: selectedColor == c ? Border.all(color: Colors.white, width: 3) : null,
                  boxShadow: selectedColor == c ? [BoxShadow(color: c.withValues(alpha: 0.5), blurRadius: 8)] : null,
                )),
              )).toList()),
              const SizedBox(height: 16),
              Text('Icon', style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: _iconOptions.map((i) => GestureDetector(
                onTap: () => setState(() => selectedIcon = i['name'] as String),
                child: Container(width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: selectedIcon == i['name'] ? selectedColor : Colors.grey[700],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(i['icon'] as IconData, color: Colors.white, size: 20)),
              )).toList()),
            ]),
          ),
          actions: [
            LiquidGlassButton.text(onTap: () => Navigator.pop(context), text: 'Cancel'),
            LiquidGlassGradientButton(
              onTap: _isCreatingGroup ? null : () => _createGroup(context, nameController.text.trim(), descController.text.trim(), selectedColor, selectedIcon),
              gradientColors: [selectedColor, selectedColor.withValues(alpha: 0.8)],
              customChild: _isCreatingGroup
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Create', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _field(TextEditingController c, String label, {int maxLines = 1}) => TextField(
    controller: c, style: GoogleFonts.lato(color: Colors.white), maxLines: maxLines,
    decoration: InputDecoration(
      labelText: label, labelStyle: GoogleFonts.lato(color: Colors.grey[400]),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey[600]!)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.primaryAccentColor)),
    ),
  );

  void _createGroup(BuildContext ctx, String name, String desc, Color color, String icon) async {
    if (name.isEmpty) { LiquidSnack.error(title: 'Validation', message: 'Group name is required'); return; }
    setState(() => _isCreatingGroup = true);
    try {
      await FriendService.createFriendGroup(name: name, description: desc.isEmpty ? null : desc, color: color, iconName: icon);
      if (ctx.mounted) Navigator.pop(ctx);
      if (mounted) LiquidSnack.success(title: 'Group Created', message: '"$name" created successfully!');
    } catch (e) {
      if (mounted) LiquidSnack.error(title: 'Error', message: 'Error creating group: $e');
    } finally {
      if (mounted) setState(() => _isCreatingGroup = false);
    }
  }

  void _createDefaultGroups() async {
    try {
      await FriendService.createDefaultFriendGroups();
      if (mounted) LiquidSnack.success(title: 'Groups Created', message: 'Default friend groups created!');
    } catch (e) {
      if (mounted) LiquidSnack.error(title: 'Error', message: 'Error creating groups: $e');
    }
  }

  static const _colorOptions = [Colors.blue, Colors.green, Colors.orange, Colors.purple, Colors.pink, Colors.teal, Colors.red, Colors.indigo, Colors.cyan, Colors.amber];
  static final _iconOptions = [
    {'icon': Icons.group, 'name': 'group'},
    {'icon': Icons.family_restroom, 'name': 'family_restroom'},
    {'icon': Icons.work, 'name': 'work'},
    {'icon': Icons.school, 'name': 'school'},
    {'icon': Icons.favorite, 'name': 'favorite'},
    {'icon': Icons.sports_soccer, 'name': 'sports_soccer'},
    {'icon': Icons.music_note, 'name': 'music_note'},
    {'icon': Icons.local_cafe, 'name': 'local_cafe'},
    {'icon': Icons.beach_access, 'name': 'beach_access'},
    {'icon': Icons.fitness_center, 'name': 'fitness_center'},
  ];

  static IconData _getIconDataStatic(String name) {
    switch (name) {
      case 'family_restroom': return Icons.family_restroom;
      case 'school': return Icons.school;
      case 'work': return Icons.work;
      case 'favorite': return Icons.favorite;
      case 'sports_soccer': return Icons.sports_soccer;
      case 'music_note': return Icons.music_note;
      case 'local_cafe': return Icons.local_cafe;
      case 'beach_access': return Icons.beach_access;
      case 'fitness_center': return Icons.fitness_center;
      default: return Icons.group;
    }
  }
}

// =============================================================================
// Group Detail Screen
// =============================================================================
class GroupDetailScreen extends StatefulWidget {
  final FriendGroup group;
  const GroupDetailScreen({super.key, required this.group});
  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  late FriendGroup _group;

  @override
  void initState() {
    super.initState();
    _group = widget.group;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          DarkRadialBackground(color: AppColors.background, position: "topLeft"),
          SafeArea(
            child: Column(
              children: [
                  Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios, color: Colors.white)),
                      Expanded(child: PageHeader(title: _group.name, actions: [
                        PageHeaderAction.iconButton(icon: Icons.edit, onPressed: _showEditDialog, tooltip: 'Edit'),
                        PageHeaderAction.iconButton(icon: Icons.delete_outline, onPressed: _confirmDelete, tooltip: 'Delete'),
                      ])),
                    ],
                  ),
                ),
                // Group Info Card
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: LiquidGlass(
                    borderRadius: 20, padding: const EdgeInsets.all(24),
                    gradientColors: [_group.color.withValues(alpha: 0.15), _group.color.withValues(alpha: 0.05)],
                    borderColor: _group.color.withValues(alpha: 0.3),
                    child: Column(children: [
                      Container(
                        width: 72, height: 72,
                        decoration: BoxDecoration(
                          color: _group.color, borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: _group.color.withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, 6))],
                        ),
                        child: Icon(_FriendGroupsScreenState._getIconDataStatic(_group.iconName), color: Colors.white, size: 36),
                      ),
                      const SizedBox(height: 16),
                      Text(_group.name, style: GoogleFonts.lato(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                      if (_group.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        Text(_group.description!, style: GoogleFonts.lato(color: Colors.grey[400]), textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: 8),
                      Text('${_group.memberIds.length} member${_group.memberIds.length != 1 ? 's' : ''}',
                          style: GoogleFonts.lato(color: _group.color, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: LiquidGlassButton.primary(
                    onTap: _showAddMembersSheet, icon: Icons.person_add, text: 'Add Members',
                    gradientColors: [_group.color, _group.color.withValues(alpha: 0.7)],
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(children: [
                    Text('Members', style: GoogleFonts.lato(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: _group.color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                      child: Text('${_group.memberIds.length}', style: GoogleFonts.lato(color: _group.color, fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                Expanded(child: _group.memberIds.isEmpty ? _buildNoMembers() : _buildMembersList()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoMembers() => Center(
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.people_outline, size: 48, color: Colors.grey[600]),
      const SizedBox(height: 12),
      Text('No members yet', style: GoogleFonts.lato(fontSize: 16, color: Colors.grey[400])),
      const SizedBox(height: 4),
      Text('Tap "Add Members" to invite friends', style: GoogleFonts.lato(fontSize: 13, color: Colors.grey[600]), textAlign: TextAlign.center),
    ]),
  );

  Widget _buildMembersList() => StreamBuilder<List<Friend>>(
    stream: FriendService.getFriendsStream(),
    builder: (context, snapshot) {
      final allFriends = snapshot.data ?? [];
      final members = allFriends.where((f) => _group.memberIds.contains(f.userId)).toList();
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: members.length,
        itemBuilder: (context, index) {
          final member = members[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: LiquidGlass(
              borderRadius: 14, padding: EdgeInsets.zero,
              child: ListTile(
                leading: UnifiedProfileAvatar(userId: member.userId, radius: 22, enableCache: true),
                title: Text(member.displayName, style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.w600)),
                subtitle: Text(member.email, style: GoogleFonts.lato(color: Colors.grey[400], fontSize: 12)),
                trailing: LiquidGlassButton.icon(onTap: () => _removeMember(member), icon: Icons.remove_circle_outline, isDestructive: true, size: 34),
              ),
            ),
          );
        },
      );
    },
  );

  void _showAddMembersSheet() async {
    final allFriends = await FriendService.getFriendsList();
    final nonMembers = allFriends.where((f) => !_group.memberIds.contains(f.userId)).toList();
    if (!mounted) return;
    if (nonMembers.isEmpty) {
      LiquidSnack.info(title: 'No Friends Available', message: 'All your friends are already in this group.');
      return;
    }
    final selected = <String>{};
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          height: MediaQuery.of(ctx).size.height * 0.7,
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(children: [
            Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(color: Colors.grey[600], borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Add Members', style: GoogleFonts.lato(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                LiquidGlassGradientButton(
                  onTap: selected.isEmpty ? null : () async {
                    Navigator.pop(ctx);
                    try {
                      await FriendService.addFriendsToGroup(groupId: _group.id, friendIds: selected.toList());
                      if (mounted) {
                        setState(() => _group = _group.copyWith(memberIds: [..._group.memberIds, ...selected]));
                        LiquidSnack.success(title: 'Members Added', message: '${selected.length} member(s) added');
                      }
                    } catch (e) {
                      if (mounted) LiquidSnack.error(title: 'Error', message: 'Failed to add members: $e');
                    }
                  },
                  gradientColors: [_group.color, _group.color.withValues(alpha: 0.8)],
                  customChild: Text('Add (${selected.length})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                ),
              ]),
            ),
            const Divider(color: Colors.grey, height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                itemCount: nonMembers.length,
                itemBuilder: (_, i) {
                  final f = nonMembers[i];
                  final isSel = selected.contains(f.userId);
                  return ListTile(
                    leading: UnifiedProfileAvatar(userId: f.userId, radius: 22, enableCache: true),
                    title: Text(f.displayName, style: GoogleFonts.lato(color: Colors.white)),
                    subtitle: Text(f.email, style: GoogleFonts.lato(color: Colors.grey[400], fontSize: 12)),
                    trailing: Checkbox(value: isSel, onChanged: (v) => setSheet(() => v == true ? selected.add(f.userId) : selected.remove(f.userId)),
                        activeColor: _group.color, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
                    onTap: () => setSheet(() => isSel ? selected.remove(f.userId) : selected.add(f.userId)),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _removeMember(Friend member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Remove Member', style: GoogleFonts.lato(color: Colors.white)),
        content: Text('Remove ${member.displayName} from ${_group.name}?', style: GoogleFonts.lato(color: Colors.grey[300])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: GoogleFonts.lato(color: Colors.grey[400]))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Remove', style: GoogleFonts.lato(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await FriendService.removeFriendsFromGroup(groupId: _group.id, friendIds: [member.userId]);
      if (mounted) {
        setState(() => _group = _group.copyWith(memberIds: _group.memberIds.where((id) => id != member.userId).toList()));
        LiquidSnack.success(title: 'Removed', message: '${member.displayName} removed');
      }
    } catch (e) {
      if (mounted) LiquidSnack.error(title: 'Error', message: 'Failed to remove: $e');
    }
  }

  void _showEditDialog() {
    final nameC = TextEditingController(text: _group.name);
    final descC = TextEditingController(text: _group.description ?? '');
    Color color = _group.color;
    String icon = _group.iconName;
    showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Edit Group', style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            _FriendGroupsScreenState._field(nameC, 'Group Name'),
            const SizedBox(height: 16),
            _FriendGroupsScreenState._field(descC, 'Description', maxLines: 2),
            const SizedBox(height: 16),
            Text('Color', style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: _FriendGroupsScreenState._colorOptions.map((co) => GestureDetector(
              onTap: () => set(() => color = co),
              child: Container(width: 36, height: 36, decoration: BoxDecoration(color: co, shape: BoxShape.circle, border: color == co ? Border.all(color: Colors.white, width: 3) : null)),
            )).toList()),
            const SizedBox(height: 16),
            Text('Icon', style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: _FriendGroupsScreenState._iconOptions.map((io) => GestureDetector(
              onTap: () => set(() => icon = io['name'] as String),
              child: Container(width: 40, height: 40,
                decoration: BoxDecoration(color: icon == io['name'] ? color : Colors.grey[700], borderRadius: BorderRadius.circular(12)),
                child: Icon(io['icon'] as IconData, color: Colors.white, size: 20)),
            )).toList()),
          ])),
          actions: [
            LiquidGlassButton.text(onTap: () => Navigator.pop(c), text: 'Cancel'),
            LiquidGlassGradientButton(
              onTap: () async {
                final name = nameC.text.trim();
                if (name.isEmpty) { LiquidSnack.error(title: 'Error', message: 'Name required'); return; }
                Navigator.pop(c);
                try {
                  await FriendService.updateFriendGroup(groupId: _group.id, name: name, description: descC.text.trim(), iconName: icon, color: color);
                  if (mounted) { setState(() => _group = _group.copyWith(name: name, description: descC.text.trim(), iconName: icon, color: color)); LiquidSnack.success(title: 'Updated', message: 'Group updated'); }
                } catch (e) { if (mounted) LiquidSnack.error(title: 'Error', message: 'Update failed: $e'); }
              },
              gradientColors: [color, color.withValues(alpha: 0.8)],
              customChild: const Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Group', style: GoogleFonts.lato(color: Colors.white)),
        content: Text('Delete "${_group.name}"? This cannot be undone.', style: GoogleFonts.lato(color: Colors.grey[300])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: GoogleFonts.lato(color: Colors.grey[400]))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Delete', style: GoogleFonts.lato(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await FriendService.deleteFriendGroup(_group.id);
      if (mounted) { LiquidSnack.success(title: 'Deleted', message: '"${_group.name}" deleted'); Navigator.pop(context); }
    } catch (e) { if (mounted) LiquidSnack.error(title: 'Error', message: 'Delete failed: $e'); }
  }
}
