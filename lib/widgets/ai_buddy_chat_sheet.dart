import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../theme/arcade_style.dart';
import '../theme/figma_assets.dart';
import 'festival_banner_image.dart';

class AiBuddyChatSheet extends StatefulWidget {
  const AiBuddyChatSheet({super.key, this.appState});

  final AppState? appState;

  static Future<void> show(BuildContext context, {AppState? appState}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ArcadeStyle.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: ArcadeStyle.cyan, width: 2),
      ),
      builder: (_) => AiBuddyChatSheet(appState: appState),
    );
  }

  @override
  State<AiBuddyChatSheet> createState() => _AiBuddyChatSheetState();
}

class _ChatMessageItem {
  final String text;
  final bool isUser;
  final DateTime time;

  const _ChatMessageItem({
    required this.text,
    required this.isUser,
    required this.time,
  });

  Map<String, dynamic> toJson() => {
        'text': text,
        'isUser': isUser,
        'time': time.toIso8601String(),
      };

  factory _ChatMessageItem.fromJson(Map<String, dynamic> json) =>
      _ChatMessageItem(
        text: json['text'] as String? ?? '',
        isUser: json['isUser'] == true,
        time: json['time'] != null
            ? (DateTime.tryParse(json['time'] as String) ?? DateTime.now())
            : DateTime.now(),
      );
}

class _AiBuddyChatSheetState extends State<AiBuddyChatSheet> {
  static final Map<String, List<_ChatMessageItem>> _historyByScope = {};
  static int _lastGreetingIndex = -1;

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = false;
  late List<_ChatMessageItem> _messages;
  late final List<String> _quickPrompts;
  late final String _role;
  late final String? _userName;
  late final String _scopeKey;

  String _pickFreshGreeting() {
    final name = (_userName ?? '').trim();
    final first = name.isNotEmpty ? name.split(' ').first : '';
    final List<String> pool;
    if (_role == 'organizer') {
      pool = [
        'Welcome back${first.isNotEmpty ? ", $first" : ""}! Need help with your festival listing or gate check-in?',
        'Hey${first.isNotEmpty ? " $first" : ""}! Ready to plan your next event? Ask me anything.',
        'Hi${first.isNotEmpty ? " $first" : ""}! Want to check SDG requirements, schedules, or organizer tips?',
        'Good to see you${first.isNotEmpty ? ", $first" : ""}! How can I help with your event today?',
      ];
    } else if (_role == 'visitor') {
      pool = [
        'Hey${first.isNotEmpty ? " $first" : ""}! Which festival are you checking out today?',
        'Hi${first.isNotEmpty ? " $first" : ""}! Ask me about upcoming festival dates, prices, or transport.',
        'Ready for your next festival${first.isNotEmpty ? ", $first" : ""}? How can I help?',
        'Hello${first.isNotEmpty ? " $first" : ""}! Looking for lineups, eco perks, or ticket info?',
        'What\'s up${first.isNotEmpty ? ", $first" : ""}! Ask me anything about verified festivals.',
      ];
    } else {
      pool = [
        'Hi! Looking for upcoming festivals in the Netherlands? Ask away!',
        'Hey there! Ask me about verified festival dates, prices, or locations.',
        'Welcome to Festival Buddy! How can I help you plan your festival day?',
        'Hello! Curious about RockFest, ArtFest, FoodFest, or new events?',
      ];
    }
    final rnd = Random();
    int idx = rnd.nextInt(pool.length);
    if (idx == _lastGreetingIndex && pool.length > 1) {
      idx = (idx + 1) % pool.length;
    }
    _lastGreetingIndex = idx;
    return pool[idx];
  }

  Future<void> _loadPersistedHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('ai_buddy_history_$_scopeKey');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List && decoded.isNotEmpty) {
          final loaded = decoded
              .whereType<Map<String, dynamic>>()
              .map(_ChatMessageItem.fromJson)
              .toList();
          if (loaded.isNotEmpty && mounted) {
            _historyByScope[_scopeKey] = loaded;
            setState(() => _messages = loaded);
            _scrollToBottom();
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _savePersistedHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = _messages.length > 60
          ? _messages.sublist(_messages.length - 60)
          : _messages;
      await prefs.setString(
        'ai_buddy_history_$_scopeKey',
        jsonEncode(trimmed.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _startNewChat() async {
    final fresh = [
      _ChatMessageItem(
        text: _pickFreshGreeting(),
        isUser: false,
        time: DateTime.now(),
      ),
    ];
    _historyByScope[_scopeKey] = fresh;
    setState(() => _messages = fresh);
    await _savePersistedHistory();
  }

  @override
  void initState() {
    super.initState();
    final state = widget.appState;
    if (state != null && state.isOrganizerAuthenticated) {
      _role = 'organizer';
      _userName = state.organizerName;
      _scopeKey = 'org_${state.organizerEmail.toLowerCase()}';
      _quickPrompts = const [
        "📋 Event approval steps?",
        "🌱 SDG sustainability checklist",
        "🎟️ Gate ticket scanner tips",
        "🎪 Promoting my festival",
        "💧 Tap water & quiet zones",
      ];
    } else if (state != null && state.isVisitorAuthenticated) {
      _role = 'visitor';
      _userName = state.visitorName;
      _scopeKey = 'vis_${(state.currentUserEmail ?? state.visitorEmail).toLowerCase()}';
      _quickPrompts = const [
        "💧 Free water refills?",
        "🎸 When is RockFest?",
        "🎨 When is ArtFest?",
        "🍔 When is FoodFest?",
        "🚌 Shuttle & transit info",
        "♻️ Reusable cup system?",
      ];
    } else {
      _role = 'guest';
      _userName = 'Guest';
      _scopeKey = 'guest';
      _quickPrompts = const [
        "🎸 Upcoming festivals?",
        "🎟️ How to buy a ticket?",
        "✨ Are there free festivals?",
        "🌱 What is SDG green badge?",
        "🎪 How to register as organizer?",
      ];
    }

    final existing = _historyByScope[_scopeKey];
    if (existing != null && existing.isNotEmpty) {
      _messages = existing;
      _scrollToBottom();
    } else {
      _messages = [
        _ChatMessageItem(
          text: _pickFreshGreeting(),
          isUser: false,
          time: DateTime.now(),
        ),
      ];
      _historyByScope[_scopeKey] = _messages;
      _loadPersistedHistory();
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _isLoading) return;

    _textController.clear();
    setState(() {
      _messages.add(_ChatMessageItem(
        text: clean,
        isUser: true,
        time: DateTime.now(),
      ));
      _isLoading = true;
    });
    _scrollToBottom();
    _savePersistedHistory();

    Position? pos;
    try {
      if (await Geolocator.isLocationServiceEnabled()) {
        final perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.whileInUse ||
            perm == LocationPermission.always) {
          pos = await Geolocator.getLastKnownPosition() ??
              await Geolocator.getCurrentPosition(
                locationSettings: const LocationSettings(
                  accuracy: LocationAccuracy.low,
                  timeLimit: Duration(seconds: 3),
                ),
              );
        }
      }
    } catch (_) {}

    final priorMessages = _messages.take(_messages.length - 1).toList();
    // Exclude the initial canned Bot greeting so it never biases festival/weather detection
    if (priorMessages.isNotEmpty && !priorMessages.first.isUser) {
      priorMessages.removeAt(0);
    }

    final reply = await ApiService.sendChatMessage(
      clean,
      userRole: _role,
      userName: _userName,
      userLat: pos?.latitude,
      userLng: pos?.longitude,
      conversationHistory: priorMessages
          .map((item) => {
                'role': item.isUser ? 'User' : 'Bot',
                'text': item.text,
              })
          .toList(),
    );

    if (mounted) {
      setState(() {
        _isLoading = false;
        _messages.add(_ChatMessageItem(
          text: reply,
          isUser: false,
          time: DateTime.now(),
        ));
      });
      _savePersistedHistory();
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Container(
      height: screenHeight * 0.85,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: ArcadeStyle.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Drag handle & Header
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: ArcadeStyle.cyan.withValues(alpha: 0.15),
                    border: Border.all(color: ArcadeStyle.cyan, width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: buildFestivalBannerImage(
                    FigmaAssets.buddyLogoDataUri,
                    fit: BoxFit.contain,
                    fallbackWidget: const Icon(
                      Icons.smart_toy,
                      color: ArcadeStyle.cyan,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FESTIVAL BUDDY AI',
                        style: ArcadeStyle.pixel(
                          color: ArcadeStyle.yellow,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Colors.greenAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'GEMINI 3.5 FLASH ONLINE',
                            style: ArcadeStyle.body(
                              color: Colors.white54,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'New Chat',
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
                  onPressed: _isLoading ? null : _startNewChat,
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),

          // Quick Prompt Pills
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              itemCount: _quickPrompts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final prompt = _quickPrompts[i];
                return InkWell(
                  onTap: () => _sendMessage(prompt),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131024),
                      border: Border.all(
                        color: ArcadeStyle.cyan.withValues(alpha: 0.5),
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      prompt,
                      style: ArcadeStyle.body(
                        color: Colors.white,
                        fontSize: 11,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(color: Colors.white12, height: 1),

          // Chat Messages
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (ctx, idx) {
                final msg = _messages[idx];
                return _buildMessageBubble(msg);
              },
            ),
          ),

          // Thinking Indicator
          if (_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: ArcadeStyle.cyan,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'AI IS THINKING...',
                    style: ArcadeStyle.pixel(
                      color: ArcadeStyle.cyan,
                      fontSize: 8,
                    ),
                  ),
                ],
              ),
            ),

          // Bottom Input Bar
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: const BoxDecoration(
              color: Color(0xFF0D0A1E),
              border: Border(top: BorderSide(color: Colors.white12, width: 1)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF131024),
                      border: Border.all(
                        color: ArcadeStyle.magenta.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: _textController,
                      style: ArcadeStyle.body(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        hintText: 'ASK BUDDY ANYTHING...',
                        hintStyle: ArcadeStyle.body(
                          color: Colors.white38,
                          fontSize: 12,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _sendMessage(_textController.text),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ArcadeStyle.cyan,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: ArcadeStyle.cyan.withValues(alpha: 0.4),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CustomPaint(
                        painter: const RetroSendPaperPlanePainter(color: Colors.black),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(_ChatMessageItem msg) {
    final isUser = msg.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isUser
              ? ArcadeStyle.magenta.withValues(alpha: 0.25)
              : const Color(0xFF131024),
          border: Border.all(
            color: isUser
                ? ArcadeStyle.magentaHot
                : ArcadeStyle.cyan.withValues(alpha: 0.8),
            width: 1.5,
          ),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(isUser ? 12 : 2),
            bottomRight: Radius.circular(isUser ? 2 : 12),
          ),
          boxShadow: [
            BoxShadow(
              color: (isUser ? ArcadeStyle.magentaHot : ArcadeStyle.cyan)
                  .withValues(alpha: 0.15),
              blurRadius: 6,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isUser ? Icons.person_rounded : Icons.smart_toy_rounded,
                  color: isUser ? ArcadeStyle.magentaHot : ArcadeStyle.cyan,
                  size: 13,
                ),
                const SizedBox(width: 5),
                Text(
                  isUser ? 'YOU' : 'BUDDY AI',
                  style: ArcadeStyle.pixel(
                    color: isUser ? ArcadeStyle.magentaHot : ArcadeStyle.cyan,
                    fontSize: 7.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              msg.text,
              style: ArcadeStyle.body(
                color: Colors.white,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom vector painter for the AI chat send icon (paper airplane).
/// Bypasses font tree-shaking completely so it is guaranteed visible across all builds.
class RetroSendPaperPlanePainter extends CustomPainter {
  final Color color;
  const RetroSendPaperPlanePainter({this.color = Colors.black});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final path = Path();
    path.moveTo(size.width * 0.12, size.height * 0.12);
    path.lineTo(size.width * 0.95, size.height * 0.50);
    path.lineTo(size.width * 0.12, size.height * 0.88);
    path.lineTo(size.width * 0.36, size.height * 0.50);
    path.close();

    canvas.drawPath(path, paint);

    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawLine(
      Offset(size.width * 0.36, size.height * 0.50),
      Offset(size.width * 0.95, size.height * 0.50),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
