// Ranking: fotos e membros mais curtidos (semana, mês, sempre).
import 'package:flutter/material.dart';
import 'comum.dart';

class Ranking extends StatefulWidget {
  const Ranking({super.key});
  @override
  State<Ranking> createState() => _RankingState();
}

class _RankingState extends State<Ranking> {
  String aba = 'fotos', per = 'semana';
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() => carregando = true);
    try {
      final r = await sb.rpc(aba == 'fotos' ? 'ranking_fotos' : 'ranking_membros', params: {'p_periodo': per});
      itens = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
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

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Ranking')),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: Row(children: [chip('Fotos', aba == 'fotos', () { aba = 'fotos'; carregar(); }), chip('Membros', aba == 'membros', () { aba = 'membros'; carregar(); })])),
          Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 4), child: Row(children: [chip('Semana', per == 'semana', () { per = 'semana'; carregar(); }), chip('Mês', per == 'mes', () { per = 'mes'; carregar(); }), chip('Sempre', per == 'sempre', () { per = 'sempre'; carregar(); })])),
          Expanded(
            child: carregando
                ? const Center(child: CircularProgressIndicator(color: ouro))
                : itens.isEmpty
                    ? const Center(child: Text('Ainda não há curtidas neste período.', style: TextStyle(color: suave)))
                    : aba == 'fotos'
                        ? GridView.builder(
                            padding: const EdgeInsets.all(8),
                            itemCount: itens.length,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: 0.85),
                            itemBuilder: (c, i) {
                              final f = itens[i];
                              if (f['_url'] == null) return const SizedBox();
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Stack(fit: StackFit.expand, children: [
                                  FotoProtegida(caminho: '${f['caminho']}'),
                                  Positioned(top: 6, left: 6, child: CircleAvatar(radius: 12, backgroundColor: Colors.black87, child: Text('${f['posicao']}', style: const TextStyle(fontSize: 11, color: ouro)))),
                                  Positioned(left: 0, right: 0, bottom: 0, child: Container(color: Colors.black54, padding: const EdgeInsets.all(5), child: Text('❤️ ${f['curtidas']} · ${f['apelido']}', style: const TextStyle(fontSize: 11)))),
                                ]),
                              );
                            },
                          )
                        : ListView.separated(
                            itemCount: itens.length,
                            separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
                            itemBuilder: (c, i) {
                              final m = itens[i];
                              return ListTile(leading: CircleAvatar(backgroundColor: cartao2, child: Text('${m['posicao']}', style: const TextStyle(color: ouro))), title: Text('${m['apelido']}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('❤️ ${m['curtidas']} curtidas', style: const TextStyle(color: suave)));
                            },
                          ),
          ),
        ]),
      );
}
