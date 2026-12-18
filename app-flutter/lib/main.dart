// Comunidade Liberal — app nativo, etapa 1: entrar, código de 4 números e digital.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'casca.dart' show Casca;
import 'verificacao.dart' show Portaria;
import 'regras.dart' show Regras;
import 'comum.dart' show escalaTexto, modoEscuro, claroAgora, filtroClaro;

const supaUrl = 'https://ivvizhzzxlqzbvcdjvlh.supabase.co';
const supaChave = 'sb_publishable_Y8mQ5JiIIbFHTa9UXyonIQ_h8cmFqfb'; // chave pública
const site = 'https://comunidadeliberal.com.br';

const ouro = Color(0xFFD6B26E), fundo = Color(0xFF0B0A09), cartao = Color(0xFF15120E);
const cartao2 = Color(0xFF1E1A14), linha = Color(0xFF2B251C), suave = Color(0xFFA8998A);
const texto = Color(0xFFF3ECE0), erro = Color(0xFFE5484D);

SupabaseClient get sb => Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supaUrl, anonKey: supaChave);
  runApp(const App());
}

/// Aplica o modo claro (filtro de cores) conforme a escolha: Desliga, Só à noite ou Liga.
class _Tema extends StatefulWidget {
  final Widget child;
  const _Tema({required this.child});
  @override
  State<_Tema> createState() => _TemaState();
}

class _TemaState extends State<_Tema> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    modoEscuro.addListener(_atualiza);
    _t = Timer.periodic(const Duration(minutes: 1), (_) => _atualiza());
  }

  void _atualiza() { if (mounted) setState(() {}); }

  @override
  void dispose() { modoEscuro.removeListener(_atualiza); _t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) => claroAgora ? ColorFiltered(colorFilter: filtroClaro, child: widget.child) : widget.child;
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Comunidade Liberal',
        debugShowCheckedModeBanner: false,
        builder: (ctx, child) => ValueListenableBuilder<double>(valueListenable: escalaTexto, builder: (_, e, __) => MediaQuery(data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(e)), child: _Tema(child: child!))),
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: fundo,
          colorScheme: const ColorScheme.dark(primary: ouro, surface: cartao),
          inputDecorationTheme: InputDecorationTheme(
            filled: true, fillColor: cartao,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: linha)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: linha)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: ouro)),
          ),
        ),
        home: const Porta(),
      );
}

/// Decide a tela: sem sessão → Entrar; com sessão → trava (código/digital) → Início.
class Porta extends StatefulWidget {
  const Porta({super.key});
  @override
  State<Porta> createState() => _PortaState();
}

class _PortaState extends State<Porta> with WidgetsBindingObserver {
  Session? sessao = sb.auth.currentSession;
  bool travado = true;
  bool? maior18; // null = ainda lendo
  DateTime? saiuEm;
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SharedPreferences.getInstance().then((p) { if (mounted) setState(() => maior18 = p.getBool('maior18') ?? false); });
    _sub = sb.auth.onAuthStateChange.listen((e) {
      if (!mounted) return;
      setState(() {
        sessao = e.session;
        if (e.event == AuthChangeEvent.signedIn && e.session != null && sessao != null) {}
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Volta do segundo plano depois de 1 minuto → pede código/digital de novo.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) saiuEm = DateTime.now();
    if (s == AppLifecycleState.resumed && saiuEm != null) {
      if (DateTime.now().difference(saiuEm!) > const Duration(minutes: 1)) setState(() => travado = true);
      saiuEm = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (maior18 == null) return const Scaffold(body: Center(child: CircularProgressIndicator(color: ouro)));
    if (maior18 == false) {
      return Confirma18(aoConfirmar: () async {
        final p = await SharedPreferences.getInstance();
        await p.setBool('maior18', true);
        if (mounted) setState(() => maior18 = true);
      });
    }
    if (sessao == null) return Entrar(aoEntrar: () => setState(() { travado = false; sessao = sb.auth.currentSession; }));
    if (travado) return Trava(aoLiberar: () => setState(() => travado = false));
    return Portaria();
  }
}

// ---------------------------------------------------------------- Entrar
class Marca extends StatelessWidget {
  const Marca({super.key});
  @override
  Widget build(BuildContext context) => Column(children: const [
        SizedBox(height: 28),
        Image(image: AssetImage('assets/logo.png'), height: 90),
        SizedBox(height: 6),
        Text('COMUNIDADE', style: TextStyle(fontFamily: 'serif', fontSize: 28, letterSpacing: 6, fontWeight: FontWeight.w600, color: texto)),
        Text('Liberal', style: TextStyle(fontFamily: 'serif', fontStyle: FontStyle.italic, fontSize: 42, color: ouro)),
        SizedBox(height: 6),
        Text('PERFIS VERIFICADOS · SOMENTE +18', style: TextStyle(fontSize: 11, letterSpacing: 3, color: suave)),
        SizedBox(height: 24),
      ]);
}

class Entrar extends StatefulWidget {
  final VoidCallback aoEntrar;
  const Entrar({super.key, required this.aoEntrar});
  @override
  State<Entrar> createState() => _EntrarState();
}

class _EntrarState extends State<Entrar> {
  final email = TextEditingController(), senha = TextEditingController();
  bool ocupado = false;
  String? msg;
  int falhas = 0;
  DateTime? travadoAte;

  Future<void> entrar() async {
    if (travadoAte != null && DateTime.now().isBefore(travadoAte!)) {
      setState(() => msg = 'Muitas tentativas. Aguarde um minuto e tente de novo.');
      return;
    }
    final e = email.text.trim().toLowerCase(), s = senha.text;
    if (!e.contains('@') || s.isEmpty) { setState(() => msg = 'Preencha e-mail e senha.'); return; }
    setState(() { ocupado = true; msg = null; });
    try {
      await sb.auth.signInWithPassword(email: e, password: s);
      try { await sb.rpc('registrar_sessao', params: {'p_como': 'senha'}); } catch (_) {}
      senha.clear();
      widget.aoEntrar();
    } on AuthException catch (x) {
      falhas++;
      if (falhas >= 5) { travadoAte = DateTime.now().add(const Duration(minutes: 1)); falhas = 0; }
      setState(() => msg = RegExp('confirm', caseSensitive: false).hasMatch(x.message)
          ? 'Confirme seu e-mail primeiro (veja a caixa de entrada e o spam).'
          : 'E-mail ou senha incorretos.');
    } catch (_) {
      setState(() => msg = 'Sem conexão. Tente de novo.');
    }
    if (mounted) setState(() => ocupado = false);
  }

  Future<void> esqueci() async {
    final e = email.text.trim().toLowerCase();
    if (!e.contains('@') || !e.contains('.')) { setState(() => msg = 'Digite seu e-mail no campo acima e toque de novo em "Esqueci minha senha".'); return; }
    setState(() => ocupado = true);
    String m = 'Se este e-mail tiver conta, você vai receber um link para criar uma nova senha (veja também o spam).';
    try { await sb.auth.resetPasswordForEmail(e, redirectTo: '$site/entrar.html'); }
    on AuthException catch (x) { m = RegExp('rate|too many|seconds', caseSensitive: false).hasMatch(x.message) ? 'Muitas tentativas. Aguarde alguns minutos e tente de novo.' : 'Não foi possível enviar agora (${x.message}).'; }
    catch (_) { m = 'Sem conexão. Tente de novo.'; }
    if (mounted) setState(() { ocupado = false; msg = m; });
  }

  Future<void> abrir(String caminho) => launchUrl(Uri.parse('$site/$caminho'), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [
              const Marca(),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(14), border: Border.all(color: linha)),
                child: AutofillGroup(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('E-mail', style: TextStyle(color: suave, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(controller: email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.username]),
                    const SizedBox(height: 12),
                    const Text('Senha', style: TextStyle(color: suave, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(controller: senha, obscureText: true, autofillHints: const [AutofillHints.password], onSubmitted: (_) => entrar()),
                    if (msg != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(msg!, style: const TextStyle(color: erro))),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: ocupado ? null : entrar,
                      style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), padding: const EdgeInsets.all(14)),
                      child: Text(ocupado ? 'Entrando…' : 'ENTRAR', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 4),
                    TextButton(onPressed: ocupado ? null : esqueci, child: const Text('Esqueci minha senha', style: TextStyle(color: ouro))),
                  ]),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text('Acesso somente por convite.\nSem convite, não é possível criar conta.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 12)),
              ),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------- Trava (código + digital)
class Trava extends StatefulWidget {
  final VoidCallback aoLiberar;
  const Trava({super.key, required this.aoLiberar});
  @override
  State<Trava> createState() => _TravaState();
}

class _TravaState extends State<Trava> {
  final auth = LocalAuthentication();
  String cod = '';
  bool ocupado = false, temCodigo = false, temDigital = false, pronto = false;
  String? aviso;

  @override
  void initState() {
    super.initState();
    iniciar();
  }

  Future<void> iniciar() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final r = await sb.rpc('estado_sessao');
      final l = (r is List && r.isNotEmpty) ? r.first : r;
      temCodigo = (l is Map && l['tem_codigo'] == true);
    } catch (_) {}
    try {
      temDigital = await auth.canCheckBiometrics && (await auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {}
    final digitalLigada = prefs.getBool('digital_ligada') ?? true;
    // Sem código e sem digital: não há o que travar.
    if (!temCodigo && !temDigital) { widget.aoLiberar(); return; }
    if (!mounted) return;
    setState(() { pronto = true; temDigital = temDigital && digitalLigada; });
    if (temDigital) digital();
  }

  Future<void> digital() async {
    try {
      final ok = await auth.authenticate(
        localizedReason: 'Entrar na Comunidade Liberal',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (ok) {
        try { await sb.rpc('registrar_acesso'); } catch (_) {}
        widget.aoLiberar();
      }
    } catch (_) {}
  }

  Future<void> tecla(String k) async {
    if (ocupado) return;
    if (k == '⌫') { setState(() => cod = cod.isEmpty ? '' : cod.substring(0, cod.length - 1)); return; }
    if (cod.length >= 4) return;
    setState(() => cod += k);
    if (cod.length < 4) return;
    setState(() { ocupado = true; aviso = null; });
    try {
      final r = await sb.rpc('conferir_codigo', params: {'p_codigo': cod});
      final l = (r is List && r.isNotEmpty) ? r.first : r;
      final res = l is Map ? l['resultado'] : null;
      if (res == 'ok') { widget.aoLiberar(); return; }
      if (res == 'sair') { await sb.auth.signOut(); return; }
      final restam = (l is Map ? l['restam'] : null) ?? 0;
      HapticFeedback.heavyImpact();
      setState(() { cod = ''; aviso = 'Código errado. ${restam > 1 ? 'Restam $restam tentativas.' : 'Última tentativa.'}'; });
    } catch (_) {
      setState(() { cod = ''; aviso = 'Sem conexão. Tente de novo.'; });
    }
    if (mounted) setState(() => ocupado = false);
  }

  Widget botao(String k) => SizedBox(
        width: 72, height: 72,
        child: k.isEmpty
            ? const SizedBox()
            : OutlinedButton(
                onPressed: () => tecla(k),
                style: OutlinedButton.styleFrom(shape: const CircleBorder(), backgroundColor: cartao2, side: const BorderSide(color: linha), foregroundColor: texto),
                child: Text(k, style: const TextStyle(fontSize: 24)),
              ),
      );

  @override
  Widget build(BuildContext context) {
    if (!pronto) return const Scaffold(body: Center(child: CircularProgressIndicator(color: ouro)));
    final teclas = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '⌫'];
    return Scaffold(
      body: SafeArea(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('ACESSO RÁPIDO', style: TextStyle(color: ouro, letterSpacing: 4, fontSize: 13)),
          const SizedBox(height: 8),
          Text(temCodigo ? 'Digite seu código de 4 números' : 'Use sua digital para entrar', style: const TextStyle(color: suave)),
          if (temCodigo) ...[
            const SizedBox(height: 22),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(4, (i) => Container(
                  width: 14, height: 14, margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ouro, width: 2), color: i < cod.length ? ouro : null)))),
            SizedBox(height: 22, child: Center(child: Text(aviso ?? '', style: const TextStyle(color: erro, fontSize: 13)))),
            Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 12, children: [
              SizedBox(width: 3 * 72 + 2 * 14, child: Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 12, children: teclas.map(botao).toList())),
            ]),
          ],
          const SizedBox(height: 18),
          if (temDigital) TextButton.icon(onPressed: digital, icon: const Icon(Icons.fingerprint, color: ouro, size: 28), label: const Text('Usar digital', style: TextStyle(color: ouro, fontSize: 16, fontWeight: FontWeight.w600))),
          TextButton(onPressed: () => sb.auth.signOut(), child: const Text('Entrar com e-mail e senha', style: TextStyle(color: suave, decoration: TextDecoration.underline))),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Início (provisório)
class Inicio extends StatelessWidget {
  const Inicio({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Comunidade Liberal'), backgroundColor: cartao),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_circle, color: ouro, size: 56),
              const SizedBox(height: 12),
              const Text('Etapa 1 funcionando', style: TextStyle(fontSize: 20)),
              const SizedBox(height: 6),
              const Text('Você entrou. As telas do dia a dia chegam na etapa 2.', textAlign: TextAlign.center, style: TextStyle(color: suave)),
              const SizedBox(height: 20),
              OutlinedButton(onPressed: () => sb.auth.signOut(), child: const Text('Sair')),
            ]),
          ),
        ),
      );
}


// ---------------------------------------------------------------- Confirmação de 18+
class Confirma18 extends StatelessWidget {
  final VoidCallback aoConfirmar;
  const Confirma18({super.key, required this.aoConfirmar});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Marca(),
              const Text('Conteúdo para maiores de 18 anos', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              const Text('A Comunidade Liberal é uma rede de adultos, com perfis verificados por documento. Para continuar, confirme que você tem 18 anos ou mais.', textAlign: TextAlign.center, style: TextStyle(color: suave)),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: aoConfirmar,
                  style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), padding: const EdgeInsets.all(14)),
                  child: const Text('TENHO 18 ANOS OU MAIS', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: () => SystemNavigator.pop(), child: const Text('Sou menor de 18 anos — sair', style: TextStyle(color: suave))),
            ]),
          ),
        ),
      );
}
