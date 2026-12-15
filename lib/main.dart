import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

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
          if (d['id'] == id || !mounted) return;
          if (d['type'] == 'msg') {
            setState(() => msgs.add({'u': d['u'], 't': d['t'], 'me': false, 'img': d['img'] != null ? base64Decode(d['img']) : null}));
          } else if (d['type'] == 'ring') {
            Navigator.push(context, MaterialPageRoute(builder: (_) => LiveCallPage(client: client, room: widget.room, myId: id, callerName: d['u'], isCaller: false)));
          }
        });
      }
    } catch (_) {}
  }

  void _send({String? custom, Uint8List? imgBytes}) {
    final t = custom ?? c.text.trim();
    if (t.isEmpty && imgBytes == null) return;
    setState(() { msgs.add({'u': widget.user, 't': t, 'me': true, 'img': imgBytes}); if (custom == null && imgBytes == null) c.clear(); });
    if (ok) {
      final map = {'type': 'msg', 'id': id, 'u': widget.user, 't': t};
      if (imgBytes != null && imgBytes.length < 180000) map['img'] = base64Encode(imgBytes);
      final b = MqttClientPayloadBuilder()..addUTF8String(jsonEncode(map));
      client.publishMessage('mardanov_app/room_${widget.room}', MqttQos.atMostOnce, b.payload!);
    }
  }

  void _startCall() {
    if (!ok) return;
    final b = MqttClientPayloadBuilder()..addUTF8String(jsonEncode({'type': 'ring', 'id': id, 'u': widget.user}));
    client.publishMessage('mardanov_app/room_${widget.room}', MqttQos.atMostOnce, b.payload!);
    Navigator.push(context, MaterialPageRoute(builder: (_) => LiveCallPage(client: client, room: widget.room, myId: id, callerName: 'Чат #${widget.room}', isCaller: true)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('#${widget.room} (${ok ? "В сети" : "..."})'),
        actions: [
          IconButton(icon: const Icon(Icons.sos, color: Colors.red), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SosPage()))),
          IconButton(icon: const Icon(Icons.call, color: Colors.green), onPressed: _startCall),
        ],
      ),
      body: Column(children: [
        Expanded(child: ListView.builder(itemCount: msgs.length, itemBuilder: (_, i) {
          final m = msgs[i];
          final Uint8List? img = m['img'];
          return Align(
            alignment: m['me'] ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.all(6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: m['me'] ? Colors.blue : Colors.grey[800], borderRadius: BorderRadius.circular(12)),
              child: img != null ? Image.memory(img, width: 150) : Text('${m['u']}: ${m['t']}'),
            ),
          );
        })),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: ['😎', '🔥', '🚀', '❤️', '👍'].map((s) => TextButton(onPressed: () => _send(custom: s), child: Text(s, style: const TextStyle(fontSize: 24)))).toList()),
        Row(children: [
          Expanded(
            child: TextField(
              controller: c,
              contentInsertionConfiguration: ContentInsertionConfiguration(
                allowedMimeTypes: const ['image/png', 'image/jpeg', 'image/gif', 'image/webp'],
                onContentInserted: (content) { if (content.hasData && content.data != null) _send(imgBytes: content.data); },
              ),
              decoration: const InputDecoration(hintText: ' Сообщение или стикер...'),
            ),
          ),
          IconButton(icon: const Icon(Icons.send), onPressed: () => _send()),
        ]),
      ]),
    );
  }
}

class LiveCallPage extends StatefulWidget {
  final MqttServerClient client;
  final String room, myId, callerName;
  final bool isCaller;
  const LiveCallPage({super.key, required this.client, required this.room, required this.myId, required this.callerName, required this.isCaller});
  @override
  State<LiveCallPage> createState() => _LiveCallPageState();
}

class _LiveCallPageState extends State<LiveCallPage> {
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  String status = 'Соединение...';
  bool mute = false;

  @override
  void initState() {
    super.initState();
    _initCall();
  }

  void _sendSig(Map<String, dynamic> data) {
    data['id'] = widget.myId;
    final b = MqttClientPayloadBuilder()..addUTF8String(jsonEncode(data));
    widget.client.publishMessage('mardanov_app/sig_${widget.room}', MqttQos.atMostOnce, b.payload!);
  }

  Future<void> _initCall() async {
    final stun = ['stun', 'l', 'google', 'com:19302'].join('.');
    _pc = await createPeerConnection({'iceServers': [{'urls': 'stun:$stun'}]});
    _localStream = await navigator.mediaDevices.getUserMedia({'audio': true, 'video': false});
    _localStream!.getTracks().forEach((t) => _pc!.addTrack(t, _localStream!));

    _pc!.onIceCandidate = (c) {
      if (c.candidate != null) _sendSig({'type': 'ice', 'c': c.toMap()});
    };
    _pc!.onConnectionState = (s) {
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected && mounted) setState(() => status = 'Идёт разговор (Живой звук)');
    };

    final sigTopic = 'mardanov_app/sig_${widget.room}';
    widget.client.subscribe(sigTopic, MqttQos.atMostOnce);
    widget.client.updates!.listen((list) async {
      final rec = list[0].payload as MqttPublishMessage;
      final d = jsonDecode(utf8.decode(rec.payload.message));
      if (d['id'] == widget.myId) return;
      if (d['type'] == 'offer') {
        await _pc!.setRemoteDescription(RTCSessionDescription(d['sdp'], 'offer'));
        final ans = await _pc!.createAnswer();
        await _pc!.setLocalDescription(ans);
        _sendSig({'type': 'answer', 'sdp': ans.sdp});
      } else if (d['type'] == 'answer') {
        await _pc!.setRemoteDescription(RTCSessionDescription(d['sdp'], 'answer'));
      } else if (d['type'] == 'ice') {
        await _pc!.addCandidate(RTCIceCandidate(d['c']['candidate'], d['c']['sdpMid'], d['c']['sdpMLineIndex']));
      } else if (d['type'] == 'bye' && mounted) {
        Navigator.pop(context);
      }
    });

    if (widget.isCaller) {
      await Future.delayed(const Duration(seconds: 2));
      final offer = await _pc!.createOffer();
      await _pc!.setLocalDescription(offer);
      _sendSig({'type': 'offer', 'sdp': offer.sdp});
    }
  }

  @override
  void dispose() {
    _sendSig({'type': 'bye'});
    _localStream?.dispose();
    _pc?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.phone_in_talk, size: 80, color: Colors.greenAccent),
        const SizedBox(height: 16),
        Text(widget.callerName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(status, style: const TextStyle(color: Colors.greenAccent)),
        const SizedBox(height: 40),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          FloatingActionButton(heroTag: 'm', onPressed: () {
            setState(() => mute = !mute);
