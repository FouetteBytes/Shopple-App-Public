import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';
import 'package:shopple/widgets/common/liquid_glass_button.dart';
import 'package:shopple/bottom_sheets/bottom_sheets.dart';

/// Info sheet explaining how Smart Analysis / Spending Insights works.
class SmartAnalysisInfoSheet extends StatelessWidget {
  const SmartAnalysisInfoSheet({super.key});

  /// Show this info sheet using the global bottom sheet.
  static Future<void> show(BuildContext context) {
    return showAppBottomSheet(
      const SmartAnalysisInfoSheet(),
      title: 'Smart Analysis',
      isScrollControlled: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppSpaces.verticalSpace10,

        // Header with gradient accent
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00B894), Color(0xFF00CEC9)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00B894).withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              AppSpaces.horizontalSpace20,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Smart Insights',
                      style: GoogleFonts.lato(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      'Your intelligent spending analysis',
                      style: GoogleFonts.lato(
                        color: Colors.white70,
                        fontSize: 14,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // How it works
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LiquidGlass(
            enableBlur: true,
            borderRadius: 16,
            padding: const EdgeInsets.all(20),
            gradientColors: [
              Colors.white.withValues(alpha: 0.08),
              Colors.white.withValues(alpha: 0.03),
            ],
            borderColor: Colors.white.withValues(alpha: 0.12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How Smart Analysis Works',
                  style: GoogleFonts.lato(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),

                _buildStep(
                  '1',
                  'Collect Spending History',
                  'We analyse your completed purchases from the last 90 days across all shopping lists',
                  Icons.history_rounded,
                  const Color(0xFF00B894),
                ),

                _buildStep(
                  '2',
                  'Detect Anomalies',
                  'Using statistical z-score analysis, we flag days where spending is significantly above your average',
                  Icons.warning_amber_rounded,
                  const Color(0xFFE17055),
                ),

                _buildStep(
                  '3',
                  'Analyse Trends',
                  'We compare your current week and month spending against historical averages to spot patterns',
                  Icons.trending_up_rounded,
                  const Color(0xFF6C5CE7),
                ),

                _buildStep(
                  '4',
                  'Generate Predictions',
                  'Based on your daily spending rate, we project whether you\'ll stay within budget this month',
                  Icons.auto_graph_rounded,
                  const Color(0xFFE84393),
                ),
              ],
            ),
          ),
        ),

        AppSpaces.verticalSpace20,

        // What each insight type means
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LiquidGlass(
            enableBlur: true,
            borderRadius: 16,
            padding: const EdgeInsets.all(20),
            gradientColors: [
              Colors.white.withValues(alpha: 0.08),
              Colors.white.withValues(alpha: 0.03),
            ],
            borderColor: const Color(0xFF00B894).withValues(alpha: 0.15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 24,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00B894), Color(0xFF00CEC9)],
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Understanding Your Insights',
                      style: GoogleFonts.lato(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                _buildInsightType(
                  'Spending Anomalies',
                  'Highlights when your daily or category spending is unusually high compared to your average. Uses standard deviation to determine what\'s "unusual."',
                  Icons.notification_important_rounded,
                  Colors.orangeAccent,
                ),

                _buildInsightType(
                  'Budget Predictions',
                  'Projects your end-of-month spending based on your current pace. Warns you if you\'re on track to exceed your budget.',
                  Icons.schedule_rounded,
                  Colors.redAccent,
                ),

                _buildInsightType(
                  'Category Breakdown',
                  'Shows which categories (groceries, household, etc.) you\'re spending the most on and how they compare to previous periods.',
                  Icons.pie_chart_rounded,
                  Colors.blueAccent,
                ),

                _buildInsightType(
                  'Recommendations',
                  'Personalised tips based on your spending patterns — like setting budgets for high-spend categories or adjusting your limits.',
                  Icons.lightbulb_outline_rounded,
                  Colors.amberAccent,
                ),
              ],
            ),
          ),
        ),

        AppSpaces.verticalSpace20,

        // Privacy & data note
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LiquidGlass(
            enableBlur: true,
            borderRadius: 16,
            padding: const EdgeInsets.all(20),
            gradientColors: [
              Colors.white.withValues(alpha: 0.06),
              Colors.white.withValues(alpha: 0.02),
            ],
            borderColor: const Color(0xFF00B894).withValues(alpha: 0.15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Good to Know',
                  style: GoogleFonts.lato(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),

                _buildCapabilityItem(
                  'All analysis runs locally using your data',
                  Icons.phone_android_rounded,
                ),
                _buildCapabilityItem(
                  'No AI or external services — pure mathematical analysis',
                  Icons.calculate_rounded,
                ),
                _buildCapabilityItem(
                  'Insights improve as you track more purchases',
                  Icons.trending_up_rounded,
                ),
                _buildCapabilityItem(
                  'Budget alerts trigger when you cross your set threshold',
                  Icons.notifications_active_rounded,
                ),
                _buildCapabilityItem(
                  'Real-time tracking updates as items are completed',
                  Icons.sync_rounded,
                ),
                const SizedBox(height: 12),
                Text(
                  'Smart Insights uses statistical methods — not AI. Your spending patterns are analysed mathematically to give you accurate, privacy-friendly insights.',
                  style: GoogleFonts.lato(
                    color: Colors.white60,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),

        AppSpaces.verticalSpace20,

        // Close button
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: SizedBox(
            width: double.infinity,
            child: LiquidGlassButton.primary(
              onTap: () => Navigator.pop(context),
              text: 'Got it!',
              gradientColors: [
                const Color(0xFF00B894),
                const Color(0xFF00CEC9),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep(
    String number,
    String title,
    String description,
    IconData icon,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                number,
                style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: color, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: GoogleFonts.lato(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: GoogleFonts.lato(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightType(
    String title,
    String description,
    IconData icon,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.lato(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: GoogleFonts.lato(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCapabilityItem(String text, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: const Color(0xFF00B894)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.lato(
                color: Colors.white70,
                fontSize: 13,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
