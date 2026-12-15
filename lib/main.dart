import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

void main() {
  runApp(const MyMessengerApp());
}

class MyMessengerApp extends StatelessWidget {
  const MyMessengerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Мой Мессенджер',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E293B),
          elevation: 0,
        ),
      ),
      home: const RegistrationScreen(),
    );
  }
}

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _roomController = TextEditingController(text: '7777');

  void _enterMessenger() {
    final name = _nameController.text.trim();
    final room = _roomController.text.trim();
    if (name.isEmpty || room.isEmpty) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ChatsListScreen(currentUserName: name, secretRoomCode: room),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.bolt_rounded, size: 76, color: Colors.blueAccent),
              const SizedBox(height: 16),
              const Text(
                'Мгновенный вход',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Введите одинаковый секретный код с другом для общения',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Ваше имя',
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _roomController,
                decoration: InputDecoration(
                  labelText: 'Секретный код чата',
                  filled: true,
                  fillColor: const Color(0xFF1E293B),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _enterMessenger,
                child: const Text('Подключиться', style: TextStyle(fontSize: 16, color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatsListScreen extends StatelessWidget {
  final String currentUserName;
  final String secretRoomCode;
  const ChatsListScreen({super.key, required this.currentUserName, required this.secretRoomCode});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Мой Мессенджер', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            Text('$currentUserName • Канал #$secretRoomCode', style: const TextStyle(fontSize: 12, color: Colors.greenAccent)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.sos_rounded, color: Colors.redAccent, size: 28),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CallScreen(callerName: 'ЭКСТРЕННЫЙ ВЫЗОВ (112)', isEmergency: true)),
              );
            },
          ),
        ],
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.green,
              child: Icon(Icons.wifi_tethering, color: Colors.white),
            ),
            title: Text('Общий чат с другом (#$secretRoomCode)', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('Нажмите для мгновенной переписки'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LiveChatScreen(
                    currentUserName: currentUserName,
                    secretRoomCode: secretRoomCode,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class LiveChatScreen extends StatefulWidget {
  final String currentUserName;
  final String secretRoomCode;
  const LiveChatScreen({super.key, required this.currentUserName, required this.secretRoomCode});

  @override
  State<LiveChatScreen> createState() => _LiveChatScreenState();
}

class _LiveChatScreenState extends State<LiveChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  final List<String> _builtInStickers = ['😎', '🔥', '🚀', '👍', '🎉', '❤️', '😂', '🤖', '👋', '⚡'];

  late MqttServerClient _client;
  late String _clientId;
  late String _topic;
  bool _isConnected = false;
  bool _showStickers = false;

  @override
  void initState() {
    super.initState();
    _clientId = 'user_${Random().nextInt(999999)}';
    _topic = 'mardanov_messenger/room_${widget.secretRoomCode}';
    _connectToBroker();
  }

  Future<void> _connectToBroker() async {
    final host = ['broker', 'hivemq', 'com'].join('.');
    _client = MqttServerClient(host, _clientId);
    _client.port = 1883;
    _client.keepAlivePeriod = 30;
    _client.autoReconnect = true;
    _client.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(_clientId)
        .startClean();

    try {
      await _client.connect();
      if (_client.connectionStatus?.state == MqttConnectionState.connected) {
        if (mounted) setState(() => _isConnected = true);
        _client.subscribe(_topic, MqttQos.atMostOnce);

        _client.updates!.listen((List<MqttReceivedMessage<MqttMessage?>>? c) {
          final recMess = c![0].payload as MqttPublishMessage;
          final rawString = utf8.decode(recMess.payload.message);

          try {
            final data = jsonDecode(rawString);
            if (data['senderId'] != _clientId && mounted) {
              setState(() {
                _messages.add({
                  'sender': data['sender'] ?? 'Друг',
                  'text': data['text'] ?? '',
                  'isMe': false,
                  'isSticker': data['isSticker'] ?? false,
                });
              });
            }
          } catch (_) {}
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isConnected = false);
    }
  }

  void _sendMessage({String? customText, bool isSticker = false, Uint8List? imageBytes}) {
    final textToSend = customText ?? _controller.text.trim();
    if (textToSend.isEmpty && imageBytes == null) return;

    setState(() {
      _messages.add({
        'sender': widget.currentUserName,
        'text': textToSend,
        'isMe': true,
        'isSticker': isSticker,
        'imageBytes': imageBytes,
      });
      if (customText == null && imageBytes == null) {
        _controller.clear();
      }
    });

    if (_isConnected && imageBytes == null) {
      final payload = jsonEncode({
        'senderId': _clientId,
        'sender': widget.currentUserName,
        'text': textToSend,
        'isSticker': isSticker,
      });
      final builder = MqttClientPayloadBuilder();
      builder.addUTF8String(payload);
      _client.publishMessage(_topic, MqttQos.atMostOnce, builder.payload!);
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
            Text('Чат #${widget.secretRoomCode}', style: const TextStyle(fontSize: 17)),
            Text(
              _isConnected ? 'В сети • Мгновенная связь' : 'Подключение к сети...',
              style: TextStyle(fontSize: 12, color: _isConnected ? Colors.greenAccent : Colors.orangeAccent),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.call, color: Colors.greenAccent),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => CallScreen(callerName: 'Чат #${widget.secretRoomCode}')),
              );
            },
          ),
