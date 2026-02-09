import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/controllers/chat/chat_session_controller.dart';
import 'package:shopple/controllers/chat/chat_management_controller.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';
import 'package:shopple/widgets/common/liquid_glass_button.dart';
import 'package:shopple/widgets/common/liquid_snack.dart';
import 'package:shopple/widgets/dark_background/dark_radial_background.dart';
import 'package:shopple/widgets/common/page_header.dart';

class ChatSettingsScreen extends StatelessWidget {
  const ChatSettingsScreen({super.key});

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
                  Row(
                    children: [
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios, color: Colors.white)),
                      const Expanded(child: PageHeader(title: "Chat Settings")),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: ListView(
                      children: [
                        // Connection Status
                        _buildSectionTitle('Connection'),
                        const SizedBox(height: 12),
                        Obx(() {
                          final session = ChatSessionController.instance;
                          return LiquidGlass(
                            borderRadius: 16,
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 12, height: 12,
                                      decoration: BoxDecoration(
                                        color: session.isConnected ? AppColors.primaryGreen : AppColors.error,
                                        shape: BoxShape.circle,
                                        boxShadow: [BoxShadow(
                                          color: (session.isConnected ? AppColors.primaryGreen : AppColors.error).withValues(alpha: 0.5),
                                          blurRadius: 8,
                                        )],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      session.isConnected ? 'Connected' : 'Disconnected',
                                      style: GoogleFonts.lato(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                                    ),
                                    const Spacer(),
                                    LiquidGlassButton.text(
                                      onTap: () async {
                                        if (session.isConnected) {
                                          await session.disconnectUser();
                                          LiquidSnack.info(title: 'Chat', message: 'Disconnected from chat');
                                        } else {
                                          LiquidSnack.info(title: 'Chat', message: 'Reconnecting...');
                                          await session.connectUser();
                                          if (session.isConnected) {
                                            LiquidSnack.success(title: 'Chat', message: 'Connected successfully');
                                            ChatManagementController.instance.refreshChannels();
                                          }
                                        }
                                      },
                                      text: session.isConnected ? 'Disconnect' : 'Connect',
                                      accentColor: session.isConnected ? AppColors.error : AppColors.primaryGreen,
                                    ),
                                  ],
                                ),
                                if (session.errorMessage != null) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.error.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.error_outline, color: Colors.red, size: 16),
                                        const SizedBox(width: 8),
                                        Expanded(child: Text(session.errorMessage!, style: GoogleFonts.lato(color: Colors.red, fontSize: 12))),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 24),

                        // Chat Statistics
                        _buildSectionTitle('Statistics'),
                        const SizedBox(height: 12),
                        Obx(() {
                          final mgmt = ChatManagementController.instance;
                          final totalChannels = mgmt.channels.length;
                          final unread = mgmt.totalUnreadCount;
                          return LiquidGlass(
                            borderRadius: 16,
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                _statRow('Total Conversations', '$totalChannels'),
                                const Divider(color: Colors.grey, height: 24),
                                _statRow('Unread Messages', '$unread', highlight: unread > 0),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 24),

                        // Actions
                        _buildSectionTitle('Actions'),
                        const SizedBox(height: 12),
                        LiquidGlass(
                          borderRadius: 16,
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              _actionTile(
                                icon: Icons.refresh,
                                title: 'Refresh Conversations',
                                subtitle: 'Reload all chat channels',
                                onTap: () {
                                  ChatManagementController.instance.refreshChannels();
                                  LiquidSnack.success(title: 'Refreshed', message: 'Chat conversations refreshed');
                                },
                              ),
                              const Divider(color: Colors.grey, height: 1, indent: 56),
                              _actionTile(
                                icon: Icons.mark_email_read,
                                title: 'Mark All as Read',
                                subtitle: 'Clear all unread indicators',
                                onTap: () async {
                                  final mgmt = ChatManagementController.instance;
                                  for (final ch in mgmt.channels) {
                                    try { await ch.markRead(); } catch (_) {}
                                  }
                                  mgmt.refreshChannels();
                                  LiquidSnack.success(title: 'Done', message: 'All conversations marked as read');
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],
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

  Widget _buildSectionTitle(String title) => Text(
    title,
    style: GoogleFonts.lato(color: Colors.grey[400], fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 1),
  );

  Widget _statRow(String label, String value, {bool highlight = false}) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: GoogleFonts.lato(color: Colors.grey[300], fontSize: 14)),
      Text(value, style: GoogleFonts.lato(
        color: highlight ? AppColors.primaryAccentColor : Colors.white,
        fontSize: 16, fontWeight: FontWeight.bold,
      )),
    ],
  );

  Widget _actionTile({required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) => ListTile(
    leading: Icon(icon, color: AppColors.primaryAccentColor),
    title: Text(title, style: GoogleFonts.lato(color: Colors.white, fontWeight: FontWeight.w600)),
    subtitle: Text(subtitle, style: GoogleFonts.lato(color: Colors.grey[400], fontSize: 12)),
    trailing: Icon(Icons.chevron_right, color: Colors.grey[500]),
    onTap: onTap,
  );
}
