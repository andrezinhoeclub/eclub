// Ranking: fotos e membros mais curtidos (semana, mês, sempre).
import 'package:flutter/material.dart';
import 'comum.dart';
import 'social.dart';

class Ranking extends StatefulWidget {
  const Ranking({super.key});
  @override
  State<Ranking> createState() => _RankingState();
}

class _RankingState extends State<Ranking> {
  String aba = 'fotos', per = 'semana', tipoF = '';
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() => carregando = true);
    try {
      List r;
      try {
        r = (await sb.rpc(aba == 'fotos' ? 'ranking_fotos2' : 'ranking_membros2', params: {'p_periodo': per, 'p_tipo': tipoF.isEmpty ? null : tipoF})) as List;
      } catch (_) {
        r = (await sb.rpc(aba == 'fotos' ? 'ranking_fotos' : 'ranking_membros', params: {'p_periodo': per})) as List;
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
        InkWell(
          onTap: id == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '$id'))),
          child: Row(children: [
            Expanded(child: Text('${f['apelido'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            Text('${f['curtidas']} ${(f['curtidas'] ?? 0) == 1 ? 'voto' : 'votos'}', style: const TextStyle(color: suave, fontSize: 13)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vis = itens;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('★ RANKING TOP CL', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
      body: Column(children: [
        const SizedBox(height: 10),
        _seg(const [['fotos', '📷 Fotos'], ['membros', '👤 Membros']], aba, (v) { aba = v; carregar(); }),
        if (aba == 'fotos') _seg(const [['', 'Todos'], ['casal', 'Casais'], ['solteiro', 'Homens'], ['solteira', 'Mulheres']], tipoF, (v) { tipoF = v; carregar(); }),
        _seg(const [['hora', 'da hora'], ['dia', 'do dia'], ['semana', 'semana'], ['mes', 'do mês'], ['ano', 'do ano']], per, (v) { per = v; carregar(); }),
        Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(aba == 'fotos' ? 'TOP Fotos ${_nomePer[per]}' : 'TOP Membros ${_nomePer[per]}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500))),
        Expanded(
          child: carregando
              ? const Center(child: CircularProgressIndicator(color: ouro))
              : vis.isEmpty
                  ? const Center(child: Text('Ainda não há curtidas neste período.', style: TextStyle(color: suave)))
                  : aba == 'fotos'
                      ? ListView(padding: const EdgeInsets.only(bottom: 24), children: [for (final f in vis) if (f['_url'] != null) _foto(f)])
                      : ListView.separated(
                          itemCount: vis.length,
                          separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
                          itemBuilder: (c, i) {
                            final m = vis[i];
                            return ListTile(leading: CircleAvatar(backgroundColor: cartao2, child: Text('${m['posicao']}', style: const TextStyle(color: ouro))), title: Text('${m['apelido']}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${m['curtidas']} votos', style: const TextStyle(color: suave)));
                          },
                        ),
        ),
      ]),
    );
  }
}
