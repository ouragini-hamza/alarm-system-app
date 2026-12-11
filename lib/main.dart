import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _navy = Color(0xFF0F1419);
const _card = Color(0xFF1A2029);
const _blue = Color(0xFF0066FF);
const _green = Color(0xFF00D68F);
const _red = Color(0xFFFF4D4F);
const _orange = Color(0xFFFFB800);
const _sms = MethodChannel('com.ouragini.alarm_system_app/sms');
const _smsEvents = EventChannel('com.ouragini.alarm_system_app/sms_events');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AlarmApp());
}

class AlarmApp extends StatelessWidget {
  const AlarmApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Alarme ESP32',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: _navy,
      colorScheme: ColorScheme.fromSeed(seedColor: _blue, brightness: Brightness.dark),
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
      useMaterial3: true,
      cardTheme: CardThemeData(color: _card, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    ),
    home: const GatePage(),
  );
}

class GatePage extends StatefulWidget {
  const GatePage({super.key});
  @override
  State<GatePage> createState() => _GatePageState();
}

class _GatePageState extends State<GatePage> {
  static const _vault = FlutterSecureStorage();
  bool _loading = true;
  bool _configured = false;
  bool _unlocked = false;
  String? _salt;
  String? _hash;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _salt = await _vault.read(key: 'password_salt');
    _hash = await _vault.read(key: 'password_hash');
    if (mounted) setState(() { _configured = _salt != null && _hash != null; _loading = false; });
  }

  String _digest(String password, String salt) => sha256.convert(utf8.encode('$salt:$password')).toString();

  Future<void> _savePassword(String password) async {
    final salt = DateTime.now().microsecondsSinceEpoch.toString();
    await _vault.write(key: 'password_salt', value: salt);
    await _vault.write(key: 'password_hash', value: _digest(password, salt));
    if (mounted) setState(() { _salt = salt; _hash = _digest(password, salt); _configured = true; _unlocked = true; });
  }

  Future<bool> _verify(String password) async {
    if (_salt == null || _hash == null) return false;
    return _digest(password, _salt!) == _hash;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_unlocked) return const DashboardPage();
    return PasswordGate(
      firstSetup: !_configured,
      onCreate: _savePassword,
      onUnlock: (p) async {
        final ok = await _verify(p);
        if (ok && mounted) setState(() => _unlocked = true);
        return ok;
      },
    );
  }
}

class PasswordGate extends StatefulWidget {
  final bool firstSetup;
  final Future<void> Function(String) onCreate;
  final Future<bool> Function(String) onUnlock;
  const PasswordGate({super.key, required this.firstSetup, required this.onCreate, required this.onUnlock});
  @override
  State<PasswordGate> createState() => _PasswordGateState();
}

class _PasswordGateState extends State<PasswordGate> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _submit() async {
    final p = _password.text;
    if (p.length < 4) { setState(() => _error = 'Le mot de passe doit contenir au moins 4 caractères.'); return; }
    if (widget.firstSetup && p != _confirm.text) { setState(() => _error = 'Les deux mots de passe ne correspondent pas.'); return; }
    setState(() { _busy = true; _error = null; });
    if (widget.firstSetup) {
      await widget.onCreate(p);
    } else {
      final ok = await widget.onUnlock(p);
      if (!ok && mounted) setState(() => _error = 'Mot de passe incorrect.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(26), child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Icon(Icons.shield_moon_rounded, color: _blue, size: 68),
        const SizedBox(height: 18),
        Text('Alarme ESP32', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(widget.firstSetup ? 'Créez votre mot de passe local' : 'Déverrouillez votre application', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 32),
        _field(_password, 'Mot de passe'),
        if (widget.firstSetup) ...[const SizedBox(height: 12), _field(_confirm, 'Confirmer le mot de passe')],
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: _red))),
        const SizedBox(height: 22),
        FilledButton(onPressed: _busy ? null : _submit, child: Padding(padding: const EdgeInsets.all(13), child: _busy ? const CircularProgressIndicator() : Text(widget.firstSetup ? 'Créer et continuer' : 'Déverrouiller'))),
      ]),
    )))),
  );

  Widget _field(TextEditingController c, String label) => TextField(
    controller: c, obscureText: true, decoration: InputDecoration(labelText: label, filled: true, fillColor: _card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
  );
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  String _number = '';
  String _sim = '0';
  String _status = 'INCONNU';
  String _balance = '—';
  String _lastReply = 'Aucune réponse reçue';
  bool _busy = false;
  final _code = TextEditingController();
  final List<String> _history = [];
  StreamSubscription<dynamic>? _smsSubscription;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _smsSubscription = _smsEvents.receiveBroadcastStream().listen(_onIncomingSms, onError: (Object error) {
      if (mounted) setState(() => _lastReply = 'Réception SMS indisponible');
    });
  }

  @override
  void dispose() {
    _smsSubscription?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _onIncomingSms(dynamic event) {
    if (event is! Map) return;
    final sender = (event['number'] ?? '').toString();
    final message = (event['message'] ?? '').toString().trim();
    if (_number.isNotEmpty && _normalizeNumber(sender) != _normalizeNumber(_number)) return;
    if (message.isEmpty) return;
    setState(() {
      _lastReply = message;
      _history.insert(0, 'Reçu : $message');
      if (message.contains('Detection ACTIVE') || message == 'OK : Detection ACTIVE') _status = 'ACTIVE';
      if (message.contains('Detection DESACTIVEE') || message == 'OK : Detection DESACTIVEE') _status = 'DÉSACTIVÉE';
      if (message.startsWith('SOLDE :') || message.startsWith('ALERTE SOLDE CRITIQUE')) _balance = message;
    });
  }

  String _normalizeNumber(String value) => value.replaceAll(RegExp(r'[^0-9+]'), '').replaceFirst(RegExp(r'^\\+216'), '0');

  Future<void> _loadSettings() async {
    final p = await SharedPreferences.getInstance();
    setState(() { _number = p.getString('esp32_number') ?? ''; _sim = p.getString('sim_subscription') ?? '0'; });
  }

  Future<void> _configure() async {
    final n = TextEditingController(text: _number);
    final result = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Numéro de la centrale'),
      content: TextField(controller: n, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: '+216XXXXXXXX')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')), FilledButton(onPressed: () => Navigator.pop(ctx, n.text.trim()), child: const Text('Enregistrer'))],
    ));
    if (result == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('esp32_number', result);
    if (mounted) setState(() => _number = result);
  }

  Future<void> _send(String command) async {
    if (_number.isEmpty) { await _configure(); if (_number.isEmpty) return; }
    setState(() => _busy = true);
    try {
      final permissions = await [Permission.sms, Permission.phone].request();
      if (permissions[Permission.sms]?.isGranted != true) throw PlatformException(code: 'permission_denied', message: 'Permission SMS refusée.');
      await _sms.invokeMethod('sendSms', {'number': _number, 'message': command, 'subscriptionId': int.tryParse(_sim) ?? -1});
      if (mounted) {
        setState(() => _history.insert(0, 'Envoyé : $command'));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('SMS envoyé : $command')));
      }
    } on PlatformException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'Échec de l’envoi SMS')));
    } on MissingPluginException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Module SMS natif à configurer dans Android.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _action(String label, IconData icon, Color color, String command) => Expanded(child: FilledButton.tonalIcon(
    style: FilledButton.styleFrom(backgroundColor: color.withValues(alpha: .14), foregroundColor: color, padding: const EdgeInsets.symmetric(vertical: 16)),
    onPressed: _busy ? null : () => _send(command), icon: Icon(icon), label: Text(label),
  ));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Alarme ESP32', style: TextStyle(fontWeight: FontWeight.bold)), actions: [IconButton(onPressed: _configure, icon: const Icon(Icons.settings_outlined))]),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(18), children: [
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('ÉTAT DE LA SURVEILLANCE', style: TextStyle(color: Colors.white60, letterSpacing: 1.1, fontSize: 12)),
        const SizedBox(height: 12),
        Row(children: [Icon(Icons.circle, color: _status == 'ACTIVE' ? _green : _orange, size: 13), const SizedBox(width: 10), Text(_status, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold))]),
        const SizedBox(height: 8),
        Text(_lastReply, style: const TextStyle(color: Colors.white60)),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _busy ? null : () => _send('ETAT'), icon: const Icon(Icons.refresh), label: const Text('Actualiser l’état')),
      ]))),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _infoCard('SOLDE SIM', _balance, Icons.account_balance_wallet_outlined)),
        const SizedBox(width: 12),
        Expanded(child: _infoCard('CENTRALE', _number.isEmpty ? 'Non configurée' : _number, Icons.router_outlined)),
      ]),
      const SizedBox(height: 22),
      const Text('COMMANDES RAPIDES', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: .8)),
      const SizedBox(height: 12),
      Row(children: [_action('Activer', Icons.shield, _green, 'ACTIVER'), const SizedBox(width: 10), _action('Désactiver', Icons.shield_outlined, _red, 'DESACTIVER')]),
      const SizedBox(height: 10),
      Row(children: [_action('État', Icons.info_outline, _blue, 'ETAT'), const SizedBox(width: 10), _action('Solde', Icons.payments_outlined, _orange, 'SOLDE')]),
      const SizedBox(height: 22),
      const Text('RECHARGER LA SIM', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: .8)),
      const SizedBox(height: 10),
      Row(children: [Expanded(child: TextField(controller: _code, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Code de recharge (8 à 20 chiffres)', filled: true, fillColor: _card, border: OutlineInputBorder(borderSide: BorderSide.none)))), const SizedBox(width: 8), IconButton.filled(onPressed: _busy ? null : () { if (RegExp(r'^\d{8,20}$').hasMatch(_code.text)) _send('R:${_code.text}'); else ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Le code doit contenir 8 à 20 chiffres.'))); }, icon: const Icon(Icons.send))]),
      const SizedBox(height: 22),
      const Text('ACTIVITÉ RÉCENTE', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: .8)),
      const SizedBox(height: 8),
      if (_history.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Les commandes envoyées apparaîtront ici.', style: TextStyle(color: Colors.white60)))),
      ..._history.take(5).map((e) => ListTile(leading: const Icon(Icons.sms_outlined, color: _blue), title: Text(e), dense: true)),
      const SizedBox(height: 18),
      TextButton.icon(onPressed: () => _send('HELP'), icon: const Icon(Icons.help_outline), label: const Text('Aide de la centrale (HELP)')),
    ])),
  );

  Widget _infoCard(String title, String value, IconData icon) => Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: _blue), const SizedBox(height: 12), Text(title, style: const TextStyle(color: Colors.white60, fontSize: 11)), const SizedBox(height: 5), Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))])));
}
