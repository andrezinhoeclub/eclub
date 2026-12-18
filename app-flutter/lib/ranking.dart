// Ranking: fotos e membros mais curtidos (semana, mês, sempre).
import 'package:flutter/material.dart';
import 'comum.dart';
import 'package:geolocator/geolocator.dart';
import 'social.dart';
import 'radar.dart' show TelaLugar;
import 'lugares.dart' show estrelas;

class Ranking extends StatefulWidget {
  const Ranking({super.key});
  @override
  State<Ranking> createState() => _RankingState();
}

class _RankingState extends State<Ranking> {
  String aba = 'fotos', per = 'semana', tipoF = '';
  bool miniaturas = false, mostrarTopo = false;
  final ctrl = ScrollController();
  final seguindo = <String>{};
  Position? pos;
  bool erroLugares = false;
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;

  @override
  void initState() {
    super.initState();
    ctrl.addListener(() { final v = ctrl.hasClients && ctrl.offset > 420; if (v != mostrarTopo) setState(() => mostrarTopo = v); });
    carregar();
  }

  @override
  void dispose() { ctrl.dispose(); super.dispose(); }

  static const _janela = {'hora': Duration(hours: 6), 'dia': Duration(hours: 24), 'semana': Duration(days: 7), 'mes': Duration(days: 30), 'ano': Duration(days: 365)};
  String get _aPartir {
    final j = _janela[per];
    if (j == null) return '';
    final d = DateTime.now().subtract(j);
    String z(int n) => n.toString().padLeft(2, '0');
    return 'a partir de ${z(d.day)}/${z(d.month)}/${d.year} às ${z(d.hour)}:${z(d.minute)}h';
  }

  Future<void> _seguir(String id) async {
    try { await sb.rpc('alternar_seguir', params: {'p_membro': id}); if (mounted) setState(() { if (!seguindo.add(id)) seguindo.remove(id); }); } catch (_) {}
  }

  Widget _sexo(Map<String, dynamic> f) {
    Widget g(dynamic x) => x == 'M' || x == 'm' ? const Text('♂', style: TextStyle(color: Color(0xFF3B8EDB), fontWeight: FontWeight.w800)) : (x == 'F' || x == 'f' ? const Text('♀', style: TextStyle(color: Color(0xFFE0568F), fontWeight: FontWeight.w800)) : const SizedBox());
    return Row(mainAxisSize: MainAxisSize.min, children: [g(f['sexo_1']), g(f['sexo_2'])]);
  }

  Future<void> carregar() async {
    setState(() => carregando = true);
    if (aba == 'lugares') {
      try {
        try { if (await Geolocator.checkPermission() == LocationPermission.always || await Geolocator.checkPermission() == LocationPermission.whileInUse) pos ??= await Geolocator.getLastKnownPosition(); } catch (_) {}
        final r = await sb.rpc('ranking_lugares', params: {'p_periodo': per}) as List;
        itens = r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) { itens = []; erroLugares = true; }
      if (mounted) setState(() => carregando = false);
      return;
    }
    erroLugares = false;
    try {
      List r;
      try {
        r = (await sb.rpc(aba == 'fotos' ? 'ranking_fotos3' : 'ranking_membros2', params: {'p_periodo': per, 'p_tipo': tipoF.isEmpty ? null : tipoF})) as List;
      } catch (_) {
       try {
        r = (await sb.rpc(aba == 'fotos' ? 'ranking_fotos2' : 'ranking_membros2', params: {'p_periodo': per, 'p_tipo': tipoF.isEmpty ? null : tipoF})) as List;
       } catch (_) {
        r = (await sb.rpc(aba == 'fotos' ? 'ranking_fotos' : 'ranking_membros', params: {'p_periodo': per})) as List;
       }
      }
      itens = r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (aba == 'fotos') {
        final u = await linksFotos(itens.map((e) => e['caminho'] as String?));
        for (final e in itens) { e['_url'] = u[e['caminho']]; }
      }
    } catch (_) { itens = []; }
    if (mounted) setState(() => carregando = false);
  }

  Widget chip(String t, bool sel, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(t), selected: sel, onSelected: (_) => f(), selectedColor: const Color(0x33D6B26E), backgroundColor: cartao, labelStyle: TextStyle(color: sel ? ouro : suave, fontSize: 12)),
      );

  static const _nomePer = {'hora': 'da Hora', 'dia': 'do Dia', 'semana': 'da Semana', 'mes': 'do Mês', 'ano': 'do Ano', 'sempre': 'de Todos os Tempos'};
  static const _tituloPer = {'hora': 'das Últimas Horas', 'dia': 'do Dia', 'semana': 'da Semana', 'mes': 'do Mês', 'ano': 'do Ano', 'sempre': 'de Todos os Tempos'};

  Widget _seg(List<List<String>> ops, String atual, void Function(String) f) => Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Row(children: [
          for (final o in ops)
            Expanded(child: InkWell(
              onTap: () => f(o[0]),
              child: Container(
                height: 42, alignment: Alignment.center,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: atual == o[0] ? ouro : Colors.transparent, width: 3))),
                child: Text(o[1], style: TextStyle(fontSize: 13.5, color: atual == o[0] ? texto : suave, fontWeight: atual == o[0] ? FontWeight.w700 : FontWeight.w500)),
              ),
            )),
        ]),
      );

  Widget _foto(Map<String, dynamic> f) {
    final pos = f['posicao'];
    final quando = f['criado_em'] != null ? DateTime.tryParse('${f['criado_em']}')?.toLocal() : null;
    final dh = quando == null ? '' : '${quando.day.toString().padLeft(2, '0')}/${quando.month.toString().padLeft(2, '0')}/${quando.year} às ${quando.hour.toString().padLeft(2, '0')}:${quando.minute.toString().padLeft(2, '0')}h';
    final id = f['autor'] ?? f['membro'];
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 12), padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFFD98A1F), borderRadius: BorderRadius.circular(8)),
          child: Column(children: [
            Text('TOP $pos . RANKING ${(_nomePer[per] ?? 'GERAL').toUpperCase()}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
            if (dh.isNotEmpty) Text(dh, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoProtegida(caminho: '${f['caminho']}', fit: BoxFit.fitWidth)),
        if ('${f['texto'] ?? ''}'.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${f['texto']}', maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15))),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: InkWell(
            onTap: id == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '$id'))),
            child: Row(children: [
              Avatar(caminho: f['foto_perfil'] as String?, apelido: '${f['apelido'] ?? ''}', tam: 42),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [_sexo(f), const SizedBox(width: 4), Flexible(child: Text('${f['apelido'] ?? ''}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)))]),
                if ('${f['cidade'] ?? ''}'.isNotEmpty || dh.isNotEmpty) Text([if ('${f['cidade'] ?? ''}'.isNotEmpty) '${f['cidade']}', if (dh.isNotEmpty) dh.replaceAll(' às ', ' as ')].join(' · '), style: const TextStyle(color: suave, fontSize: 12)),
              ])),
            ]),
          )),
          if (id != null && '$id' != sb.auth.currentUser?.id)
            FilledButton(
              onPressed: () => _seguir('$id'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 14), backgroundColor: seguindo.contains('$id') ? cartao2 : null),
              child: Text(seguindo.contains('$id') ? 'seguindo' : 'seguir', style: const TextStyle(fontSize: 13)),
            ),
        ]),
        const SizedBox(height: 6),
        Text([if (f['comentarios'] != null) '${f['comentarios']} ${f['comentarios'] == 1 ? 'comentário' : 'comentários'}', '${f['curtidas']} ${(f['curtidas'] ?? 0) == 1 ? 'voto' : 'votos'}'].join('  •  '), style: const TextStyle(color: suave, fontSize: 12.5)),
      ]),
    );
  }

  String _dist(Map<String, dynamic> l) {
    final p = pos;
    final la = (l['lat'] as num?)?.toDouble(), ln = (l['lng'] as num?)?.toDouble();
    if (p == null || la == null || ln == null) return '';
    final km = Geolocator.distanceBetween(p.latitude, p.longitude, la, ln) / 1000;
    return '${km.round()} km de distância';
  }

  static const _rot = ['', 'Fraco', 'Regular', 'Bom', 'Ótimo', 'Fantástico'];

  Widget _lugar(Map<String, dynamic> l) {
    final capa = (l['foto'] == null || '${l['foto']}'.isEmpty) ? null : sb.storage.from('eventos').getPublicUrl('${l['foto']}');
    final m = (l['media'] as num?)?.toDouble() ?? 0;
    final rot = _rot[m.round().clamp(0, 5)];
    final d = _dist(l);
    final fim = DateTime.tryParse('${l['ultimo_checkin']}')?.toLocal();
    final dt = fim == null ? '' : ' em ${fim.day.toString().padLeft(2, '0')}/${fim.month.toString().padLeft(2, '0')}/${fim.year}';
    final end = [if ('${l['endereco'] ?? ''}'.isNotEmpty) '${l['endereco']}', if ('${l['cidade'] ?? ''}'.isNotEmpty) '${l['cidade']}', if ('${l['uf'] ?? ''}'.isNotEmpty) '${l['uf']}', 'Brasil'].join(' - ');
    final n = (l['checkins'] as num?)?.toInt() ?? 0;
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: '${l['id']}'))),
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 12), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 5), alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFD98A1F), borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
            child: Text('TOP ${l['posicao']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
          if (capa != null) ClipRRect(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6)), child: SizedBox(width: double.infinity, height: 90, child: reinv(Image.network(capa, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2))))),
          const SizedBox(height: 8),
          Text('${l['nome']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500)),
          const SizedBox(height: 2),
          Row(children: [
            Text(estrelas(m), style: const TextStyle(color: Color(0xFFF2B01E), fontSize: 16)),
            const SizedBox(width: 6),
            Text(m == 0 ? 'sem avaliações' : '$rot (${l['total'] ?? 0})', style: const TextStyle(color: suave, fontSize: 12.5)),
          ]),
          if (d.isNotEmpty) Text('📍 $d', style: const TextStyle(color: Color(0xFF2E9E5B), fontSize: 12.5)),
          const SizedBox(height: 2),
          Text(end, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: cartao2, borderRadius: BorderRadius.circular(14)), child: Text('$n ${n == 1 ? 'Check-in' : 'Check-ins'}$dt', style: const TextStyle(fontSize: 12.5))),
        ]),
      ),
    );
  }

  Widget _criterios() => Container(
        margin: const EdgeInsets.fromLTRB(10, 4, 10, 12), padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('📊 Ranking de Lugares:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
          SizedBox(height: 8),
          Text.rich(TextSpan(children: [TextSpan(text: 'Critério de Seleção: ', style: TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: 'concorrem os lugares que tiveram check-ins no período escolhido.')]), style: TextStyle(color: suave, fontSize: 13)),
          SizedBox(height: 6),
          Text.rich(TextSpan(children: [TextSpan(text: 'Critério de Ordenação: ', style: TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: 'maior quantidade de check-ins; em caso de empate, a melhor nota média e depois o check-in mais recente.')]), style: TextStyle(color: suave, fontSize: 13)),
          SizedBox(height: 6),
          Text('A distância só aparece quando a localização do celular está liberada.', style: TextStyle(color: suave, fontSize: 13)),
        ]),
      );

  Widget _mini(Map<String, dynamic> f) {
    final id = f['autor'] ?? f['membro'];
    return InkWell(
      onTap: id == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '$id'))),
      child: Stack(fit: StackFit.expand, children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoProtegida(caminho: '${f['caminho']}', fit: BoxFit.cover)),
        Positioned(left: 4, top: 4, child: Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFD98A1F), borderRadius: BorderRadius.circular(6)), child: Text('${f['posicao']}º', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)))),
        Positioned(left: 4, right: 4, bottom: 4, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: Text('${f['apelido'] ?? ''} · ${f['curtidas']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11)))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vis = itens;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('★ RANKING TOP CL', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
      body: Stack(children: [
        ListView(controller: ctrl, padding: const EdgeInsets.only(top: 10, bottom: 24), children: [
          _seg(const [['fotos', '📷 Fotos'], ['membros', '👤 Membros'], ['lugares', '📍 Lugares']], aba, (v) { aba = v; carregar(); }),
          if (aba == 'fotos') _seg(const [['', 'Todos'], ['casal', 'Casais'], ['solteiro', 'Homens'], ['solteira', 'Mulheres']], tipoF, (v) { tipoF = v; carregar(); }),
          _seg(const [['hora', 'da hora'], ['dia', 'do dia'], ['semana', 'semana'], ['mes', 'do mês'], ['ano', 'do ano']], per, (v) { per = v; carregar(); }),
          if (aba == 'fotos') _seg([['amp', 'ampliadas'], ['min', 'miniaturas']], miniaturas ? 'min' : 'amp', (v) => setState(() => miniaturas = v == 'min')),
          Padding(padding: const EdgeInsets.only(top: 14, bottom: 2), child: Text(aba == 'fotos' ? 'TOP Fotos ${_tituloPer[per]}' : aba == 'lugares' ? 'TOP Lugares ${_tituloPer[per]}' : 'TOP Membros ${_tituloPer[per]}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500))),
          if (_aPartir.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_aPartir, textAlign: TextAlign.center, style: const TextStyle(color: suave, fontSize: 12))),
          if (carregando)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: ouro)))
          else if (vis.isEmpty)
            Padding(padding: const EdgeInsets.all(40), child: Center(child: Text('${aba == 'lugares' ? (erroLugares ? 'Não foi possível carregar os lugares.' : 'Ainda não há check-ins neste período.') : 'Ainda não há votos neste período.'}', style: const TextStyle(color: suave))))
          else if (aba == 'lugares')
            ...[for (final l in vis) _lugar(l), _criterios()]
          else if (aba == 'fotos' && miniaturas)
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 3, mainAxisSpacing: 6, crossAxisSpacing: 6, children: [for (final f in vis) if (f['_url'] != null) _mini(f)]))
          else if (aba == 'fotos')
            ...[for (final f in vis) if (f['_url'] != null) _foto(f)]
          else
            for (final m in vis) ...[
              ListTile(leading: CircleAvatar(backgroundColor: cartao2, child: Text('${m['posicao']}', style: const TextStyle(color: ouro))), title: Text('${m['apelido']}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${m['curtidas']} votos', style: const TextStyle(color: suave))),
              const Divider(height: 1, color: linha),
            ],
        ]),
        if (mostrarTopo)
          Positioned(left: 8, right: 8, top: 6, child: Material(
            color: const Color(0xFF2B7A99), borderRadius: BorderRadius.circular(10), elevation: 4,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => ctrl.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: Row(children: [
                const Text('🏅', style: TextStyle(fontSize: 22)), const SizedBox(width: 10),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('RANKING TOP CL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)), Text('Postagens Mais Votadas', style: TextStyle(color: Colors.white70, fontSize: 11))])),
                const Text('TOPO ⌃', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
              ])),
            ),
          )),
      ]),
    );
  }
}
