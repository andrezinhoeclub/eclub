// Radar (pessoas perto de você) e tela do Lugar, no app nativo.
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'chat.dart';
import 'casas.dart';
import 'comum.dart';
import 'lugares.dart' show avaliarLugar, estrelas;
import 'social.dart';

String _km(num n) => '${n.toStringAsFixed(1).replaceAll('.', ',')} km';
String _icone(String? t) => t == 'casal' ? '💑' : t == 'solteira' ? '👩' : '👨';
const _afim = {'Sexo': '😈', 'Barzinho': '🍺', 'Balada': '🎵'};

Future<Position?> _posicao(BuildContext c) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) { if (c.mounted) aviso(c, 'Ligue o GPS do celular.'); return null; }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) { if (c.mounted) aviso(c, 'Permita o acesso à localização.'); return null; }
    return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)));
  } catch (_) {
    if (c.mounted) aviso(c, 'Não consegui pegar o GPS agora.');
    return null;
  }
}

class Radar extends StatefulWidget {
  const Radar({super.key});
  @override
  State<Radar> createState() => _RadarState();
}

class _RadarState extends State<Radar> {
  bool carregando = true, ativo = false, invisivel = false;
  String? lugarId, lugarNome, tipo, filtro;
  List<Map<String, dynamic>> gente = [];
  String? erro;

  @override
  void initState() { super.initState(); iniciar(); }

  Future<void> iniciar() async {
    setState(() { carregando = true; erro = null; });
    try {
      final c = await sb.rpc('radar_minha_config');
      final m = (c is List && c.isNotEmpty) ? Map<String, dynamic>.from(c.first as Map) : <String, dynamic>{};
      ativo = m['ativo'] == true;
      invisivel = m['invisivel'] == true;
      lugarId = m['checkin_lugar'] == null ? null : '${m['checkin_lugar']}';
      lugarNome = m['checkin_nome'] as String?;
      if (ativo) { await carregar(); atualizarLocal(silencioso: true); }
    } catch (e) { erro = 'Não foi possível carregar o Radar.'; }
    if (mounted) setState(() => carregando = false);
  }

  Future<bool> atualizarLocal({bool silencioso = false}) async {
    final p = await _posicao(context);
    if (p == null) return false;
    try {
      await sb.rpc('radar_atualizar_local', params: {'p_lat': p.latitude, 'p_lng': p.longitude, 'p_precisao': p.accuracy.round(), 'p_cidade': null, 'p_uf': null});
      if (silencioso) carregar();
      return true;
    } catch (_) {
      if (!silencioso && mounted) aviso(context, 'Não foi possível atualizar sua localização.');
      return false;
    }
  }

  Future<void> carregar() async {
    try {
      final r = await sb.rpc('radar_grade', params: {'p_tipo': tipo, 'p_filtro': filtro, 'p_modo': 'proximos'});
      final l = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final fotos = await linksFotos(l.map((e) => e['foto_perfil'] as String?));
      for (final e in l) { e['_url'] = fotos[e['foto_perfil']]; }
      if (mounted) setState(() => gente = l);
    } catch (e) { if (mounted) setState(() => erro = 'Não foi possível listar as pessoas.'); }
  }

  Future<void> ligar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: cartao,
        title: const Text('Ligar o Radar'),
        content: const Text('Sua localização aproximada fica visível como distância (km) para outros membros enquanto o Radar estiver ligado. Você pode ficar invisível ou desligar quando quiser, e sua localização é apagada ao desligar.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Agora não')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ligar'))],
      ),
    );
    if (ok != true) return;
    if (await atualizarLocal()) iniciar();
  }

  Future<void> desligar() async {
    try { await sb.rpc('radar_desligar'); if (mounted) aviso(context, 'Radar desligado. Sua localização foi apagada.'); } catch (_) {}
    iniciar();
  }

  Future<void> alternarInvisivel() async {
    try {
      final c = await sb.rpc('radar_minha_config');
      final m = (c is List && c.isNotEmpty) ? Map<String, dynamic>.from(c.first as Map) : <String, dynamic>{};
      final esconder = (m['esconder_de'] as List?)?.map((e) => '$e').toList() ?? <String>[];
      await sb.rpc('radar_salvar', params: {'p_invisivel': !invisivel, 'p_esconder': esconder});
      if (mounted) aviso(context, !invisivel ? 'Você está invisível no Radar.' : 'Você voltou a aparecer no Radar.');
    } catch (_) { if (mounted) aviso(context, 'Não foi possível mudar agora.'); }
    iniciar();
  }

  Widget chip(String t, bool sel, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(t), selected: sel, onSelected: (_) => f(), selectedColor: const Color(0x33D6B26E), backgroundColor: cartao, labelStyle: TextStyle(color: sel ? ouro : suave, fontSize: 12)),
      );

  @override
  Widget build(BuildContext context) {
    if (carregando) return const Center(child: CircularProgressIndicator(color: ouro));
    if (!ativo) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Radar', style: TextStyle(fontSize: 22, color: ouro)),
            const SizedBox(height: 8),
            Text(erro ?? 'Veja quem da comunidade está perto de você. Só aparece quem também liga o Radar.', textAlign: TextAlign.center, style: const TextStyle(color: suave)),
            const SizedBox(height: 16),
            FilledButton(onPressed: ligar, child: const Text('Ligar o Radar')),
          ]),
        ),
      );
    }
    return RefreshIndicator(
      color: ouro,
      onRefresh: () async { await atualizarLocal(); await carregar(); },
      child: ListView(padding: const EdgeInsets.all(10), children: [
        if (lugarId != null)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: Row(children: [
              Expanded(child: GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: lugarId!))), child: Text('📍 Você está no ${lugarNome ?? 'lugar'}', style: const TextStyle(color: ouro, fontWeight: FontWeight.bold)))),
              TextButton(onPressed: () async { await sb.rpc('fazer_checkout'); if (mounted) aviso(context, 'Check-out feito ✓'); iniciar(); }, child: const Text('Check-out')),
            ]),
          ),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          chip('Todos', tipo == null, () { tipo = null; carregar(); }),
          chip('Casais', tipo == 'casal', () { tipo = tipo == 'casal' ? null : 'casal'; carregar(); }),
          chip('Mulheres', tipo == 'solteira', () { tipo = tipo == 'solteira' ? null : 'solteira'; carregar(); }),
          chip('Homens', tipo == 'solteiro', () { tipo = tipo == 'solteiro' ? null : 'solteiro'; carregar(); }),
        ])),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final f in _afim.entries) chip('${f.value} ${f.key}', filtro == f.key, () { filtro = filtro == f.key ? null : f.key; carregar(); }),
        ])),
        const SizedBox(height: 8),
        if (gente.isEmpty)
          const Padding(padding: EdgeInsets.all(30), child: Text('Ninguém com o Radar ligado perto de você agora. Volte mais tarde!', textAlign: TextAlign.center, style: TextStyle(color: suave)))
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: gente.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 10, childAspectRatio: 0.72),
            itemBuilder: (_, i) => _Pessoa(p: gente[i]),
          ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(onPressed: alternarInvisivel, child: Text(invisivel ? 'Voltar a aparecer' : '👻 Ficar invisível', style: const TextStyle(color: suave))),
          TextButton(onPressed: desligar, child: const Text('Desligar Radar', style: TextStyle(color: suave))),
        ]),
      ]),
    );
  }
}

class _Pessoa extends StatelessWidget {
  final Map<String, dynamic> p;
  const _Pessoa({required this.p});
  @override
  Widget build(BuildContext context) {
    final url = p['_url'] as String?;
    final dist = p['distancia_km'];
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['membro']}'))),
      child: Column(children: [
        Expanded(
          child: Stack(children: [
            Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: url != null ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2)) : Container(color: cartao2, alignment: Alignment.center, child: Text(_icone(p['tipo'] as String?), style: const TextStyle(fontSize: 32))))),
            if (p['a_fim'] != null) Positioned(top: 4, right: 4, child: Text(_afim['${p['a_fim']}'] ?? '🔥', style: const TextStyle(fontSize: 16))),
            if (p['viagem'] == true) const Positioned(top: 4, left: 4, child: Text('✈️', style: TextStyle(fontSize: 16))),
          ]),
        ),
        const SizedBox(height: 4),
        Text('${p['apelido']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        Text('${p['checkin_lugar'] != null ? '📍 ' : ''}${dist is num ? _km(dist) : ''}', style: const TextStyle(color: suave, fontSize: 11)),
        if (p['checkin_nome'] != null) Text('${p['checkin_nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ouro, fontSize: 10)),
      ]),
    );
  }
}

class TelaLugar extends StatefulWidget {
  final String id;
  const TelaLugar({super.key, required this.id});
  @override
  State<TelaLugar> createState() => _TelaLugarState();
}

class _TelaLugarState extends State<TelaLugar> {
  Map<String, dynamic>? l;
  List<Map<String, dynamic>> quem = [];
  List<Map<String, dynamic>> avals = [];
  bool carregando = true, fazendo = false;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final r = await sb.rpc('lugar_detalhe', params: {'p_lugar': widget.id});
      l = (r is List && r.isNotEmpty) ? Map<String, dynamic>.from(r.first as Map) : null;
      try { avals = ((await sb.rpc('avaliacoes_do_lugar', params: {'p_lugar': widget.id, 'p_antes': null})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) {}
      final q = await sb.rpc('quem_esteve_no_lugar', params: {'p_lugar': widget.id});
      quem = (q as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final fotos = await linksFotos(quem.map((e) => e['foto_perfil'] as String?));
      for (final e in quem) { e['_url'] = fotos[e['foto_perfil']]; }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> checkin() async {
    setState(() => fazendo = true);
    final p = await _posicao(context);
    if (p != null) {
      try {
        final r = await sb.rpc('fazer_checkin', params: {'p_lugar': widget.id, 'p_lat': p.latitude, 'p_lng': p.longitude, 'p_precisao': p.accuracy.round(), 'p_visivel': 'feed', 'p_evento': null});
        final x = (r is List && r.isNotEmpty) ? r.first : r;
        if (mounted) aviso(context, '${(x is Map ? x['mensagem'] : null) ?? (x is Map && x['ok'] == true ? 'Check-in feito ✓' : 'Não foi possível fazer o check-in.')}');
        carregar();
        if (x is Map && x['ok'] == true && mounted) await mostrarBrinde(context, widget.id);
      } catch (_) { if (mounted) aviso(context, 'Não foi possível fazer o check-in.'); }
    }
    if (mounted) setState(() => fazendo = false);
  }


  @override
  Widget build(BuildContext context) {
    final d = l;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(d?['nome'] ?? 'Lugar')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : d == null
              ? const Center(child: Text('Lugar não encontrado.', style: TextStyle(color: suave)))
              : ListView(padding: const EdgeInsets.all(14), children: [
                  Text('${d['nome']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('${estrelas(d['media'] as num?)}  ${(d['total'] ?? 0) == 0 ? 'Ainda sem avaliações' : '${d['total']} avaliações'}', style: const TextStyle(color: ouro)),
                  const SizedBox(height: 6),
                  Text([d['endereco'], d['cidade'] != null ? '${d['cidade']}${d['uf'] != null ? ' - ${d['uf']}' : ''}' : null].where((e) => e != null && '$e'.isNotEmpty).join(', '), style: const TextStyle(color: suave)),
                  if ((d['sobre'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${d['sobre']}')),
                  if ((d['funcionamento'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('🕒 ${d['funcionamento']}', style: const TextStyle(color: suave))),
                  Row(children: [
                    TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent([d['nome'], d['endereco'], d['cidade'], d['uf']].where((e) => e != null).join(', '))}'), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.map_outlined, color: ouro), label: const Text('Abrir no mapa'),
                    ),
                    if ((d['eventos_futuros'] ?? 0) != 0) Text('🎉 ${d['eventos_futuros']} evento(s)', style: const TextStyle(color: suave)),
                  ]),
                  const SizedBox(height: 6),
                  SeloParceira(lugarId: widget.id),
                  FilledButton(onPressed: fazendo ? null : checkin, child: Text(fazendo ? 'Verificando…' : 'Fazer check-in aqui')),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () async { if (await avaliarLugar(context, widget.id, d)) carregar(); }, child: Text(d['minha_nota'] != null ? '⭐ Editar minha avaliação' : '⭐ Avaliar este lugar')),
                  if (avals.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Avaliações', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                    for (final a in avals) ListTile(contentPadding: EdgeInsets.zero, leading: Avatar(caminho: a['foto_perfil'] as String?, apelido: '${a['apelido'] ?? ''}'), title: Text('${a['apelido'] ?? ''}  ${estrelas(a['nota'] as num?)}'), subtitle: Text('${(a['texto'] ?? '').toString()}', style: const TextStyle(color: suave, fontSize: 13))),
                  ],
                  const SizedBox(height: 16),
                  Text(quem.isEmpty ? 'Ninguém da comunidade marcou presença aqui ainda' : '${quem.length} ${quem.length == 1 ? 'perfil já esteve' : 'perfis já estiveram'} aqui', style: const TextStyle(color: ouro)),
                  for (final p in quem)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}'),
                      title: Text('${p['apelido']}'),
                      subtitle: Text('${tempo(p['quando'] as String?)}${p['cidade'] != null ? ' · ${p['cidade']}' : ''}', style: const TextStyle(color: suave, fontSize: 12)),
                    ),
                ]),
    );
  }
}
