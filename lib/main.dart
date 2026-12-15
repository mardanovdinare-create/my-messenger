import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

void main() => runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark(), home: const LoginPage()));

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final n = TextEditingController(), r = TextEditingController(text: '7777');
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.bolt, size: 70, color: Colors.blueAccent),
          TextField(controller: n, decoration: const InputDecoration(labelText: 'Ваше имя')),
          TextField(controller: r, decoration: const InputDecoration(labelText: 'Код чата с другом')),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () {
              if (n.text.isNotEmpty && r.text.isNotEmpty) {
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ChatPage(user: n.text.trim(), room: r.text.trim())));
              }
            },
            child: const Text('Войти в чат'),
          ),
        ]),
      ),
    );
  }
}

class ChatPage extends StatefulWidget {
  final String user, room;
  const ChatPage({super.key, required this.user, required this.room});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final c = TextEditingController();
  final List<Map<String, dynamic>> msgs = [];
  late MqttServerClient client;
  final id = 'u_${Random().nextInt(99999)}';
  bool ok = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    final host = ['broker', 'hivemq', 'com'].join('.');
    client = MqttServerClient(host, id)..port = 1883..autoReconnect = true;
    client.connectionMessage = MqttConnectMessage().withClientIdentifier(id).startClean();
    try {
      await client.connect();
      if (client.connectionStatus?.state == MqttConnectionState.connected) {
        if (mounted) setState(() => ok = true);
        final topic = 'mardanov_app/room_${widget.room}';
        client.subscribe(topic, MqttQos.atMostOnce);
        client.updates!.listen((list) {
          final rec = list[0].payload as MqttPublishMessage;
          final d = jsonDecode(utf8.decode(rec.payload.message));
          if (d['id'] != id && mounted) setState(() => msgs.add({'u': d['u'], 't': d['t'], 'me': false}));
        });
      }
    } catch (_) {}
  }

  void _send([String? custom]) {
    final t = custom ?? c.text.trim();
    if (t.isEmpty) return;
    setState(() { msgs.add({'u': widget.user, 't': t, 'me': true}); if (custom == null) c.clear(); });
    if (ok) {
      final b = MqttClientPayloadBuilder()..addUTF8String(jsonEncode({'id': id, 'u': widget.user, 't': t}));
      client.publishMessage('mardanov_app/room_${widget.room}', MqttQos.atMostOnce, b.payload!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Чат #${widget.room} (${ok ? "В сети" : "..."})'),
        actions: [
          IconButton(icon: const Icon(Icons.sos, color: Colors.red), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CallPage(title: 'SOS 112', sos: true)))),
          IconButton(icon: const Icon(Icons.call, color: Colors.green), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CallPage(title: 'Звонок #${widget.room}')))),
        ],
      ),
      body: Column(children: [
        Expanded(child: ListView.builder(itemCount: msgs.length, itemBuilder: (_, i) {
          final m = msgs[i];
          return Align(alignment: m['me'] ? Alignment.centerRight : Alignment.centerLeft, child: Container(margin: const EdgeInsets.all(6), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: m['me'] ? Colors.blue : Colors.grey[800], borderRadius: BorderRadius.circular(12)), child: Text('${m['u']}: ${m['t']}')));
        })),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: ['😎', '🔥', '🚀', '❤️', '👍'].map((s) => TextButton(onPressed: () => _send(s), child: Text(s, style: const TextStyle(fontSize: 24)))).toList()),
        Row(children: [Expanded(child: TextField(controller: c, decoration: const InputDecoration(hintText: ' Сообщение...'))), IconButton(icon: const Icon(Icons.send), onPressed: _send)]),
      ]),
    );
  }
}

class CallPage extends StatelessWidget {
  final String title;
  final bool sos;
  const CallPage({super.key, required this.title, this.sos = false});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sos ? Colors.red[900] : Colors.black,
      body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(sos ? Icons.warning : Icons.phone_in_talk, size: 80, color: Colors.white),
        const SizedBox(height: 20),
        Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 40),
        FloatingActionButton(backgroundColor: Colors.red, onPressed: () => Navigator.pop(context), child: const Icon(Icons.call_end)),
      ])),
    );
  }
}
