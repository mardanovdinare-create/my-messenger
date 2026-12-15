import 'package:flutter/material.dart';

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
      home: const ChatsListScreen(),
    );
  }
}

class ChatsListScreen extends StatelessWidget {
  const ChatsListScreen({super.key});

  final List<Map<String, String>> chats = const [
    {'name': 'Алексей', 'lastMsg': 'Привет! Проверяем связь?', 'time': '21:20'},
    {'name': 'Команда проекта', 'lastMsg': 'Созвон через 5 минут', 'time': '19:45'},
    {'name': 'Избранное', 'lastMsg': 'Мои заметки и идеи', 'time': 'Вчера'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мой Мессенджер', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.videocam_rounded, color: Colors.blueAccent),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CallScreen(callerName: 'Быстрый созвон')),
              );
            },
          ),
        ],
      ),
      body: ListView.separated(
        itemCount: chats.length,
        separatorBuilder: (_, __) => const Divider(color: Colors.white12, height: 1),
        itemBuilder: (context, index) {
          final chat = chats[index];
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.blueAccent,
              child: Text(chat['name']![0], style: const TextStyle(color: Colors.white)),
            ),
            title: Text(chat['name']!, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(chat['lastMsg']!, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Text(chat['time']!, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ChatScreen(userName: chat['name']!)),
              );
            },
          );
        },
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final String userName;
  const ChatScreen({super.key, required this.userName});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, dynamic>> _messages = [
    {'text': 'Привет! Как слышно?', 'isMe': false},
    {'text': 'Отлично! Тестируем наше новое приложение.', 'isMe': true},
  ];

  void _sendMessage() {
    if (_controller.text.trim().isEmpty) return;
    setState(() {
      _messages.add({'text': _controller.text.trim(), 'isMe': true});
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.userName),
        actions: [
          IconButton(
            icon: const Icon(Icons.call, color: Colors.greenAccent),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => CallScreen(callerName: widget.userName)),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.videocam, color: Colors.blueAccent),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => CallScreen(callerName: widget.userName, isVideo: true)),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final isMe = msg['isMe'] as bool;
                return Align(
                  alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isMe ? Colors.blueAccent : const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(msg['text'], style: const TextStyle(fontSize: 16)),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: const Color(0xFF1E293B),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Сообщение...',
                      border: InputBorder.none,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send_rounded, color: Colors.blueAccent),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CallScreen extends StatefulWidget {
  final String callerName;
  final bool isVideo;
  const CallScreen({super.key, required this.callerName, this.isVideo = false});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  bool micMuted = false;
  bool speakerOn = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: Colors.blueAccent.withOpacity(0.2),
                    child: const Icon(Icons.person, size: 54, color: Colors.blueAccent),
                  ),
                  const SizedBox(height: 20),
                  Text(widget.callerName, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    widget.isVideo ? 'Видеозвонок • Соединение...' : 'Аудиозвонок • 00:01',
                    style: const TextStyle(color: Colors.greenAccent, fontSize: 16),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: micMuted ? Colors.white : Colors.white12),
                    icon: Icon(micMuted ? Icons.mic_off : Icons.mic, color: micMuted ? Colors.black : Colors.white),
                    iconSize: 30,
                    onPressed: () => setState(() => micMuted = !micMuted),
                  ),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: Colors.redAccent),
                    icon: const Icon(Icons.call_end, color: Colors.white),
                    iconSize: 34,
                    onPressed: () => Navigator.pop(context),
                  ),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: speakerOn ? Colors.blueAccent : Colors.white12),
                    icon: const Icon(Icons.volume_up, color: Colors.white),
                    iconSize: 30,
                    onPressed: () => setState(() => speakerOn = !speakerOn),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
