import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class UserService {
  static final Map<String, UserInfo> _cache = {};
  static final Map<String, Future<UserInfo>> _inFlight = {};
  static final ValueNotifier<int> revision = ValueNotifier<int>(
    0,
  ); // Bump when new user added.
  static final _avatarUrlLru = <String, String?>{}; // userId -> avatarUrl.
  static const int _maxAvatarEntries = 150;

  static UserInfo? maybeGet(String userId) => _cache[userId];

  static Future<UserInfo> getUserInfo(String userId) {
    if (_cache.containsKey(userId)) return Future.value(_cache[userId]);
    if (_inFlight.containsKey(userId)) return _inFlight[userId]!;
    final fut = _fetch(userId);
    _inFlight[userId] = fut;
    return fut;
  }

  static Future<void> prefetch(List<String> userIds) async {
    final missing = userIds
        .where((id) => !_cache.containsKey(id) && !_inFlight.containsKey(id))
        .toList();
    if (missing.isEmpty) return;
    await Future.wait(missing.map(getUserInfo));
  }

  static Future<UserInfo> _fetch(String userId) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
      if (doc.exists) {
        final data = doc.data()!;
        String displayName = (data['displayName'] as String?)?.trim() ?? '';
        if (displayName.isEmpty) {
          final firstName = (data['firstName'] as String?)?.trim();
          final lastName = (data['lastName'] as String?)?.trim();
          if (firstName != null && firstName.isNotEmpty) {
            displayName = lastName != null && lastName.isNotEmpty
                ? '$firstName $lastName'
                : firstName;
          } else {
            final fullName =
                (data['fullName'] as String?)?.trim() ??
                (data['name'] as String?)?.trim() ??
                '';
            if (fullName.isNotEmpty) {
              displayName = fullName;
            }
          }
        }
        if (displayName.isEmpty) {
          displayName = 'User';
        }
        final info = UserInfo(
          id: userId,
          displayName: displayName,
          email: data['email'] ?? (userId.contains('@') ? userId : '$userId@example.com'),
          avatarUrl: data['photoURL'],
        );
        _cache[userId] = info;
                 
        if (info.avatarUrl != null) {
          _avatarUrlLru[userId] = info.avatarUrl;
          if (_avatarUrlLru.length > _maxAvatarEntries) {
            _avatarUrlLru.remove(_avatarUrlLru.keys.first);
          }
        }
        revision.value++; // Notify listeners.
        return info;
      }
    } catch (e) {
      debugPrint('Error fetching user info for $userId: $e');
    }

    // Fallback if fetch fails or doc doesn't exist
    final info = UserInfo(
      id: userId,
      displayName: 'User',
      email: userId.contains('@') ? userId : '$userId@example.com',
      avatarUrl: null,
    );
    _cache[userId] = info;
    _inFlight.remove(userId);
    revision.value++;
    return info;
  }


  static void clearCache() => _cache.clear();

  // Seed from disk snapshot without triggering network fetch.
  static void seed(UserInfo info) {
    if (info.id.isEmpty) return;
    if (!_cache.containsKey(info.id)) {
      _cache[info.id] = info;
      revision.value++;
      if (info.avatarUrl != null) {
        _avatarUrlLru[info.id] = info.avatarUrl;
        if (_avatarUrlLru.length > _maxAvatarEntries) {
          _avatarUrlLru.remove(_avatarUrlLru.keys.first);
        }
      }
    }
  }

  static Iterable<UserInfo> allCached() => _cache.values;
  static String? cachedAvatarUrl(String userId) => _avatarUrlLru[userId];
}

class UserInfo {
  final String id;
  final String displayName;
  final String email;
  final String? avatarUrl;

  const UserInfo({
    required this.id,
    required this.displayName,
    required this.email,
    this.avatarUrl,
  });
}
