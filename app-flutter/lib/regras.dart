// Regras de uso (iguais às do site/APK): tempo grátis diário, Ele/Ela no casal e limite de aparelhos.
// O servidor é quem conta e decide; o app só chama e obedece.
import 'dart:async';
import 'package:flutter/material.dart';
import 'comum.dart';
import 'planos.dart';

Map<String, dynamic>? _linha(dynamic r) {
  final l = (r is List && r.isNotEmpty) ? r.first : r;
  return l is Map ? Map<String, dynamic>.from(l) : null;
}

class Regras extends StatefulWidget {
  final Widget child;
  const Regras({super.key, required this.child});
  @override
  State<Regras> createState() => _RegrasState();
}

class _RegrasState extends State<Regras> with WidgetsBindingObserver {
  bool gratis = false, acabou = false, perguntando = false;
  int restante = 0;
  Timer? _relogio, _ping, _sessao;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _iniciar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _relogio?.cancel(); _ping?.cancel(); _sessao?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused || s == AppLifecycleState.inactive) {
      if (gratis && !acabou) _uso(pausa: true);
    } else if (s == AppLifecycleState.resumed) {
      _conferirSessao();
      if (gratis && !acabou) _uso();
    }
  }

  Future<void> _iniciar() async {
    // 1) Sessão: aparelho válido e, se for casal, quem está usando (Ele/Ela)
    try {
      final e = _linha(await sb.rpc('estado_sessao'));
      if (e != null) {
        if (e['valida'] == false) { await sb.auth.signOut(); return; }
        if (e['tipo'] == 'casal' && (e['quem'] == null || '${e['quem']}'.isEmpty)) await perguntarQuemAqui();
      }
    } catch (_) {}
    _sessao = Timer.periodic(const Duration(seconds: 60), (_) => _conferirSessao());
    // 2) Assinatura: sem assinatura ativa → tempo grátis do dia
    try {
      final a = _linha(await sb.rpc('minha_assinatura'));
      if (a != null && a['ativa'] != true) { gratis = true; await _uso(); if (!mounted) return; _comecarRelogio(); }
    } catch (_) {}
  }

  Future<void> _conferirSessao() async {
    try { final v = await sb.rpc('sessao_valida'); if (v == false) await sb.auth.signOut(); } catch (_) {}
  }

  Future<void> _uso({bool pausa = false}) async {
    try {
      final r = _linha(await sb.rpc('registrar_uso', params: {'p_pausa': pausa}));
      if (r == null || !mounted) return;
      if (r['ilimitado'] == true) { setState(() { gratis = false; acabou = false; }); _relogio?.cancel(); _ping?.cancel(); return; }
      final rest = (r['restante'] as num?)?.round() ?? 0;
      setState(() { restante = rest; acabou = rest <= 0; });
    } catch (_) {}
  }

  void _comecarRelogio() {
    _relogio?.cancel(); _ping?.cancel();
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !gratis || acabou) return;
      if (restante > 0) setState(() { restante--; if (restante <= 0) acabou = true; });
    });
    _ping = Timer.periodic(const Duration(seconds: 20), (_) { if (gratis && !acabou) _uso(); });
  }

  Future<void> perguntarQuemAqui() async {
    if (!mounted || perguntando) return;
    perguntando = true;
    await perguntarQuem(context, obrigatorio: true);
    perguntando = false;
  }

  String get _mmss => '${restante ~/ 60}:${(restante % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      if (gratis && !acabou)
        Positioned(
          left: 0, right: 0, bottom: 84,
          child: IgnorePointer(
            child: Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(color: const Color(0xE6151210), borderRadius: BorderRadius.circular(20), border: Border.all(color: restante <= 60 ? erro : ouro)),
                  child: Text('⏱ Tempo grátis hoje: $_mmss', style: TextStyle(color: restante <= 60 ? erro : ouro, fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              ),
            ),
          ),
        ),
      if (acabou)
        Positioned.fill(
          child: Material(
            color: fundo,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.timer_off_outlined, color: ouro, size: 56),
                  const SizedBox(height: 16),
                  const Text('Seu tempo grátis de hoje acabou', textAlign: TextAlign.center, style: TextStyle(color: ouro, fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  const Text('Quem não é assinante pode usar o app por 5 minutos por dia. Assine para ter acesso ilimitado ou volte amanhã.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 14)),
                  const SizedBox(height: 22),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)),
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TelaPlanos()));
                      try {
                        final a = _linha(await sb.rpc('minha_assinatura'));
                        if (a != null && a['ativa'] == true && mounted) { setState(() { gratis = false; acabou = false; }); _relogio?.cancel(); _ping?.cancel(); }
                      } catch (_) {}
                    },
                    child: const Text('Ver planos', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  TextButton(onPressed: () => sb.auth.signOut(), child: const Text('Sair da conta', style: TextStyle(color: suave))),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// "Quem está usando?" (casal). Devolve 'ele' ou 'ela'.
Future<String?> perguntarQuem(BuildContext context, {bool obrigatorio = false}) async {
  final q = await showDialog<String>(
    context: context,
    barrierDismissible: !obrigatorio,
    builder: (c) => PopScope(
      canPop: !obrigatorio,
      child: AlertDialog(
        backgroundColor: cartao,
        title: const Text('QUEM ESTÁ USANDO?', style: TextStyle(color: ouro, fontWeight: FontWeight.w800)),
        content: const Text('Informe quem está usando o app neste aparelho. Cada um de vocês pode ficar conectado em 1 aparelho ao mesmo tempo.\n\nSe o Ele entrar num celular novo, o celular antigo do Ele é desconectado (o da Ela continua).', style: TextStyle(color: suave, fontSize: 13.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'ele'), child: const Text('👨  Sou o Ele')),
          TextButton(onPressed: () => Navigator.pop(c, 'ela'), child: const Text('👩  Sou a Ela')),
        ],
      ),
    ),
  );
  if (q == null) return null;
  try {
    final n = await sb.rpc('definir_quem', params: {'p_quem': q});
    if (context.mounted && n is num && n > 0) aviso(context, 'O aparelho antigo ${q == 'ele' ? 'do Ele' : 'da Ela'} foi desconectado.');
  } catch (_) { if (context.mounted) aviso(context, 'Não foi possível salvar. Tente de novo.'); return null; }
  return q;
}
