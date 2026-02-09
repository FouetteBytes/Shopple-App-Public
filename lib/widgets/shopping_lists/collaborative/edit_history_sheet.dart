import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../services/shopping_lists/collaborative_shopping_list_service.dart';
import '../../../bottom_sheets/bottom_sheets.dart';

class EditHistorySheet extends StatelessWidget {
  final String listId;

  const EditHistorySheet({super.key, required this.listId});

  static void show(BuildContext context, String listId) {
    showAppBottomSheet(
      EditHistorySheet(listId: listId),
      isScrollControlled: true,
      maxHeightFactor: 0.85,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_note,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Edit History',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              // List
              Expanded(
                child: StreamBuilder<List<EditHistoryEntry>>(
                  stream: CollaborativeShoppingListService.getEditHistoryStream(
                    listId,
                    limit: 200,
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final entries = snapshot.data ?? const <EditHistoryEntry>[];
                    if (entries.isEmpty) {
                      return Center(
                        child: Text(
                          'No edits yet',
                          style: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 16,
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, __) => Divider(
                        color: Colors.white.withValues(alpha: 0.06),
                        indent: 72,
                      ),
                      itemBuilder: (context, index) {
                        final e = entries[index];
                        return _EditHistoryTile(entry: e);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
    );
  }
}

class _EditHistoryTile extends StatelessWidget {
  final EditHistoryEntry entry;
  const _EditHistoryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.blue.withValues(alpha: 0.8)),
            ),
            child: const Icon(Icons.edit, color: Colors.blue, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.3,
                    ),
                    children: [
                      TextSpan(
                        text: entry.editedByName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const TextSpan(text: ' changed '),
                      TextSpan(
                        text: entry.field,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _format(entry.timestamp),
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _row('Old', entry.oldValue),
                      const SizedBox(height: 6),
                      _row('New', entry.newValue),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, dynamic value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 48,
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _stringify(value),
            style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
          ),
        ),
      ],
    );
  }

  String _stringify(dynamic value) {
    if (value == null) return '—';
    if (value is num || value is bool) return '$value';
    if (value is String) return value.isEmpty ? '—' : value;
    return value.toString();
  }

  String _format(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'just now';
  }
}
