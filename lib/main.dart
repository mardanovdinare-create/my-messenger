import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

void main() => runApp(const MyMessengerApp());

class MyMessengerApp extends StatelessWidget {
  const MyMessengerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Мой Мессенджер',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF1E293B), elevation: 0),
      ),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _room = TextEditingController(text: '7777');

  void _go() {
    if (_name.text.trim().isEmpty || _room.text.trim().isEmpty) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => ChatsScreen(user: _name.text.trim(), room: _room.text.trim())),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.bolt_rounded, size: 70, color: Colors.blueAccent),
            const SizedBox(height: 16),
            const Text('Мгновенный вход', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Ваше имя', filled: true, fillColor: Color(0xFF1E293B))),
            const SizedBox(height: 12),
            TextField(controller: _room, decoration: const InputDecoration(labelText: 'Код комнаты с другом', filled: true, fillColor: Color(0xFF1E293B))),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, padding: const EdgeInsets.all(16)),
              onPressed: _go,
              child: const Text('Войти', style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

class ChatsScreen extends StatelessWidget {
  final String user;
  final String room;
  const ChatsScreen({super.key, required this.user, required this.room});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('$user (#$room)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sos_rounded, color: Colors.redAccent),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CallScreen(name: 'SOS 112', sos: true))),
          ),
        ],
      ),
      body: ListTile(
        leading: const CircleAvatar(backgroundColor: Colors.green, child: Icon(Icons.wifi_tethering, color: Colors.white)),
        title: Text('Чат с другом (#$room)'),
        subtitle: const Text('Нажмите для мгновенной переписки'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoom(user: user, room: room))),
      ),
    );
  }
}

class ChatRoom extends StatefulWidget {
  final String user;
  final String room;
  const ChatRoom({super.key, required this.user, required this.room});
  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> {
  final _ctrl = TextEditingController();
  final List<Map<String, dynamic>> _msgs = [];
  final _stickers = ['😎', '🔥', '🚀', '👍', '❤️', '😂', '🤖', '👋'];
  late MqttServerClient _client;
  late String _id;
  late String _topic;
  bool _online = false;
  bool _showStickers = false;

  @override
  void initState() {
    super.initState();
    _id = 'u_${Random().nextInt(999999)}';
    _topic = 'mardanov_chat/r_${widget.room}';
    _initMqtt();
  }

  Future<void> _initMqtt() async {
    final host = ['broker', 'hivemq', 'com'].join('.');
    _client = MqttServerClient(host, _id)..port = 1883..keepAlivePeriod = 30..autoReconnect = true;
    _client.connectionMessage = MqttConnectMessage().withClientIdentifier(_id).startClean();
    try {
      await _client.connect();
      if (_client.connectionStatus?.state == MqttConnectionState.connected) {
        if (mounted) setState(() => _online = true);
        _client.subscribe(_topic, MqttQos.atMostOnce);
        _client.updates!.listen((c) {
          final rec = c[0].payload as MqttPublishMessage;
          try {
            final d = jsonDecode(utf8.decode(rec.payload.message));
            if (d['id'] != _id && mounted) {
              setState(() => _msgs.add({'sender': d['u'], 'text': d['t'], 'me': false, 'st': d['s'] ?? false}));
            }
          } catch (_) {}
        });
      }
    } catch (_) {}
  }

  void _send({String? custom, bool st = false, Uint8List? img}) {
    final t = custom ?? _ctrl.text.trim();
    if (t.isEmpty && img == null) return;
    setState(() {
      _msgs.add({'sender': widget.user, 'text': t, 'me': true, 'st': st, 'img': img});
      if (custom == null && img == null) _ctrl.clear();
    });
    if (_online && img == null) {
      final b = MqttClientPayloadBuilder()..addUTF8String(jsonEncode({'id': _id, 'u': widget.user, 't': t, 's': st}));
      _client.publishMessage(_topic, MqttQos.atMostOnce, b.payload!);
    }
  }

  @override
  void dispose() {
    _client.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Чат #${widget.room}', style: const TextStyle(fontSize: 16)),
            Text(_online ? 'В сети' : 'Подключение...', style: TextStyle(fontSize: 12, color: _online ? Colors.greenAccent : Colors.orange)),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.call, color: Colors.greenAccent), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CallScreen(name: 'Чат #${widget.room}')))),
          IconButton(icon: const Icon(Icons.videocam, color: Colors.blueAccent), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CallScreen(name: 'Чат #${widget.room}', video: true)))),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _msgs.length,
              itemBuilder: (_, i) {
                final m = _msgs[i];
                final me = m['me'] as bool;
                final st = m['st'] as bool? ?? false;
                final Uint8List? img = m['img'];
                return Align(
                  alignment: me ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: st || img != null ? const EdgeInsets.all(4) : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: st ? Colors.transparent : (me ? Colors.blueAccent : const Color(0xFF1E293B)), borderRadius: BorderRadius.circular(14)),
                    child: img != null ? Image.memory(img, width: 150) : Text(m['text'] ?? '', style: TextStyle(fontSize: st ? 42 : 16)),
                  ),
                );
              },
            ),
          ),
          if (_showStickers)
            SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _stickers.map((s) => IconButton(onPressed: () => _send(custom: s, st: true), icon: Text(s, style: const TextStyle(fontSize: 28)))).toList(),
              ),
            ),
          Container(
            color: const Color(0xFF1E293B),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(icon: const Icon(Icons.emoji_emotions, color: Colors.amber), onPressed: () => setState(() => _showStickers = !_showStickers)),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    contentInsertionConfiguration: ContentInsertionConfiguration(
                      allowedMimeTypes: const ['image/png', 'image/jpeg', 'image/gif', 'image/webp'],
                      onContentInserted: (c) { if (c.hasData && c.data != null) _send(img: c.data); },
                    ),
                    decoration: const InputDecoration(hintText: 'Сообщение...', border: InputBorder.none),
                  ),
                ),
                IconButton(icon: const Icon(Icons.send, color: Colors.blueAccent), onPressed: () => _send()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CallScreen extends StatefulWidget {
  final String name;
  final bool video;
  final bool sos;
  const CallScreen({super.key, required this.name, this.video = false, this.sos = false});
  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  bool mute = false;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.sos ? const Color(0xFF2B0909) : const Color(0xFF090D16),
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
              children: [
