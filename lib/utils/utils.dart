import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/data/data_model.dart';
import 'package:shopple/values/values.dart';
import 'package:shopple/widgets/unified_profile_avatar.dart';
import 'package:shopple/widgets/stacked_images.dart';

class Utils {
  // Use getters so values are fresh and safe after orientation changes.
  static double get screenWidth => Get.width;
  static double get screenHeight => Get.height;
}

class SineCurve extends Curve {
  final double count;

  const SineCurve({this.count = 3});

  @override
  double transform(double t) {
    // Normalized sine wave in [0,1]
    return sin(count * 2 * pi * t) * 0.5 + 0.5;
  }
}

Widget buildStackedImages({
  TextDirection direction = TextDirection.rtl,
  String? numberOfMembers,
  bool addMore = false,
  bool showCount = true,
  double size = 50,
  double xShift = 20,
  List<Map<String, String?>>? memberData,
}) {

  final double avatarRadius = size / 2;
  final double badgeSize = size * 0.8;
  final lastContainer = Container(
    width: badgeSize,
    height: badgeSize,
    decoration: BoxDecoration(
      color: AppColors.primaryText,
      shape: BoxShape.circle,
    ),
    child: Center(
      child: Text(
        numberOfMembers ?? '',
        style: GoogleFonts.lato(
          color: HexColor.fromHex('226AFD'),
          fontSize: badgeSize * 0.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );

  final iconContainer = Container(
    width: badgeSize,
    height: badgeSize,
    decoration: BoxDecoration(
      color: AppColors.primaryAccentColor,
      shape: BoxShape.circle,
    ),
    child: Icon(Icons.add, color: AppColors.primaryText, size: badgeSize * 0.6),
  );

  // Use real member data if provided, otherwise fall back to dummy images
  final List<Widget> items;
  if (memberData != null && memberData.isNotEmpty) {
    items = memberData.take(4).map((m) {
      final userId = m['id'];
      final imageUrl = m['image'];
      final name = m['name'] ?? '?';
      if (userId != null && userId.isNotEmpty) {
        return UnifiedProfileAvatar(
          userId: userId,
          radius: avatarRadius,
          enableCache: true,
        );
      }
      if (imageUrl != null && imageUrl.isNotEmpty) {
        return CircleAvatar(
          radius: avatarRadius,
          backgroundImage: NetworkImage(imageUrl),
          backgroundColor: AppData.groupBackgroundColors[
              name.hashCode.abs() % AppData.groupBackgroundColors.length],
        );
      }
      return CircleAvatar(
        radius: avatarRadius,
        backgroundColor: AppData.groupBackgroundColors[
            name.hashCode.abs() % AppData.groupBackgroundColors.length],
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: GoogleFonts.lato(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: avatarRadius * 0.8,
          ),
        ),
      );
    }).toList();
  } else {
    items = List.generate(
      3,
      (index) => CircleAvatar(
        radius: avatarRadius,
        backgroundColor: AppData.groupBackgroundColors[
            index % AppData.groupBackgroundColors.length],
        child: Icon(Icons.person,
            color: Colors.white70, size: avatarRadius * 0.9),
      ),
    );
  }

  return StackedWidgets(
    direction: direction,
    items: [
      ...items,
      if (showCount) lastContainer,
      if (addMore) iconContainer,
    ],
    size: size,
    xShift: xShift,
  );
}
