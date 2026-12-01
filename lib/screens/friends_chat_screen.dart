import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/festival_models.dart';
import '../services/app_state.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';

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
    _openChatRoom(dm);
  }

  void _openChatRoom(FriendGroup group) {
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
    final selectedEmails = <String>{};

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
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
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView(
                    shrinkWrap: true,
                    children: friends.map((f) {
                      final checked = selectedEmails.contains(f.email);
                      return CheckboxListTile(
                        dense: true,
                        value: checked,
                        title: Text(f.name),
                        subtitle: Text(f.username),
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
        ),
      ),
    );
    nameCtrl.dispose();
  }

  Widget _buildLocationSharingCard(bool isDark) {
    final appState = widget.appState;
    final sharing = appState.isSharingLocationWithFriends;
    final selectedDur = appState.locationShareDurationMinutes;
    final expiresAt = appState.locationShareExpiresAt;

    String statusLine;
    if (!sharing) {
      statusLine = 'Hidden from friends';
    } else if (expiresAt == null) {
      statusLine = 'Live GPS active • Until stopped';
    } else {
      final mins = expiresAt.difference(DateTime.now()).inMinutes.clamp(0, 999);
      statusLine = 'Live GPS active • ~$mins min left';
    }

    return PixelCard(
      strokeColor: sharing ? ArcadeStyle.green : (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan),
      strokeWidth: 1.8,
      fillColor: Colors.transparent,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                sharing ? Icons.location_on_rounded : Icons.location_off_rounded,
                color: sharing ? ArcadeStyle.green : Colors.grey,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Share My Location',
                      style: ArcadeStyle.pixel(
                        fontSize: 11,
                        color: isDark ? Colors.white : ArcadeStyle.daylightText,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      statusLine,
                      style: TextStyle(
                        fontSize: 11,
                        color: sharing
                            ? ArcadeStyle.green
                            : (isDark ? Colors.white60 : ArcadeStyle.daylightTextSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: sharing,
                activeThumbColor: ArcadeStyle.green,
                onChanged: (val) => appState.setLocationSharingWithFriends(val),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final opt in const [
                (label: '15 min', mins: 15),
                (label: '30 min', mins: 30),
                (label: '1 hour', mins: 60),
                (label: 'Until stopped', mins: null),
              ])
                ChoiceChip(
                  label: Text(opt.label, style: const TextStyle(fontSize: 11)),
                  selected: selectedDur == opt.mins,
                  onSelected: (_) {
                    appState.setLocationSharingWithFriends(
                      true,
                      durationMinutes: opt.mins,
                      updateDuration: true,
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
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
    return CircleAvatar(
      radius: 22,
      backgroundColor: friend.avatarColor.withValues(alpha: 0.2),
      child: Text(
        friend.name.isNotEmpty ? friend.name[0].toUpperCase() : '?',
        style: TextStyle(
          color: friend.avatarColor,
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
              const SizedBox(height: 12),

              // Opt-in Timed Live Location Sharing
              _buildLocationSharingCard(isDark),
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
                  ...friends.map(
                    (friend) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PixelCard(
                        strokeColor: friend.isLocationLive
                            ? ArcadeStyle.green
                            : ArcadeStyle.magenta,
                        strokeWidth: 1.8,
                        fillColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        onTap: () => _openDirectChat(friend),
                        child: Row(
                          children: [
                            _buildAvatar(friend),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    friend.name,
                                    style: ArcadeStyle.pixel(
                                      fontSize: 12,
                                      color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    friend.username,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? ArcadeStyle.cyanLight
                                          : ArcadeStyle.daylightCyan,
                                    ),
                                  ),
                                  if (friend.isLocationLive)
                                    const Text(
                                      '📍 Sharing live GPS on map',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: ArcadeStyle.green,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Chat',
                              icon: Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                              ),
                              onPressed: () => _openDirectChat(friend),
                            ),
                            IconButton(
                              tooltip: 'Unfriend',
                              icon: const Icon(
                                Icons.person_remove_outlined,
                                color: Colors.redAccent,
                                size: 20,
                              ),
                              onPressed: () => _confirmUnfriend(friend),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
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
                  ...groups.map(
                    (group) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PixelCard(
                        strokeColor: ArcadeStyle.cyan,
                        strokeWidth: 1.8,
                        fillColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        onTap: () => _openChatRoom(group),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: const Color(0xFF7C3AED).withValues(alpha: 0.2),
                              child: const Icon(Icons.groups_rounded, color: Color(0xFF7C3AED)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    group.name,
                                    style: ArcadeStyle.pixel(
                                      fontSize: 12,
                                      color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    group.lastMessageText?.isNotEmpty == true
                                        ? group.lastMessageText!
                                        : '${group.memberIds.length} members',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? Colors.white70
                                          : ArcadeStyle.daylightTextSecondary,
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
                                size: 20,
                              ),
                              onPressed: () => _confirmLeaveGroup(group),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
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
  });

  final AppState appState;
  final String groupId;
  final String initialTitle;
  final bool isDirect;

  @override
  State<_ChatRoomSheet> createState() => _ChatRoomSheetState();
}

class _ChatRoomSheetState extends State<_ChatRoomSheet> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _pollTimer;
  bool _sending = false;
  bool _sharingPin = false;

  @override
  void initState() {
    super.initState();
    widget.appState.refreshGroupMessages(widget.groupId);
    _pollTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      if (mounted) {
        widget.appState.refreshGroupMessages(widget.groupId);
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

  Future<void> _shareLocationPin() async {
    if (_sharingPin) return;
    setState(() => _sharingPin = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm != LocationPermission.whileInUse &&
          perm != LocationPermission.always) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission is required to drop a pin.')),
          );
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      await widget.appState.sendGroupMessage(
        groupId: widget.groupId,
        text: 'Shared my live location pin',
        sharedLocationLabel:
            '📍 Live Pin (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})',
        latitude: pos.latitude,
        longitude: pos.longitude,
      );
      _scrollToBottom();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not get GPS location right now.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharingPin = false);
    }
  }

  Future<void> _openPinInMaps(ChatMessage msg) async {
    if (msg.latitude == null || msg.longitude == null) return;
    final appleUrl = Uri.parse(
      'https://maps.apple.com/?ll=${msg.latitude},${msg.longitude}&q=${Uri.encodeComponent(msg.senderName)}',
    );
    final googleUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${msg.latitude},${msg.longitude}',
    );
    if (await canLaunchUrl(appleUrl)) {
      await launchUrl(appleUrl, mode: LaunchMode.externalApplication);
    } else if (await canLaunchUrl(googleUrl)) {
      await launchUrl(googleUrl, mode: LaunchMode.externalApplication);
    }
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
        final title = group?.name ?? widget.initialTitle;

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
                    Icon(
                      widget.isDirect ? Icons.person_rounded : Icons.groups_rounded,
                      color: const Color(0xFFFF2E93),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: ArcadeStyle.pixel(
                          fontSize: 13,
                          color: isDark ? Colors.white : ArcadeStyle.daylightText,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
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
                        padding: const EdgeInsets.all(14),
                        itemCount: messages.length,
                        itemBuilder: (ctx, i) {
                          final m = messages[i];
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
                                  if (m.sharedLocationLabel != null) ...[
                                    const SizedBox(height: 6),
                                    InkWell(
                                      onTap: () => _openPinInMaps(m),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black26,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.location_on_rounded,
                                              size: 16,
                                              color: ArcadeStyle.yellow,
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                m.sharedLocationLabel!,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (m.latitude != null) ...[
                                              const SizedBox(width: 4),
                                              const Icon(
                                                Icons.open_in_new_rounded,
                                                size: 13,
                                                color: Colors.white70,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  12,
                  8,
                  12,
                  MediaQuery.of(context).viewInsets.bottom + 14,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Share Location Pin',
                      onPressed: _sharingPin ? null : _shareLocationPin,
                      icon: _sharingPin
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              Icons.add_location_alt_rounded,
                              color: Color(0xFFFF2E93),
                            ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendText(),
                        decoration: InputDecoration(
                          hintText: 'Message...',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: _sending ? null : _sendText,
                      icon: const Icon(Icons.send_rounded, color: Color(0xFF7C3AED)),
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
