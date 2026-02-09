import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../bottom_sheets/bottom_sheets.dart';
import '../../../services/user_service.dart';
import '../../../services/user/user_profile_stream_service.dart';
import '../../unified_profile_avatar.dart';

class ItemAssignmentHistorySheet extends StatelessWidget {
  final String listId;
  final String itemId;
  const ItemAssignmentHistorySheet({
    super.key,
    required this.listId,
    required this.itemId,
  });

  static void show(
    BuildContext context, {
    required String listId,
    required String itemId,
  }) {
    showAppBottomSheet(
      ItemAssignmentHistorySheet(listId: listId, itemId: itemId),
      isScrollControlled: true,
      maxHeightFactor: 0.7,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Text(
                    'Assignment History',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance
                    .doc('shopping_lists/$listId')
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final data =
                      snapshot.data!.data() as Map<String, dynamic>? ?? {};
                  final collab =
                      data['collaboration'] as Map<String, dynamic>? ?? {};
                  final assigns =
                      collab['itemAssignments'] as Map<String, dynamic>? ?? {};
                  final item = assigns[itemId] as Map<String, dynamic>?;
                  final rawHistory = List<Map<String, dynamic>>.from(
                    item?['history'] ?? const [],
                  );
                  rawHistory.sort((a, b) {
                    final ta =
                        (a['timestamp'] as Timestamp?)?.toDate() ??
                        DateTime.fromMillisecondsSinceEpoch(0);
                    final tb =
                        (b['timestamp'] as Timestamp?)?.toDate() ??
                        DateTime.fromMillisecondsSinceEpoch(0);
                    return tb.compareTo(ta);
                  });

                  // Prefetch user profiles for all actors and targets in the history
                  final userIds = <String>{};
                  for (final h in rawHistory) {
                    final uid = (h['userId'] ?? '').toString();
                    final target = (h['newValue'] ?? '').toString();
                    if (uid.isNotEmpty) userIds.add(uid);
                    if (target.isNotEmpty && target.length > 8) userIds.add(target);
                  }
                  if (userIds.isNotEmpty) {
                    UserService.prefetch(userIds.toList());
                    UserProfileStreamService.instance.prefetchUsers(userIds.toList());
                  }

                  if (rawHistory.isEmpty) {
                    return Center(
                      child: Text(
                        'No history yet',
                        style: GoogleFonts.inter(color: Colors.white54),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: rawHistory.length,
                    separatorBuilder: (_, __) => Divider(
                      color: Colors.white.withValues(alpha: 0.06),
                      height: 1,
                    ),
                    itemBuilder: (context, index) {
                      final h = rawHistory[index];
                      final action = (h['actionType'] ?? '').toString();
                      final actorId = (h['userId'] ?? '').toString();
                      final actorName = _resolveDisplayName(
                        actorId,
                        fallback: (h['userName'] ?? 'Someone').toString(),
                      );
                      final when = (h['timestamp'] as Timestamp?)?.toDate();
                      final subtitle = _subtitleFor(action, h);
                      final color = _colorFor(action);
                      return ListTile(
                        leading: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ClipOval(
                              child: UnifiedProfileAvatar(
                                userId: actorId.isNotEmpty ? actorId : null,
                                radius: 20,
                                enableCache: true,
                              ),
                            ),
                            Positioned(
                              bottom: -2,
                              right: -2,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.black, width: 1.5),
                                ),
                                child: Icon(
                                  _iconFor(action),
                                  color: Colors.white,
                                  size: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        title: Text(
                          '$actorName ${_verbFor(action)}',
                          style: GoogleFonts.inter(color: Colors.white),
                        ),
                        subtitle: Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                        trailing: when != null
                            ? Text(
                                _formatRelative(when),
                                style: GoogleFonts.inter(
                                  color: Colors.white38,
                                  fontSize: 12,
                                ),
                              )
                            : null,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
    );
  }

  String _resolveDisplayName(String userId, {String? fallback}) {
    if (userId.isEmpty) return fallback ?? 'Someone';

    // Try live profile data first
    final data = UserProfileStreamService.instance.getCached(userId);
    if (data != null) {
      final display = (data['displayName'] as String?)?.trim();
      if (display != null && display.isNotEmpty) return display;
      final first = (data['firstName'] as String?)?.trim();
      final last = (data['lastName'] as String?)?.trim();
      if (first != null && first.isNotEmpty) {
        return last != null && last.isNotEmpty ? '$first $last' : first;
      }
    }

    // Try UserService cache
    final cached = UserService.maybeGet(userId);
    if (cached != null &&
        cached.displayName.isNotEmpty &&
        cached.displayName != 'Unknown') {
      return cached.displayName;
    }

    // Use fallback name from Firestore history record
    if (fallback != null &&
        fallback.isNotEmpty &&
        fallback.toLowerCase() != 'unknown') {
      return fallback;
    }

    return userId.length > 8 ? '${userId.substring(0, 8)}...' : userId;
  }

  String _verbFor(String action) {
    switch (action) {
      case 'assigned':
        return 'assigned the item';
      case 'reassigned':
        return 'reassigned the item';
      case 'unassigned':
        return 'unassigned the item';
      case 'notes_updated':
        return 'updated assignment notes';
      case 'completed':
        return 'marked it completed';
      default:
        return 'updated assignment';
    }
  }

  String _subtitleFor(String action, Map<String, dynamic> h) {
    switch (action) {
      case 'assigned':
      case 'reassigned':
        final targetId = (h['newValue'] ?? '').toString();
        final targetName = _resolveDisplayName(targetId);
        return 'Assigned to $targetName';
      case 'unassigned':
        return 'Assignment cleared';
      case 'notes_updated':
        final notes = (h['newValue'] ?? '').toString();
        return notes.isEmpty ? 'Notes cleared' : 'Notes: $notes';
      case 'completed':
        return 'Assignment completed';
      default:
        return '';
    }
  }

  IconData _iconFor(String action) {
    switch (action) {
      case 'assigned':
        return Icons.person_add_alt_1;
      case 'reassigned':
        return Icons.swap_horiz;
      case 'unassigned':
        return Icons.person_off;
      case 'notes_updated':
        return Icons.sticky_note_2_outlined;
      case 'completed':
        return Icons.check_circle_outline;
      default:
        return Icons.history;
    }
  }

  Color _colorFor(String action) {
    switch (action) {
      case 'assigned':
        return Colors.blueAccent;
      case 'reassigned':
        return Colors.orangeAccent;
      case 'unassigned':
        return Colors.redAccent;
      case 'notes_updated':
        return Colors.tealAccent;
      case 'completed':
        return Colors.greenAccent;
      default:
        return Colors.white70;
    }
  }

  String _formatRelative(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
