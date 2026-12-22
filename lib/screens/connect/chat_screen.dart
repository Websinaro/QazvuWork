import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/connection.dart';
import '../../services/call_service.dart';
import '../../services/connect_service.dart';
import '../../services/realtime_service.dart';
import '../../theme/background_linear_gradient.dart';
import '../home/home_ui.dart';
import '../profile/profile_ui.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.connection});

  final Connection connection;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final List<ChatMessage> _messages = []; // oldest first; kept in memory only
  StreamSubscription<Map<String, dynamic>>? _sub;
  bool _loading = true;
  bool _failed = false;

  String get _booking => widget.connection.bookingId;

  @override
  void initState() {
    super.initState();
    RealtimeService.openChat = _booking;
    // Not during build: the Connect page listens to this value.
    WidgetsBinding.instance
        .addPostFrameCallback((_) => RealtimeService.markRead(_booking));
    _sub = RealtimeService.events.listen(_onEvent);
    _load();
  }

  @override
  void dispose() {
    RealtimeService.openChat = null;
    _sub?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final history = await ConnectService.messages(_booking);
      if (!mounted) return;
      setState(() {
        final ids = history.map((m) => m.id).toSet();
        final clientIds = history.map((m) => m.clientId).whereType<String>().toSet();
        // Keep unsent messages and any that arrived while loading.
        final extra = _messages
            .where((m) => m.pending
                ? !clientIds.contains(m.clientId)
                : !ids.contains(m.id))
            .toList();
        _messages
          ..clear()
          ..addAll(history)
          ..addAll(extra);
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  void _onEvent(Map<String, dynamic> j) {
    if (!mounted) return;
    if (j['type'] == 'ready') {
      _load(); // fetch anything missed while disconnected
    } else if (j['type'] == 'message' && j['bookingId'] == _booking) {
      final m = ChatMessage.fromJson(j['message'] as Map<String, dynamic>);
      setState(() {
        final i = _messages.indexWhere((x) =>
            x.id == m.id || (x.pending && m.mine && x.clientId == m.clientId));
        if (i < 0) {
          _messages.add(m);
        } else {
          _messages[i] = m;
        }
      });
    } else if (j['type'] == 'error' && j['clientId'] != null) {
      final i = _messages
          .indexWhere((x) => x.pending && x.clientId == j['clientId']);
      if (i < 0) return;
      setState(() => _messages[i].failed = true);
      toast(context, '${j['message']}');
    }
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final m = ChatMessage(
        id: '', mine: true, text: text, clientId: ConnectService.newId());
    setState(() => _messages.add(m));
    _input.clear();
    _transmit(m);
  }

  void _transmit(ChatMessage m) {
    setState(() => m.failed = false);
    final sent = RealtimeService.send({
      'type': 'chat',
      'bookingId': _booking,
      'clientId': m.clientId,
      'text': m.text,
    });
    if (!sent) {
      setState(() => m.failed = true);
      return;
    }
    // No confirmation: offer a retry. The server ignores duplicates.
    Timer(const Duration(seconds: 8), () {
      if (mounted && _messages.contains(m)) setState(() => m.failed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.connection.name;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFD6E9FF),
        foregroundColor: HomeColors.navy,
        title: ValueListenableBuilder<bool>(
          valueListenable: RealtimeService.connected,
          builder: (context, online, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              Text(online ? widget.connection.service : 'Connecting…',
                  style:
                      const TextStyle(fontSize: 12.5, color: HomeColors.muted)),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Voice call',
            icon: const Icon(Icons.call_rounded),
            onPressed: () {
              if (!CallService.call(_booking, name)) {
                toast(context, 'Cannot call right now. Please try again.');
              }
            },
          ),
        ],
      ),
      body: PastelBackground(
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(child: _list()),
              _composer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed && _messages.isEmpty) {
      return Center(
        child: TextButton.icon(
          onPressed: () {
            setState(() => _loading = true);
            _load();
          },
          icon: const Icon(Icons.refresh_rounded),
          label: const Text("Couldn't load. Tap to retry."),
        ),
      );
    }
    if (_messages.isEmpty) {
      return const Center(
          child: Text('No messages yet',
              style: TextStyle(color: HomeColors.muted)));
    }
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(14),
      itemCount: _messages.length,
      itemBuilder: (context, i) => _bubble(_messages[_messages.length - 1 - i]),
    );
  }

  Widget _bubble(ChatMessage m) {
    final time = m.at == null
        ? ''
        : TimeOfDay.fromDateTime(m.at!).format(context);
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: m.pending && m.failed ? () => _transmit(m) : null,
        child: Container(
          constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.76),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: m.mine ? HomeColors.blue : Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(m.text,
                  style: TextStyle(
                      color: m.mine ? Colors.white : HomeColors.navy,
                      fontSize: 15.5)),
              const SizedBox(height: 2),
              Text(
                !m.pending
                    ? time
                    : (m.failed ? 'Not sent. Tap to retry' : 'Sending…'),
                style: TextStyle(
                    color: m.mine ? Colors.white70 : HomeColors.muted,
                    fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _composer() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Message',
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(26),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Send',
              style: IconButton.styleFrom(backgroundColor: HomeColors.blue),
              onPressed: _send,
              icon: const Icon(Icons.send_rounded, color: Colors.white),
            ),
          ],
        ),
      );
}
