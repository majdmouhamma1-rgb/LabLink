import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
part 'panels.dart';
part 'inventory.dart';

typedef Data = Map<String, dynamic>;
const endpoint = String.fromEnvironment('API_URL');
const vault = MethodChannel('lablink/session');
const ink = Color(0xff12283a),
    green = Color(0xff006957),
    mint = Color(0xffaff5c9);
const gap = SizedBox(height: 14);
const heading = TextStyle(
  fontWeight: FontWeight.w800,
  fontSize: 19,
  color: ink,
);
String token = '';
final messages = GlobalKey<ScaffoldMessengerState>();
final nav = GlobalKey<NavigatorState>();
void notice(Object msg) {
  messages.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg.toString())));
}

Future<Data> api(String op, [Data values = const {}]) async {
  if (!endpoint.startsWith('https://')) {
    throw 'Set the hosted HTTPS API_URL. See README.md.';
  }
  try {
    final r = await http
        .post(
          Uri.parse(endpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'op': op, 'token': token, ...values}),
        )
        .timeout(const Duration(seconds: 18));
    final result = jsonDecode(utf8.decode(r.bodyBytes));
    if (result['error'] != null) throw result['error'];
    return result['data'] is Data ? result['data'] as Data : {};
  } on FormatException {
    throw 'The server returned invalid JSON. Check the API URL.';
  } on Exception {
    throw 'Cannot reach LabLink. Check your connection and refresh before retrying.';
  }
}

int stamp(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;
DateTime date(int t) => DateTime.fromMillisecondsSinceEpoch(t * 1000);
String fmt(int t) {
  final d = date(t);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year} · ${two(d.hour)}:${two(d.minute)}';
}

String range(Data x) => '${fmt(x['start_at'])}\n${fmt(x['end_at'])}';
Widget panel(List<Widget> children) => Container(
  margin: const EdgeInsets.only(bottom: 14),
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(21),
    border: Border.all(color: const Color(0xffdce7e6)),
  ),
  child: Material(
    type: MaterialType.transparency,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
);
Widget banner(String title, String subtitle) => Container(
  padding: const EdgeInsets.all(22),
  margin: const EdgeInsets.only(bottom: 18),
  decoration: BoxDecoration(
    color: ink,
    borderRadius: BorderRadius.circular(24),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Icon(Icons.hub_outlined, color: mint),
          SizedBox(width: 10),
          Flexible(
            child: Text(
              'LABLINK / CAMPUS',
              style: TextStyle(
                color: mint,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
      gap,
      Text(
        title,
        style: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: -.8,
        ),
      ),
      Text(
        subtitle,
        style: const TextStyle(color: Color(0xffc7dce7), height: 1.6),
      ),
    ],
  ),
);
Widget input(
  TextEditingController c,
  String label, {
  bool secret = false,
  bool numeric = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: TextField(
    controller: c,
    obscureText: secret,
    autocorrect: false,
    keyboardType: numeric ? TextInputType.number : TextInputType.text,
    decoration: InputDecoration(labelText: label),
  ),
);
void main() => runApp(const LabLink());

class LabLink extends StatelessWidget {
  const LabLink({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'LabLink',
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: messages,
    navigatorKey: nav,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green),
      scaffoldBackgroundColor: const Color(0xfff2f6f5),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
      ),
    ),
    home: const Gate(),
  );
}

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  final fields = List.generate(5, (_) => TextEditingController());
  Data? home, cap;
  String error = '';
  Timer? expiry;
  bool signup = false, busy = true;
  @override
  void initState() {
    super.initState();
    restore();
  }

  @override
  void dispose() {
    expiry?.cancel();
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> restore() async {
    try {
      token = await vault.invokeMethod<String>('read') ?? '';
    } catch (_) {
      token = '';
    }
    if (token.isNotEmpty) {
      await load();
    } else {
      await captcha();
    }
  }

  Future<void> captcha() async {
    setState(() {
      busy = true;
      cap = null;
      fields[4].clear();
      error = '';
    });
    try {
      cap = await api('captcha');
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> load() async {
    final key = token;
    try {
      final data = await api('home');
      if (!mounted || key != token) return;
      expiry?.cancel();
      expiry = Timer(
        date(data['me']['expires']).difference(DateTime.now()),
        () => logout(false),
      );
      setState(() {
        home = data;
        busy = false;
        error = '';
      });
    } catch (e) {
      if (e == 'Session expired') {
        await logout(false);

        return;
      }
      if (mounted) {
        setState(() {
          error = '$e';
          busy = false;
        });
      }
      notice(e);
    }
  }

  Future<void> logout([bool remote = true]) async {
    expiry?.cancel();
    nav.currentState?.popUntil((r) => r.isFirst);
    if (remote) {
      unawaited(
        api('logout').catchError((Object e) {
          notice('Signed out here. Server logout could not be confirmed.');
          return <String, dynamic>{};
        }),
      );
    }
    token = '';
    await vault.invokeMethod<void>('clear');
    if (!mounted) return;
    setState(() {
      home = null;
      signup = false;
    });
    await captcha();
  }

  Future<void> submit(String op) async {
    setState(() => busy = true);
    try {
      final data = await api(op, {
        'name': fields[0].text,
        'email': fields[1].text,
        'password': fields[2].text,
        'code': fields[3].text,
        'answer': fields[4].text,
        'challenge': cap!['challenge'],
      });
      if (op == 'send') {
        notice(
          'Check your email. Enter the email code and the new image code.',
        );
        await captcha();
        return;
      }
      token = data['token'];
      await vault.invokeMethod<void>('write', token);
      for (final f in fields) {
        f.clear();
      }
      await load();
    } catch (e) {
      notice(e);
      await captcha();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (home != null) return Desk(home!, load, logout);
    if (token.isNotEmpty) {
      return Scaffold(
        body: Center(
          child: busy
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(error),
                    FilledButton(onPressed: load, child: const Text('Retry')),
                    TextButton(
                      onPressed: logout,

                      child: const Text('Sign out'),
                    ),
                  ],
                ),
        ),
      );
    }
    final ready = !busy && cap != null;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            banner(
              signup ? 'Join the lab' : 'Welcome back',
              'Reserve campus equipment and track returns.',
            ),
            panel([
              if (signup) input(fields[0], 'Full name'),
              input(fields[1], 'Email'),
              input(fields[2], 'Password (8+ characters)', secret: true),
              if (cap != null)
                Image.memory(
                  base64Decode(cap!['image']),
                  height: 50,
                  fit: BoxFit.contain,
                ),
              if (error.isNotEmpty)
                Text(error, style: const TextStyle(color: Colors.red)),
              TextButton.icon(
                onPressed: busy ? null : captcha,
                icon: const Icon(Icons.refresh),
                label: const Text('New image code'),
              ),
              input(fields[4], 'Image code'),
              if (signup) ...[
                OutlinedButton(
                  onPressed: ready ? () => submit('send') : null,
                  child: const Text('Send email code'),
                ),
                gap,
                input(fields[3], '6-digit email code', numeric: true),
              ],
              if (busy) const LinearProgressIndicator(),
              gap,
              FilledButton(
                onPressed: ready
                    ? () => submit(signup ? 'register' : 'login')
                    : null,
                child: Text(signup ? 'Verify & create account' : 'Sign in'),
              ),
              TextButton(
                onPressed: busy ? null : () => setState(() => signup = !signup),
                child: Text(
                  signup
                      ? 'Already registered? Sign in'
                      : 'Create a student account',
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
