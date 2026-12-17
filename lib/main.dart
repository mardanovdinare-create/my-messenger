import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyMessengerApp());
}

String normalizePhone(String raw) {
  String d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.length == 11 && d.startsWith('8')) d = '7${d.substring(1)}';
  if (d.length == 10) d = '7$d';
  return '+$d';
}

class MyMessengerApp extends StatelessWidget {
  const MyMessengerApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Мой Мессенджер',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal), useMaterial3: true),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          return snap.hasData ? const ChatsHomeScreen() : const PhoneAuthScreen();
        },
      ),
    );
  }
}

class PhoneAuthScreen extends StatefulWidget {
  const PhoneAuthScreen({super.key});
  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final _phoneCtrl = TextEditingController(text: '+7');
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  String? _verId;
  bool _codeSent = false;
  bool _loading = false;

  Future<void> _sendSms() async {
    final phone = normalizePhone(_phoneCtrl.text);
    if (phone.length < 11) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Введите корректный номер')));
      return;
    }
    setState(() => _loading = true);
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (cred) => _finishSignIn(cred, phone),
      verificationFailed: (e) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: ${e.message}')));
      },
      codeSent: (vId, _) => setState(() { _verId = vId; _codeSent = true; _loading = false; }),
      codeAutoRetrievalTimeout: (vId) => _verId = vId,
    );
  }

  Future<void> _verifyCode() async {
    if (_verId == null || _codeCtrl.text.trim().isEmpty) return;
    setState(() => _loading = true);
    try {
      final cred = PhoneAuthProvider.credential(verificationId: _verId!, smsCode: _codeCtrl.text.trim());
      await _finishSignIn(cred, normalizePhone(_phoneCtrl.text));
    } catch (_) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Неверный код')));
    }
  }

  Future<void> _finishSignIn(PhoneAuthCredential cred, String phone) async {
    final res = await FirebaseAuth.instance.signInWithCredential(cred);
    final uid = res.user!.uid;
    final name = _nameCtrl.text.trim().isEmpty ? phone : _nameCtrl.text.trim();
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'uid': uid, 'phone': phone, 'name': name, 'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Вход в мессенджер')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.chat_bubble_rounded, size: 64, color: Colors.teal),
            const SizedBox(height: 20),
            if (!_codeSent) ...[
              TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Ваше имя', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Номер телефона (+7...)', border: OutlineInputBorder())),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, height: 48, child: ElevatedButton(onPressed: _loading ? null : _sendSms, child: _loading ? const CircularProgressIndicator() : const Text('Получить СМС-код'))),
            ] else ...[
              Text('Код отправлен на ${_phoneCtrl.text}'),
              const SizedBox(height: 12),
              TextField(controller: _codeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Код из СМС', border: OutlineInputBorder())),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, height: 48, child: ElevatedButton(onPressed: _loading ? null : _verifyCode, child: _loading ? const CircularProgressIndicator() : const Text('Войти'))),
            ]
          ],
        ),
      ),
    );
  }
}

class ChatsHomeScreen extends StatelessWidget {
  const ChatsHomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои чаты'),
        actions: [
          IconButton(icon: const Icon(Icons.group_add), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactsScreen(isGroup: true)))),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => FirebaseAuth.instance.signOut()),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('chats').where('members', arrayContains: myUid).snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('Нет чатов. Нажмите Контакты внизу!', textAlign: TextAlign.center));
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i].data() as Map<String, dynamic>;
              final title = d['title'] ?? 'Чат';
              return ListTile(
                leading: CircleAvatar(backgroundColor: Colors.teal, child: Icon(d['isGroup'] == true ? Icons.groups : Icons.person, color: Colors.white)),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(d['lastMessage'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomScreen(chatId: docs[i].id, chatTitle: title))),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactsScreen(isGroup: false))),
        icon: const Icon(Icons.contacts),
        label: const Text('Контакты'),
      ),
    );
  }
}

class ContactsScreen extends StatefulWidget {
  final bool isGroup;
  const ContactsScreen({super.key, required this.isGroup});
  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  List<Map<String, dynamic>> _friends = List.empty(growable: true);
  final Set<String> _picked = <String>{};
  final _phoneCtrl = TextEditingController();
  final _groupCtrl = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    if (!await Permission.contacts.request().isGranted) {
      setState(() => _loading = false);
      return;
    }
    final contacts = await FlutterContacts.getContacts(withProperties: true);
    final Set<String> phones = <String>{};
    final Map<String, String> names = <String, String>{};
    for (var c in contacts) {
      for (var p in c.phones) {
        final n = normalizePhone(p.number);
        if (n.length >= 11) { phones.add(n); names[n] = c.displayName; }
      }
    }
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    final users = await FirebaseFirestore.instance.collection('users').get();
    final List<Map<String, dynamic>> found = List.empty(growable: true);
    for (var doc in users.docs) {
      final d = doc.data();
      if (d['uid'] != myUid && phones.contains(d['phone'])) {
        found.add({'uid': d['uid'], 'phone': d['phone'], 'name': names[d['phone']] ?? d['name'] ?? d['phone']});
      }
    }
    setState(() { _friends = found; _loading = false; });
  }

  Future<void> _findManual() async {
    final phone = normalizePhone(_phoneCtrl.text);
    final snap = await FirebaseFirestore.instance.collection('users').where('phone', isEqualTo: phone).get();
    if (snap.docs.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Пользователь не найден')));
      return;
    }
    final u = snap.docs.first.data();
    _openDirect(u['uid'], u['name'] ?? phone);
  }

  Future<void> _openDirect(String fUid, String fName) async {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    final pair = List.of([myUid, fUid])..sort();
    final cid = '${pair.first}_${pair.last}';
    await FirebaseFirestore.instance.collection('chats').doc(cid).set({'title': fName, 'isGroup': false, 'members': pair}, SetOptions(merge: true));


