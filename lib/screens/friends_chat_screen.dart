import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/festival_models.dart';
import '../services/app_state.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';
import '../widgets/live_location_map_page.dart';
import '../widgets/mood_status_widgets.dart';

class FriendsChatScreen extends StatefulWidget {
  const FriendsChatScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<FriendsChatScreen> createState() => _FriendsChatScreenState();
}

class _FriendsChatScreenState extends State<FriendsChatScreen> {
  bool _showGroupsTab = false;
  Timer? _listPollTimer;

  @override
  void initState() {
    super.initState();
    widget.appState.refreshSocialState();
    _listPollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && widget.appState.isLoggedIn) {
        widget.appState.refreshSocialState();
      }
    });
  }

  @override
  void dispose() {
    _listPollTimer?.cancel();
    super.dispose();
  }

  Future<void> _openMyQrDialog() async {
    final appState = widget.appState;
    if (!appState.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in with a verified account first.')),
      );
      return;
    }

    String? qrPayload;
    DateTime? expiresAt;
    String? errorMsg;
    bool isLoading = true;

    Future<void> loadToken(StateSetter setDlgState) async {
      setDlgState(() {
        isLoading = true;
        errorMsg = null;
      });
      final res = await appState.generateFriendQrToken();
      if (!mounted) return;
      setDlgState(() {
        isLoading = false;
        qrPayload = res.qrPayload;
        expiresAt = res.expiresAt;
        errorMsg = res.ok ? null : (res.error ?? 'Could not generate QR code.');
      });
    }

    bool triggeredInitial = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          if (!triggeredInitial) {
            triggeredInitial = true;
            loadToken(setDlgState);
          }
          final minsLeft =
              expiresAt?.difference(DateTime.now()).inMinutes.clamp(0, 10);

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Row(
              children: [
                Icon(Icons.qr_code_2_rounded, color: Color(0xFFFF2E93)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'My Festival Buddy QR',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: CircularProgressIndicator(),
                  )
                else if (errorMsg != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      errorMsg!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  )
                else if (qrPayload != null) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF7C3AED), width: 3),
                    ),
                    child: QrImageView(
                      data: qrPayload!,
                      version: QrVersions.auto,
                      size: 200,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    appState.visitorName,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  if (appState.visitorUsername.isNotEmpty)
                    Text(
                      appState.visitorUsername,
                      style: const TextStyle(
                        color: Color(0xFF7C3AED),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    minsLeft != null
                        ? 'Valid for ~$minsLeft min • Verified accounts only'
                        : 'Valid for 10 min • Verified accounts only',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: isLoading ? null : () => loadToken(setDlgState),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Refresh QR'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openScanFriendQr() async {
    if (!widget.appState.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in with a verified account first.')),
      );
      return;
    }

    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _FriendQrScannerPage()),
    );
    if (scanned == null || scanned.trim().isEmpty || !mounted) return;

    final res = await widget.appState.connectFriendByQr(scanned);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.ok && res.friend != null
              ? 'Connected with ${res.friend!.name} (${res.friend!.username})!'
              : (res.error ?? 'Could not connect with this QR code.'),
        ),
        backgroundColor: res.ok ? const Color(0xFF10B981) : Colors.redAccent,
      ),
    );
  }

  Future<void> _openDirectChat(BuddyFriend friend) async {
    final dm = await widget.appState.openOrCreateDirectChat(friend.email);
    if (!mounted) return;
    if (dm == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open chat. Check your connection.')),
      );
      return;
    }
    _openChatRoom(dm, friend: friend);
  }

  void _openChatRoom(FriendGroup group, {BuddyFriend? friend}) {
    widget.appState.markGroupAsRead(group.id);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChatRoomSheet(
        appState: widget.appState,
        groupId: group.id,
        initialTitle: group.name,
        isDirect: group.isDirect,
        directFriend: friend,
      ),
    );
  }

  Future<void> _confirmUnfriend(BuddyFriend friend) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Unfriend ${friend.name}?'),
        content: const Text(
          'This immediately stops live location sharing and direct messages between you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Unfriend'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await widget.appState.removeFriend(friend.email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Removed ${friend.name}.' : 'Could not remove friend.'),
      ),
    );
  }

  Future<void> _confirmLeaveGroup(FriendGroup group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Leave "${group.name}"?'),
        content: const Text('You will no longer receive messages from this group.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await widget.appState.leaveFriendGroup(group.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Left "${group.name}".' : 'Could not leave group.'),
      ),
    );
  }

  Future<void> _openCreateGroupDialog() async {
    final friends = widget.appState.myFriends;
    if (friends.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Scan a friend QR first before creating a group.')),
      );
      return;
    }

    final nameCtrl = TextEditingController();
    final searchCtrl = TextEditingController();
    final selectedEmails = <String>{};
    bool allowMembersToAdd = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final visibleFriends = q.isEmpty
              ? friends
              : friends.where((f) {
                  return f.name.toLowerCase().contains(q) ||
                      f.username.toLowerCase().contains(q);
                }).toList();
          return AlertDialog(
            title: const Text('Create Festival Group'),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Group Name',
                      hintText: 'e.g. Mainstage Crew',
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Allow members to add people',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    value: allowMembersToAdd,
                    onChanged: (v) => setDlgState(() => allowMembersToAdd = v),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setDlgState(() {}),
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      hintText: 'Search friends by name or @username',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: visibleFriends.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              'No matching friends',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          )
                        : ListView(
                            shrinkWrap: true,
                            children: visibleFriends.map((f) {
                              final checked = selectedEmails.contains(f.email);
                              return CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                secondary: SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: _buildAvatar(f),
                                ),
                                value: checked,
                                title: Text(
                                  f.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  f.username,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onChanged: (v) {
                                  setDlgState(() {
                                    if (v == true) {
                                      selectedEmails.add(f.email);
                                    } else {
                                      selectedEmails.remove(f.email);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty || selectedEmails.isEmpty) return;
                  final created = await widget.appState.createFriendGroup(
                    groupName: name,
                    memberIds: selectedEmails.toList(),
                    allowMembersToAdd: allowMembersToAdd,
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (created != null && mounted) {
                    _openChatRoom(created);
                  }
                },
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );
    nameCtrl.dispose();
    searchCtrl.dispose();
  }

  Widget _buildAvatar(BuddyFriend friend) {
    if (friend.avatarBase64 != null && friend.avatarBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(friend.avatarBase64!);
        return CircleAvatar(
          radius: 22,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (_) {}
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CircleAvatar(
      radius: 22,
      backgroundColor: isDark
          ? friend.avatarColor.withValues(alpha: 0.2)
          : ArcadeStyle.daylightText,
      child: Text(
        friend.name.isNotEmpty ? friend.name[0].toUpperCase() : '?',
        style: TextStyle(
          color: isDark ? friend.avatarColor : Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 18,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final appState = widget.appState;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final friends = appState.myFriends;
        final groups = appState.friendGroups;

        return RefreshIndicator(
          onRefresh: () => appState.refreshSocialState(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 130),
            children: [
              // QR Connect Actions
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _openMyQrDialog,
                      icon: const Icon(Icons.qr_code_2_rounded, size: 19),
                      label: const Text('My QR', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFF2E93),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _openScanFriendQr,
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                      label: const Text('Scan QR', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Friends / Groups Segmented Toggle
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: Center(child: Text('Friends (${friends.length})')),
                      selected: !_showGroupsTab,
                      onSelected: (_) => setState(() => _showGroupsTab = false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Center(child: Text('Groups (${groups.length})')),
                      selected: _showGroupsTab,
                      onSelected: (_) => setState(() => _showGroupsTab = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (!_showGroupsTab) ...[
                if (friends.isEmpty)
                  PixelCard(
                    strokeColor: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                    strokeWidth: 1.8,
                    fillColor: Colors.transparent,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 40,
                          color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No friends connected yet',
                          style: ArcadeStyle.pixel(
                            fontSize: 12,
                            color: isDark ? Colors.white : ArcadeStyle.daylightText,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap "My QR" to show your 10-minute code or "Scan QR" to connect with a verified Festival Buddy.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...friends.map((friend) {
                    final dm = appState.directChatForFriend(friend.email);
                    final unread = dm?.unreadCount ?? 0;
                    final rawLast = dm?.lastMessageText?.trim() ?? '';
                    final lastPreview = rawLast.isNotEmpty
                        ? (dm!.lastMessageIsMe ? 'You: $rawLast' : rawLast)
                        : 'Tap to start chatting';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: PixelCard(
                        strokeColor: friend.isLocationLive
                            ? ArcadeStyle.green
                            : ArcadeStyle.magenta,
                        strokeWidth: 1.8,
                        fillColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 16,
                        ),
                        onTap: () => _openDirectChat(friend),
                        child: Row(
                          children: [
                            _buildAvatar(friend),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    friend.name,
                                    style: ArcadeStyle.pixel(
                                      fontSize: 13.5,
                                      color: isDark
                                          ? Colors.white
                                          : ArcadeStyle.daylightText,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    lastPreview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: unread > 0
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: unread > 0
                                          ? (isDark
                                              ? Colors.white
                                              : ArcadeStyle.daylightText)
                                          : (isDark
                                              ? Colors.white60
                                              : ArcadeStyle.daylightTextSecondary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Chat',
                              onPressed: () => _openDirectChat(friend),
                              icon: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    color: isDark
                                        ? ArcadeStyle.yellow
                                        : ArcadeStyle.daylightYellow,
                                    size: 25,
                                  ),
                                  if (unread > 0)
                                    Positioned(
                                      right: -6,
                                      top: -6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1.5,
                                        ),
                                        constraints: const BoxConstraints(
                                          minWidth: 18,
                                          minHeight: 18,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF2E93),
                                          borderRadius: BorderRadius.circular(10),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFFFF2E93)
                                                  .withValues(alpha: 0.7),
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: Text(
                                            unread > 99 ? '99+' : '$unread',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Unfriend',
                              icon: const Icon(
                                Icons.person_remove_outlined,
                                color: Colors.redAccent,
                                size: 21,
                              ),
                              onPressed: () => _confirmUnfriend(friend),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ] else ...[
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _openCreateGroupDialog,
                    icon: const Icon(Icons.group_add_rounded, size: 18),
                    label: const Text('New Group'),
                  ),
                ),
                const SizedBox(height: 10),
                if (groups.isEmpty)
                  PixelCard(
                    strokeColor: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                    strokeWidth: 1.8,
                    fillColor: Colors.transparent,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.groups_rounded,
                          size: 40,
                          color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No group chats yet',
                          style: ArcadeStyle.pixel(
                            fontSize: 12,
                            color: isDark ? Colors.white : ArcadeStyle.daylightText,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Create a group with your QR-connected friends to chat and drop meetup pins.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...groups.map((group) {
                    final unread = group.unreadCount;
                    final rawLast = group.lastMessageText?.trim() ?? '';
                    final lastPreview = rawLast.isNotEmpty
                        ? (group.lastMessageIsMe
                            ? 'You: $rawLast'
                            : (group.lastMessageSender != null
                                ? '${group.lastMessageSender}: $rawLast'
                                : rawLast))
                        : '${group.memberIds.length} members';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: PixelCard(
                        strokeColor: ArcadeStyle.cyan,
                        strokeWidth: 1.8,
                        fillColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 16,
                        ),
                        onTap: () => _openChatRoom(group),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor:
                                  const Color(0xFF7C3AED).withValues(alpha: 0.2),
                              child: const Icon(
                                Icons.groups_rounded,
                                color: Color(0xFF7C3AED),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    group.name,
                                    style: ArcadeStyle.pixel(
                                      fontSize: 13.5,
                                      color: isDark
                                          ? Colors.white
                                          : ArcadeStyle.daylightText,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    lastPreview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: unread > 0
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: unread > 0
                                          ? (isDark
                                              ? Colors.white
                                              : ArcadeStyle.daylightText)
                                          : (isDark
                                              ? Colors.white60
                                              : ArcadeStyle.daylightTextSecondary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Open group chat',
                              onPressed: () => _openChatRoom(group),
                              icon: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    color: isDark
                                        ? ArcadeStyle.yellow
                                        : ArcadeStyle.daylightYellow,
                                    size: 25,
                                  ),
                                  if (unread > 0)
                                    Positioned(
                                      right: -6,
                                      top: -6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1.5,
                                        ),
                                        constraints: const BoxConstraints(
                                          minWidth: 18,
                                          minHeight: 18,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF2E93),
                                          borderRadius: BorderRadius.circular(10),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFFFF2E93)
                                                  .withValues(alpha: 0.7),
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: Text(
                                            unread > 99 ? '99+' : '$unread',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Leave Group',
                              icon: const Icon(
                                Icons.exit_to_app_rounded,
                                color: Colors.redAccent,
                                size: 21,
                              ),
                              onPressed: () => _confirmLeaveGroup(group),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FriendQrScannerPage extends StatefulWidget {
  const _FriendQrScannerPage();

  @override
  State<_FriendQrScannerPage> createState() => _FriendQrScannerPageState();
}

class _FriendQrScannerPageState extends State<_FriendQrScannerPage> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Friend QR')),
      body: Stack(
        children: [
          MobileScanner(
            onDetect: (capture) {
              if (_handled) return;
              for (final barcode in capture.barcodes) {
                final raw = barcode.rawValue;
                if (raw != null && raw.trim().isNotEmpty) {
                  _handled = true;
                  Navigator.of(context).pop(raw.trim());
                  return;
                }
              }
            },
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Point your camera at a friend\'s Festival Buddy QR code',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatRoomSheet extends StatefulWidget {
  const _ChatRoomSheet({
    required this.appState,
    required this.groupId,
    required this.initialTitle,
    required this.isDirect,
    this.directFriend,
  });

  final AppState appState;
  final String groupId;
  final String initialTitle;
  final bool isDirect;
  final BuddyFriend? directFriend;

  @override
  State<_ChatRoomSheet> createState() => _ChatRoomSheetState();
}

class _ChatRoomSheetState extends State<_ChatRoomSheet> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _pollTimer;
  bool _sending = false;
  bool _sharingPin = false;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    widget.appState.refreshGroupMessages(widget.groupId).then((_) {
      widget.appState.markGroupAsRead(widget.groupId);
    });
    _pollTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      if (mounted) {
        widget.appState.refreshGroupMessages(widget.groupId).then((_) {
          widget.appState.markGroupAsRead(widget.groupId);
        });
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendText() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _msgCtrl.clear();
    await widget.appState.sendGroupMessage(
      groupId: widget.groupId,
      text: text,
    );
    if (mounted) {
      setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  Future<Position?> _getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Location Services Off'),
            content: const Text(
              'Please turn on Location Services in your phone settings to share your live location.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Geolocator.openLocationSettings();
                },
                child: const Text('Open Settings'),
              ),
            ],
          ),
        );
      }
      return null;
    }

    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Allow Location Permission'),
            content: const Text(
              'Location permission is currently disabled for Festival Buddy. Open Settings to allow location access.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Geolocator.openAppSettings();
                },
                child: const Text('Open Settings'),
              ),
            ],
          ),
        );
      }
      return null;
    }
    if (perm != LocationPermission.whileInUse &&
        perm != LocationPermission.always) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission is required.')),
        );
      }
      return null;
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
  }

  Future<void> _openAttachmentSheet() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.pop(ctx, 'location'),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2C2C2E)
                              : const Color(0xFFE8F5E9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: Color(0xFF22C55E),
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Location',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (action == 'location' && mounted) {
      await _openSendLocationSheet();
    }
  }

  Future<void> _openSendLocationSheet() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    setState(() => _sharingPin = true);
    Position? pos;
    try {
      pos = await _getCurrentPosition();
    } catch (_) {} finally {
      if (mounted) setState(() => _sharingPin = false);
    }
    if (!mounted) return;
    if (pos == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not get GPS location right now.')),
      );
      return;
    }
    final currentPos = pos;

    final mode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF141416) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  const Text(
                    'Send location',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: _StaticMapPreviewCard(
                    latitude: currentPos.latitude,
                    longitude: currentPos.longitude,
                    avatarBase64: widget.appState.visitorAvatarBase64,
                    initial: widget.appState.visitorName.isNotEmpty
                        ? widget.appState.visitorName[0].toUpperCase()
                        : 'M',
                    isLive: true,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E22) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.sensors_rounded, color: Color(0xFF22C55E)),
                      title: const Text(
                        'Share live location',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Choose duration (15 min, 30 min, 1 hour, until stopped)',
                        style: TextStyle(fontSize: 12),
                      ),
                      onTap: () => Navigator.pop(ctx, 'live'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.my_location_rounded, color: Color(0xFF38BDF8)),
                      title: const Text(
                        'Send your current location',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${currentPos.latitude.toStringAsFixed(5)}, ${currentPos.longitude.toStringAsFixed(5)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () => Navigator.pop(ctx, 'pin'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || mode == null) return;
    if (mode == 'pin') {
      await widget.appState.sendGroupMessage(
        groupId: widget.groupId,
        text: '',
        sharedLocationLabel:
            'Current location (${currentPos.latitude.toStringAsFixed(4)}, ${currentPos.longitude.toStringAsFixed(4)})',
        latitude: currentPos.latitude,
        longitude: currentPos.longitude,
      );
      _scrollToBottom();
    } else if (mode == 'live') {
      await _openLiveDurationPicker(currentPos);
    }
  }

  Future<void> _openLiveDurationPicker(Position pos) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const options = [
      (label: '15 minutes', shortLabel: '15 min', mins: 15),
      (label: '30 minutes', shortLabel: '30 min', mins: 30),
      (label: '1 hour', shortLabel: '1 hour', mins: 60),
      (label: 'Until stopped', shortLabel: 'until stopped', mins: null),
    ];
    int selectedIdx = 2; // Default 1 hour like WhatsApp
    final captionCtrl = TextEditingController();
    final wheelCtrl = FixedExtentScrollController(initialItem: selectedIdx);

    final result = await showModalBottomSheet<({int? mins, String label, String caption})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF141416) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SizedBox(width: 40),
                  const Text(
                    'Share live location',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 150,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.09)
                            : Colors.black.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    ListWheelScrollView.useDelegate(
                      controller: wheelCtrl,
                      itemExtent: 44,
                      physics: const FixedExtentScrollPhysics(),
                      perspective: 0.002,
                      onSelectedItemChanged: (idx) =>
                          setSheetState(() => selectedIdx = idx),
                      childDelegate: ListWheelChildBuilderDelegate(
                        childCount: options.length,
                        builder: (ctx, idx) {
                          final active = idx == selectedIdx;
                          return Center(
                            child: Text(
                              options[idx].label,
                              style: TextStyle(
                                fontSize: active ? 20 : 16,
                                fontWeight:
                                    active ? FontWeight.w700 : FontWeight.w400,
                                color: active
                                    ? (isDark ? Colors.white : const Color(0xFF0F172A))
                                    : (isDark ? Colors.white38 : Colors.black38),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: captionCtrl,
                      decoration: InputDecoration(
                        hintText: 'Add a caption',
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF26262A)
                            : const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: () {
                      final chosen = options[selectedIdx];
                      Navigator.pop(ctx, (
                        mins: chosen.mins,
                        label: chosen.shortLabel,
                        caption: captionCtrl.text.trim(),
                      ));
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.black,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    captionCtrl.dispose();
    wheelCtrl.dispose();

    if (result == null || !mounted) return;
    await widget.appState.startChatLiveLocation(
      groupId: widget.groupId,
      latitude: pos.latitude,
      longitude: pos.longitude,
      durationMinutes: result.mins,
      durationLabel: result.label,
      caption: result.caption,
    );
    _scrollToBottom();
  }

  Future<void> _openPinInMaps(ChatMessage msg) async {
    if (msg.latitude == null || msg.longitude == null) return;
    final liveActive = msg.isCurrentlyLive;
    final subtitle = msg.isLiveLocation
        ? (liveActive
            ? (msg.liveExpiresAt == null
                ? 'Live until stopped'
                : 'Live for ${msg.liveDurationLabel ?? "active"}')
            : 'Live location ended')
        : 'Shared location pin';
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LiveLocationMapPage(
          title: msg.isMe ? 'My Location' : msg.senderName,
          subtitle: subtitle,
          targetLat: msg.latitude!,
          targetLng: msg.longitude!,
        ),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _openGroupMembersSheet(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final myEmail = (widget.appState.currentUserEmail ?? widget.appState.visitorEmail)
        .trim()
        .toLowerCase();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? ArcadeStyle.background : ArcadeStyle.daylightCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(
          color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightMagenta,
          width: 1.5,
        ),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: widget.appState,
        builder: (ctx, _) {
          final group = widget.appState.friendGroups
              .where((g) => g.id == widget.groupId)
              .firstOrNull;
          if (group == null) return const SizedBox.shrink();

          final isAdmin = group.createdBy.isNotEmpty &&
              group.createdBy.toLowerCase() == myEmail;
          final canAdd = isAdmin || group.allowMembersToAdd;
          final friendsByEmail = {
            for (final f in widget.appState.myFriends) f.email.toLowerCase(): f,
          };

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${group.name} • ${group.memberIds.length} Members',
                          style: ArcadeStyle.pixel(
                            fontSize: 12.5,
                            color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightText,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (canAdd)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: ArcadeStyle.adaptiveCtaYellow(ctx),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          ),
                          onPressed: () => _openAddMembersDialog(ctx, group),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Add', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                    ],
                  ),
                  if (isAdmin) ...[
                    const SizedBox(height: 8),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Allow members to add people in this group',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : ArcadeStyle.daylightText,
                        ),
                      ),
                      value: group.allowMembersToAdd,
                      onChanged: (v) async {
                        await widget.appState.updateGroupAllowMembersToAdd(
                          groupId: group.id,
                          allow: v,
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: group.memberIds.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (ctx, i) {
                        final email = group.memberIds[i].toLowerCase();
                        final isMe = email == myEmail;
                        final friend = friendsByEmail[email];
                        final displayName = isMe
                            ? '${widget.appState.visitorName} (You)'
                            : (friend?.name ?? email.split('@').first);
                        final sub = isMe
                            ? widget.appState.visitorUsername
                            : (friend?.username ?? email);
                        final isMemberAdmin = group.createdBy.toLowerCase() == email;
                        final rawAvatar = isMe
                            ? widget.appState.visitorAvatarBase64
                            : friend?.avatarBase64;
                        MemoryImage? memberImg;
                        if (rawAvatar != null && rawAvatar.isNotEmpty) {
                          try {
                            memberImg = MemoryImage(base64Decode(rawAvatar));
                          } catch (_) {}
                        }
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: CircleAvatar(
                            radius: 19,
                            backgroundColor: isDark
                                ? ArcadeStyle.cyan.withValues(alpha: 0.2)
                                : ArcadeStyle.daylightText,
                            backgroundImage: memberImg,
                            child: memberImg == null
                                ? Text(
                                    displayName.isNotEmpty
                                        ? displayName[0].toUpperCase()
                                        : '?',
                                    style: TextStyle(
                                      color: isDark ? ArcadeStyle.cyan : Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  )
                                : null,
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  displayName,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              if (isMemberAdmin) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ArcadeStyle.adaptiveCtaYellow(ctx).withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Admin',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? ArcadeStyle.yellow : const Color(0xFFA16207),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            sub,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark ? Colors.white54 : ArcadeStyle.daylightTextSecondary,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!isMe && friend != null && friend.moodLabel.isNotEmpty)
                                GlowingMoodChip(
                                  iconKey: friend.moodIcon,
                                  label: friend.moodLabel,
                                  compact: true,
                                ),
                              if (isAdmin && !isMe) ...[
                                const SizedBox(width: 6),
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () async {
                                    await widget.appState.removeMemberFromFriendGroup(
                                      groupId: group.id,
                                      memberEmail: email,
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: Colors.redAccent.withValues(alpha: 0.55),
                                      ),
                                    ),
                                    child: const Text(
                                      'Remove',
                                      style: TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openAddMembersDialog(BuildContext context, FriendGroup group) async {
    final existing = group.memberIds.map((e) => e.toLowerCase()).toSet();
    final available = widget.appState.myFriends
        .where((f) => !existing.contains(f.email.toLowerCase()))
        .toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All your friends are already in this group!')),
      );
      return;
    }
    final searchCtrl = TextEditingController();
    final picked = <String>{};
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? available
              : available.where((f) {
                  return f.name.toLowerCase().contains(q) ||
                      f.username.toLowerCase().contains(q);
                }).toList();
          return AlertDialog(
            title: const Text('Add Friends to Group'),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setDlgState(() {}),
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      hintText: 'Search by name or @username',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView(
                      shrinkWrap: true,
                      children: filtered.map((f) {
                        final checked = picked.contains(f.email);
                        return CheckboxListTile(
                          dense: true,
                          value: checked,
                          title: Text(f.name),
                          subtitle: Text(f.username),
                          onChanged: (v) {
                            setDlgState(() {
                              if (v == true) {
                                picked.add(f.email);
                              } else {
                                picked.remove(f.email);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: picked.isEmpty
                    ? null
                    : () async {
                        await widget.appState.addMembersToFriendGroup(
                          groupId: group.id,
                          memberEmails: picked.toList(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                child: const Text('Add'),
              ),
            ],
          );
        },
      ),
    );
    searchCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final group = widget.appState.allChatThreads
            .where((g) => g.id == widget.groupId)
            .firstOrNull;
        final messages = group?.messages ?? const <ChatMessage>[];
        if (messages.length > _lastMessageCount) {
          _lastMessageCount = messages.length;
          _scrollToBottom();
        }
        final title = group?.name ?? widget.initialTitle;
        final resolvedFriend = widget.directFriend ??
            (group?.otherUserEmail != null
                ? widget.appState.myFriends
                    .where((f) =>
                        f.email.toLowerCase() ==
                        group!.otherUserEmail!.toLowerCase())
                    .firstOrNull
                : null);

        ImageProvider? headerAvatarImg;
        if (resolvedFriend?.avatarBase64 != null &&
            resolvedFriend!.avatarBase64!.isNotEmpty) {
          try {
            headerAvatarImg =
                MemoryImage(base64Decode(resolvedFriend.avatarBase64!));
          } catch (_) {}
        }

        return Container(
          height: MediaQuery.of(context).size.height * 0.88,
          decoration: BoxDecoration(
            color: isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
                child: Row(
                  children: [
                    if (widget.isDirect)
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: isDark
                            ? (resolvedFriend?.avatarColor ?? const Color(0xFFFF2E93))
                                .withValues(alpha: 0.2)
                            : ArcadeStyle.daylightText,
                        backgroundImage: headerAvatarImg,
                        child: headerAvatarImg == null
                            ? Text(
                                title.isNotEmpty ? title[0].toUpperCase() : '?',
                                style: TextStyle(
                                  color: isDark
                                      ? (resolvedFriend?.avatarColor ??
                                          const Color(0xFFFF2E93))
                                      : Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              )
                            : null,
                      )
                    else
                      GestureDetector(
                        onTap: () => _openGroupMembersSheet(context),
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: isDark
                              ? const Color(0xFF7C3AED).withValues(alpha: 0.2)
                              : ArcadeStyle.daylightText,
                          child: Icon(
                            Icons.groups_rounded,
                            color: isDark ? const Color(0xFF7C3AED) : Colors.white,
                          ),
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.isDirect
                            ? null
                            : () => _openGroupMembersSheet(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  title,
                                  style: ArcadeStyle.pixel(
                                    fontSize: 13.5,
                                    color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (widget.isDirect &&
                                    resolvedFriend != null &&
                                    resolvedFriend.moodLabel.isNotEmpty)
                                  GlowingMoodChip(
                                    iconKey: resolvedFriend.moodIcon,
                                    label: resolvedFriend.moodLabel,
                                    compact: true,
                                  ),
                              ],
                            ),
                            if (widget.isDirect &&
                                resolvedFriend != null &&
                                resolvedFriend.username.isNotEmpty)
                            Text(
                              resolvedFriend.username,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? ArcadeStyle.cyanLight
                                    : ArcadeStyle.daylightCyan,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (!widget.isDirect)
                              Text(
                                'Tap to view members',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? Colors.white54
                                      : ArcadeStyle.daylightTextSecondary,
                                ),
                              ),
                        ],
                      ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: messages.isEmpty
                    ? Center(
                        child: Text(
                          'No messages yet. Say hi or drop a location pin!',
                          style: TextStyle(
                            color: isDark ? Colors.white60 : ArcadeStyle.daylightTextSecondary,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                        itemCount: messages.length,
                        itemBuilder: (ctx, i) {
                          final m = messages[i];
                          final timeStr =
                              '${m.timestamp.hour.toString().padLeft(2, '0')}:${m.timestamp.minute.toString().padLeft(2, '0')}';

                          if (m.isLiveLocation || m.latitude != null) {
                            final liveActive = m.isCurrentlyLive;
                            final statusText = m.isLiveLocation
                                ? (liveActive
                                    ? (m.liveExpiresAt == null
                                        ? 'Live until stopped'
                                        : 'Live for ${m.liveDurationLabel ?? "active"}')
                                    : 'Live location ended')
                                : (m.sharedLocationLabel ?? 'Shared location');
                            final senderAvatar = m.isMe
                                ? widget.appState.visitorAvatarBase64
                                : widget.appState.myFriends
                                    .where((f) =>
                                        f.email.toLowerCase() ==
                                        m.senderEmail.toLowerCase())
                                    .firstOrNull
                                    ?.avatarBase64;

                            return Align(
                              alignment: m.isMe
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                width: MediaQuery.of(context).size.width * 0.74,
                                decoration: BoxDecoration(
                                  color: m.isMe
                                      ? const Color(0xFF144D37)
                                      : (isDark
                                          ? const Color(0xFF1F2C34)
                                          : const Color(0xFFE2E8F0)),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: m.isMe
                                        ? const Color(0xFF1F6F50)
                                        : Colors.white12,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (!m.isMe)
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                                        child: Text(
                                          m.senderName,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: isDark
                                                ? ArcadeStyle.cyanLight
                                                : const Color(0xFF7C3AED),
                                          ),
                                        ),
                                      ),
                                    InkWell(
                                      onTap: () => _openPinInMaps(m),
                                      child: SizedBox(
                                        height: 128,
                                        child: _StaticMapPreviewCard(
                                          latitude: m.latitude ?? 51.4416,
                                          longitude: m.longitude ?? 5.4697,
                                          avatarBase64: senderAvatar,
                                          initial: m.senderName.isNotEmpty
                                              ? m.senderName[0].toUpperCase()
                                              : '?',
                                          isLive: !m.isLiveLocation || liveActive,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            m.isLiveLocation
                                                ? (liveActive
                                                    ? Icons.sensors_rounded
                                                    : Icons.location_off_rounded)
                                                : Icons.location_on_rounded,
                                            size: 18,
                                            color: (!m.isLiveLocation || liveActive)
                                                ? const Color(0xFF22C55E)
                                                : Colors.white54,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              statusText,
                                              style: TextStyle(
                                                color: (!m.isLiveLocation || liveActive)
                                                    ? Colors.white
                                                    : Colors.white60,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            timeStr,
                                            style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (m.text.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                                        child: Text(
                                          m.text,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                    if (m.isLiveLocation && m.isMe && liveActive) ...[
                                      const Divider(height: 1, color: Colors.white12),
                                      InkWell(
                                        onTap: () => widget.appState
                                            .stopChatLiveLocation(
                                          groupId: widget.groupId,
                                          messageId: m.id,
                                        ),
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(vertical: 11),
                                          child: Center(
                                            child: Text(
                                              'Stop sharing',
                                              style: TextStyle(
                                                color: Color(0xFFFF6B6B),
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          }

                          return Align(
                            alignment: m.isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.76,
                              ),
                              decoration: BoxDecoration(
                                color: m.isMe
                                    ? const Color(0xFF7C3AED)
                                    : (isDark
                                        ? const Color(0xFF1E293B)
                                        : const Color(0xFFE2E8F0)),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (!m.isMe)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text(
                                        m.senderName,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: isDark
                                              ? ArcadeStyle.cyanLight
                                              : const Color(0xFF7C3AED),
                                        ),
                                      ),
                                    ),
                                  if (m.text.isNotEmpty)
                                    Text(
                                      m.text,
                                      style: TextStyle(
                                        color: m.isMe
                                            ? Colors.white
                                            : (isDark ? Colors.white : const Color(0xFF0F172A)),
                                        fontSize: 14,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  10,
                  8,
                  12,
                  MediaQuery.of(context).viewInsets.bottom + 14,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Share location',
                      onPressed: _sharingPin ? null : _openAttachmentSheet,
                      icon: _sharingPin
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add_rounded, size: 28),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendText(),
                        decoration: InputDecoration(
                          hintText: 'Message...',
                          isDense: true,
                          filled: true,
                          fillColor: isDark
                              ? const Color(0xFF1F2C34)
                              : const Color(0xFFF1F5F9),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _sending ? null : _sendText,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Color(0xFF7C3AED),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StaticMapPreviewCard extends StatelessWidget {
  const _StaticMapPreviewCard({
    required this.latitude,
    required this.longitude,
    required this.avatarBase64,
    required this.initial,
    required this.isLive,
  });

  final double latitude;
  final double longitude;
  final String? avatarBase64;
  final String initial;
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    ImageProvider? avatarImg;
    if (avatarBase64 != null && avatarBase64!.isNotEmpty) {
      try {
        avatarImg = MemoryImage(base64Decode(avatarBase64!));
      } catch (_) {}
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _DarkMapTilePainter(seed: (latitude * 1000 + longitude * 1000).round()),
        ),
        Center(
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isLive
                  ? const Color(0xFF22C55E).withValues(alpha: 0.25)
                  : Colors.white12,
            ),
            child: CircleAvatar(
              radius: 22,
              backgroundColor: const Color(0xFF7C3AED),
              backgroundImage: avatarImg,
              child: avatarImg == null
                  ? Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    )
                  : null,
            ),
          ),
        ),
        Positioned(
          right: 8,
          bottom: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}',
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ),
        ),
      ],
    );
  }
}

class _DarkMapTilePainter extends CustomPainter {
  const _DarkMapTilePainter({required this.seed});
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF26384C);
    canvas.drawRect(Offset.zero & size, bg);

    final park = Paint()..color = const Color(0xFF1B5E4B);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.06, size.height * 0.14, size.width * 0.26, size.height * 0.42),
        const Radius.circular(14),
      ),
      park,
    );

    final water = Paint()
      ..color = const Color(0xFF1D3E78)
      ..strokeWidth = 10
      ..style = PaintingStyle.stroke;
    final river = Path()
      ..moveTo(0, size.height * 0.78)
      ..quadraticBezierTo(size.width * 0.48, size.height * 0.56, size.width, size.height * 0.18);
    canvas.drawPath(river, water);

    final road = Paint()
      ..color = const Color(0xFF475C73)
      ..strokeWidth = 3.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, size.height * 0.34), Offset(size.width, size.height * 0.24), road);
    canvas.drawLine(Offset(size.width * 0.28, 0), Offset(size.width * 0.42, size.height), road);
    canvas.drawLine(Offset(size.width * 0.72, 0), Offset(size.width * 0.84, size.height), road);
    canvas.drawLine(Offset(0, size.height * 0.68), Offset(size.width, size.height * 0.62), road);
  }

  @override
  bool shouldRepaint(covariant _DarkMapTilePainter oldDelegate) =>
      oldDelegate.seed != seed;
}
