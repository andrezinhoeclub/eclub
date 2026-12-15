// Casas parceiras (igual ao APK): selo e regra do brinde, cupom depois do check-in e Painel da casa (equipe).
import 'dart:async';
import 'package:flutter/material.dart';
import 'comum.dart';

const _dias = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
String _hhmm(dynamic t) => ('${t ?? ''}').padRight(5).substring(0, 5).trim().replaceAll(':00', 'h').replaceAll(':', 'h');
String _hora(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return '';
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

List<Map<String, dynamic>> _lista(dynamic r) => (r is List) ? r.map((e) => Map<String, dynamic>.from(e as Map)).toList() : <Map<String, dynamic>>[];

/// Depois do check-in: se a casa é parceira e o brinde está valendo, abre o cupom. Devolve true se abriu.
Future<bool> mostrarBrinde(BuildContext context, String lugarId) async {
  try {
    final l = _lista(await sb.rpc('meu_brinde_checkin', params: {'p_lugar': lugarId}));
    if (l.isEmpty || !context.mounted) return false;
    final b = Map<String, dynamic>.from(l.first)..['lugar_id'] = lugarId;
    await showDialog(context: context, barrierDismissible: false, builder: (_) => _Cupom(b: b));
    return true;
  } catch (_) { return false; }
}

class _Cupom extends StatefulWidget {
  final Map<String, dynamic> b;
  const _Cupom({required this.b});
  @override
  State<_Cupom> createState() => _CupomState();
}

class _CupomState extends State<_Cupom> {
  late Map<String, dynamic> e;
  late Duration dif;
  Timer? t;
  int vez = 0;

  @override
  void initState() {
    super.initState();
    e = widget.b;
    final agora = DateTime.tryParse('${e['agora'] ?? ''}');
    dif = agora == null ? Duration.zero : agora.difference(DateTime.now());
    t = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;
      setState(() {});
      if (e['entregue_em'] == null && ++vez % 15 == 0) {
        try {
          final r = _lista(await sb.rpc('meu_brinde_checkin', params: {'p_lugar': widget.b['lugar_id']}));
          if (r.isNotEmpty && mounted) setState(() => e = {...widget.b, ...r.first});
        } catch (_) {}
      }
    });
  }

  @override
  void dispose() { t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final exp = DateTime.tryParse('${e['expira_em'] ?? ''}');
    String rel;
    Color cor = ouro;
    if (e['entregue_em'] != null) { rel = '✓ Brinde entregue às ${_hora(e['entregue_em'])}'; cor = const Color(0xFF51B36A); }
    else {
      final falta = exp == null ? Duration.zero : exp.difference(DateTime.now().add(dif));
      if (falta.inSeconds <= 0) { rel = '⌛ O prazo para retirar venceu'; cor = suave; }
      else { rel = '⏱ Faltam ${falta.inMinutes}:${(falta.inSeconds % 60).toString().padLeft(2, '0')} min para retirar'; }
    }
    return Dialog(
      backgroundColor: cartao,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: ouro)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${e['icone'] ?? '🎁'}', style: const TextStyle(fontSize: 48)),
          const Text('Você ganhou um brinde!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${e['titulo'] ?? ''}', style: const TextStyle(color: ouro, fontWeight: FontWeight.w700)),
          Text('${e['lugar_nome'] ?? ''}', style: const TextStyle(color: suave)),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(border: Border.all(color: ouro, width: 2), borderRadius: BorderRadius.circular(12)),
            child: Text('${e['codigo'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 6, color: ouro)),
          ),
          const SizedBox(height: 8),
          Text('Mostre esta tela na ${('${e['onde'] ?? 'recepção'}').toLowerCase()} para retirar · uma vez por pessoa', textAlign: TextAlign.center, style: const TextStyle(color: suave, fontSize: 13)),
          const SizedBox(height: 10),
          Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: BoxDecoration(color: cor == ouro ? ouro : cartao2, borderRadius: BorderRadius.circular(99)), child: Text(rel, style: TextStyle(fontWeight: FontWeight.w800, color: cor == ouro ? const Color(0xFF1A1408) : cor))),
          const SizedBox(height: 8),
          Text('Check-in às ${_hora(e['criado_em'])} · retire até ${_hora(e['expira_em'])}', style: const TextStyle(color: suave, fontSize: 12)),
          const SizedBox(height: 10),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
        ]),
      ),
    );
  }
}

/// Selo "Casa parceira" na tela do lugar (some sozinho se a casa não for parceira).
class SeloParceira extends StatefulWidget {
  final String lugarId;
  const SeloParceira({super.key, required this.lugarId});
  @override
  State<SeloParceira> createState() => _SeloParceiraState();
}

class _SeloParceiraState extends State<SeloParceira> {
  Map<String, dynamic>? i;

  @override
  void initState() {
    super.initState();
    sb.rpc('lugar_brinde_info', params: {'p_lugar': widget.lugarId}).then((r) {
      final l = _lista(r);
      if (mounted && l.isNotEmpty && l.first['parceira'] == true) setState(() => i = l.first);
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final d = i;
    if (d == null) return const SizedBox();
    final dias = (((d['dias'] as List?) ?? []).map((e) => (e as num).toInt()).toList()..sort()).map((n) => _dias[n % 7]).join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFF221C12), borderRadius: BorderRadius.circular(12), border: Border.all(color: ouro)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🤝 Casa parceira da Comunidade', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
        if (d['ativo'] == true) ...[
          const SizedBox(height: 4),
          Text('${d['icone'] ?? '🎁'} Check-in aqui = brinde: ${d['titulo']} ($dias, ${_hhmm(d['hora_ini'])} às ${_hhmm(d['hora_fim'])}). Retire na ${('${d['onde'] ?? 'recepção'}').toLowerCase()} em até ${d['prazo_min']} min depois do check-in.', style: const TextStyle(color: suave, fontSize: 13, height: 1.4)),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async { if (!await mostrarBrinde(context, widget.lugarId) && context.mounted) aviso(context, 'Você ainda não tem brinde hoje aqui. Faça check-in no horário do brinde.'); },
            child: const Text('🎁 Ver meu brinde de hoje'),
          ),
        ],
        if (d['sou_da_casa'] == true) ...[
          const SizedBox(height: 8),
          FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaPainelCasa(casaId: widget.lugarId))), child: const Text('🏠 Painel da casa (check-ins e brindes)')),
        ],
      ]),
    );
  }
}

/// Painel da casa: lista da noite, entregar brinde, configurar brinde, equipe.
class TelaPainelCasa extends StatefulWidget {
  final String? casaId;
  const TelaPainelCasa({super.key, this.casaId});
  @override
  State<TelaPainelCasa> createState() => _TelaPainelCasaState();
}

class _TelaPainelCasaState extends State<TelaPainelCasa> {
  List<Map<String, dynamic>> casas = [];
  Map<String, dynamic>? casa;
  List<Map<String, dynamic>> itens = [], equipe = [];
  int nCheck = 0;
  Duration dif = Duration.zero;
  bool carregando = true, negado = false, avisar = true;
  Timer? t;
  Set<dynamic>? vistos;
  String? novo;
  final cod = TextEditingController();
  // config
  bool cAtivo = false, cAvisar = true;
  final cTitulo = TextEditingController(), cLimite = TextEditingController();
  String cIcone = '🎁', cOnde = 'Recepção';
  int cPrazo = 15;
  Set<int> cDias = {4, 5, 6};
  TimeOfDay cIni = const TimeOfDay(hour: 22, minute: 0), cFim = const TimeOfDay(hour: 4, minute: 0);
  bool salvando = false;

  @override
  void initState() { super.initState(); iniciar(); }

  @override
  void dispose() { t?.cancel(); super.dispose(); }

  TimeOfDay _t(dynamic s, TimeOfDay padrao) {
    final p = '${s ?? ''}'.split(':');
    if (p.length < 2) return padrao;
    return TimeOfDay(hour: int.tryParse(p[0]) ?? padrao.hour, minute: int.tryParse(p[1]) ?? padrao.minute);
  }

  String _fmt(TimeOfDay x) => '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';

  Future<void> iniciar() async {
    try {
      casas = _lista(await sb.rpc('minhas_casas'));
      if (casas.isEmpty) { setState(() { negado = true; carregando = false; }); return; }
      casa = casas.firstWhere((c) => '${c['id']}' == widget.casaId, orElse: () => casas.first);
      await trocar();
      t = Timer.periodic(const Duration(seconds: 15), (_) => carregar());
    } catch (_) { if (mounted) setState(() { negado = true; carregando = false; }); }
  }

  Future<void> trocar() async {
    vistos = null; novo = null;
    await carregar();
    try {
      final inf = _lista(await sb.rpc('lugar_brinde_info', params: {'p_lugar': casa!['id']}));
      final i = inf.isNotEmpty ? inf.first : <String, dynamic>{};
      cAtivo = i['ativo'] == true;
      cTitulo.text = '${i['titulo'] ?? 'Coquetel de boas-vindas'}';
      cIcone = '${i['icone'] ?? '🎁'}';
      cDias = ((i['dias'] as List?) ?? [4, 5, 6]).map((e) => (e as num).toInt()).toSet();
      cIni = _t(i['hora_ini'], const TimeOfDay(hour: 22, minute: 0));
      cFim = _t(i['hora_fim'], const TimeOfDay(hour: 4, minute: 0));
      cPrazo = (i['prazo_min'] as num?)?.toInt() ?? 15;
      cOnde = '${i['onde'] ?? 'Recepção'}';
      cLimite.text = i['limite_noite'] == null ? '' : '${i['limite_noite']}';
      cAvisar = i['avisar'] != false; avisar = cAvisar;
    } catch (_) {}
    try { equipe = _lista(await sb.rpc('casa_equipe', params: {'p_lugar': casa!['id']})); } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> carregar() async {
    if (casa == null) return;
    try {
      final r = await Future.wait([sb.rpc('casa_painel', params: {'p_lugar': casa!['id']}), sb.rpc('casa_checkins_noite', params: {'p_lugar': casa!['id']})]);
      itens = _lista(r[0]);
      nCheck = (r[1] is num) ? (r[1] as num).toInt() : 0;
      if (itens.isNotEmpty) { final a = DateTime.tryParse('${itens.first['agora'] ?? ''}'); if (a != null) dif = a.difference(DateTime.now()); }
      if (vistos != null) {
        final novos = itens.where((b) => !vistos!.contains(b['id'])).toList();
        if (novos.isNotEmpty) { final b = novos.first; novo = '${b['apelido']} fez check-in às ${_hora(b['criado_em'])} · brinde ${b['codigo']}${novos.length > 1 ? ' (+${novos.length - 1})' : ''}'; }
      }
      vistos = itens.map((b) => b['id']).toSet();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> entregar(Map<String, dynamic> b) async {
    try {
      final r = await sb.rpc('casa_entregar', params: {'p_brinde': b['id']});
      if (mounted) aviso(context, '$r — ${b['apelido']}');
      carregar();
    } catch (e) { if (mounted) aviso(context, '${e is Exception ? e.toString().replaceAll('Exception: ', '') : 'Não foi possível entregar.'}'); }
  }

  Future<void> salvar() async {
    final titulo = cTitulo.text.trim();
    if (titulo.length < 2) { aviso(context, 'Escreva o que o membro ganha.'); return; }
    if (cDias.isEmpty) { aviso(context, 'Marque pelo menos um dia.'); return; }
    setState(() => salvando = true);
    try {
      final lim = int.tryParse(cLimite.text.trim());
      await sb.rpc('casa_salvar_brinde', params: {'p_lugar': casa!['id'], 'p_ativo': cAtivo, 'p_titulo': titulo, 'p_icone': cIcone, 'p_dias': cDias.toList()..sort(), 'p_hora_ini': _fmt(cIni), 'p_hora_fim': _fmt(cFim), 'p_prazo_min': cPrazo, 'p_onde': cOnde, 'p_limite_noite': (lim != null && lim > 0) ? lim : null, 'p_avisar': cAvisar});
      avisar = cAvisar;
      if (mounted) aviso(context, 'Brinde salvo ✓${cAtivo ? '' : ' (está desligado)'}');
    } catch (e) { if (mounted) aviso(context, 'Não foi possível salvar.'); }
    if (mounted) setState(() => salvando = false);
  }

  Widget _chip(String t, bool sel, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 6, bottom: 6),
        child: ChoiceChip(label: Text(t), selected: sel, onSelected: (_) => f(), selectedColor: const Color(0x33D6B26E), side: BorderSide(color: sel ? ouro : linha), backgroundColor: cartao),
      );

  Widget _rot(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 6), child: Text(t, style: const TextStyle(color: suave, fontSize: 13)));

  @override
  Widget build(BuildContext context) {
    if (carregando) return Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Painel da casa')), body: const Center(child: CircularProgressIndicator(color: ouro)));
    if (negado) return Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Painel da casa')), body: const Padding(padding: EdgeInsets.all(24), child: Text('Esta tela é só para a equipe das casas parceiras. Se você trabalha numa casa parceira, peça para a administração incluir você.', style: TextStyle(color: suave))));
    final agora = DateTime.now().add(dif);
    final q = cod.text.trim().toUpperCase().replaceFirst(RegExp(r'^CL-?'), '');
    final vis = itens.where((b) => q.isEmpty || '${b['codigo']}'.replaceFirst('CL-', '').contains(q)).toList();
    final nEnt = itens.where((b) => b['entregue_em'] != null).length;
    final nPrazo = itens.where((b) => b['entregue_em'] == null && (DateTime.tryParse('${b['expira_em']}')?.isAfter(agora) ?? false)).length;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text('${casa!['nome']} · hoje')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        if (casas.length > 1)
          DropdownButton<String>(
            isExpanded: true, value: '${casa!['id']}', dropdownColor: cartao2,
            items: [for (final c in casas) DropdownMenuItem(value: '${c['id']}', child: Text('${c['nome']}${c['cidade'] != null ? ' · ${c['cidade']}' : ''}'))],
            onChanged: (v) async { casa = casas.firstWhere((c) => '${c['id']}' == v); setState(() => carregando = true); await trocar(); },
          ),
        if (novo != null)
          Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF221C12), borderRadius: BorderRadius.circular(12), border: Border.all(color: ouro)), child: Row(children: [const Text('🔔 ', style: TextStyle(fontSize: 22)), Expanded(child: Text(novo!)), IconButton(onPressed: () => setState(() => novo = null), icon: const Icon(Icons.close, size: 18))])),
        Row(children: [for (final p in [['$nCheck', 'check-ins'], ['$nEnt', 'entregues'], ['$nPrazo', 'no prazo agora']]) Expanded(child: Container(margin: const EdgeInsets.all(3), padding: const EdgeInsets.symmetric(vertical: 12), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)), child: Column(children: [Text(p[0], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ouro)), Text(p[1], style: const TextStyle(color: suave, fontSize: 12))])))]),
        const SizedBox(height: 8),
        TextField(controller: cod, onChanged: (_) => setState(() {}), maxLength: 10, decoration: const InputDecoration(counterText: '', prefixIcon: Icon(Icons.search), hintText: 'Digite o código do brinde (ex.: 7K42)')),
        if (vis.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(q.isNotEmpty ? 'Nenhum brinde com esse código hoje.' : 'Ninguém ganhou brinde nesta noite ainda.', style: const TextStyle(color: suave))),
        for (final b in vis)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: Row(children: [
              Text(b['tipo'] == 'casal' ? '💑' : (b['tipo'] == 'solteira' ? '💃' : '🕺'), style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${b['apelido']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${b['tipo'] == 'casal' ? 'Casal' : (b['tipo'] == 'solteira' ? 'Solteira' : 'Solteiro')} · check-in ${_hora(b['criado_em'])}', style: const TextStyle(color: suave, fontSize: 12)),
                Text('${b['codigo']}', style: const TextStyle(color: ouro, fontWeight: FontWeight.w800, letterSpacing: 2)),
              ])),
              Builder(builder: (_) {
                final exp = DateTime.tryParse('${b['expira_em']}');
                final falta = exp == null ? Duration.zero : exp.difference(agora);
                if (b['entregue_em'] != null) return Text('✓ Entregue ${_hora(b['entregue_em'])}', style: const TextStyle(color: Color(0xFF51B36A), fontSize: 12));
                if (falta.inSeconds <= 0) return const Text('⌛ Prazo vencido', style: TextStyle(color: suave, fontSize: 12));
                return Column(children: [FilledButton(onPressed: () => entregar(b), child: Text('${b['icone'] ?? '🎁'} Entregar')), Text('faltam ${falta.inMinutes + 1} min', style: const TextStyle(color: suave, fontSize: 11))]);
              }),
            ]),
          ),
        const Padding(padding: EdgeInsets.fromLTRB(0, 22, 0, 4), child: Text('BRINDE DO CHECK-IN', style: TextStyle(color: ouro, fontWeight: FontWeight.w700, letterSpacing: 1.2))),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Brinde ligado', style: TextStyle(fontWeight: FontWeight.w700)), value: cAtivo, onChanged: (v) => setState(() => cAtivo = v), activeColor: ouro),
            _rot('O que o membro ganha'),
            TextField(controller: cTitulo, maxLength: 60, decoration: const InputDecoration(counterText: '', hintText: 'Ex.: Coquetel de boas-vindas')),
            _rot('Ícone'),
            Wrap(children: [for (final i in ['🎁', '🍹', '🍺', '🥂', '🍾', '🎟️']) _chip(i, cIcone == i, () => setState(() => cIcone = i))]),
            _rot('Dias'),
            Wrap(children: [for (var n = 0; n < 7; n++) _chip(_dias[n], cDias.contains(n), () => setState(() { if (!cDias.remove(n)) cDias.add(n); }))]),
            _rot('Horário (pode passar da meia-noite)'),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () async { final x = await showTimePicker(context: context, initialTime: cIni); if (x != null) setState(() => cIni = x); }, child: Text('Das ${_fmt(cIni)}'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () async { final x = await showTimePicker(context: context, initialTime: cFim); if (x != null) setState(() => cFim = x); }, child: Text('Até ${_fmt(cFim)}'))),
            ]),
            _rot('Prazo para retirar depois do check-in'),
            Wrap(children: [for (final p in [[10, '10 min'], [15, '15 min'], [30, '30 min'], [60, '1 hora']]) _chip('${p[1]}', cPrazo == p[0], () => setState(() => cPrazo = p[0] as int))]),
            _rot('Onde retira'),
            Wrap(children: [for (final o in ['Recepção', 'Bar', 'Caixa']) _chip(o, cOnde == o, () => setState(() => cOnde = o))]),
            _rot('Limite de brindes por noite (em branco = sem limite)'),
            TextField(controller: cLimite, keyboardType: TextInputType.number),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('🔔 Avisar aqui a cada brinde novo', style: TextStyle(fontSize: 14)), value: cAvisar, onChanged: (v) => setState(() => cAvisar = v), activeColor: ouro),
            const SizedBox(height: 6),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: salvando ? null : salvar, child: Text(salvando ? 'Salvando…' : 'Salvar brinde'))),
          ]),
        ),
        const Padding(padding: EdgeInsets.fromLTRB(0, 22, 0, 4), child: Text('EQUIPE DA CASA', style: TextStyle(color: ouro, fontWeight: FontWeight.w700, letterSpacing: 1.2))),
        if (equipe.isEmpty) const Text('Ninguém da equipe ainda.', style: TextStyle(color: suave)),
        for (final m in equipe) ListTile(contentPadding: EdgeInsets.zero, title: Text('${m['apelido']} · nº ${m['numero']}')),
        const SizedBox(height: 8),
        const Text('A lista atualiza sozinha. Para incluir ou tirar alguém da equipe, use a administração no site.', style: TextStyle(color: suave, fontSize: 12)),
      ]),
    );
  }
}
