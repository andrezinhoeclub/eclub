// Lugares para Avaliar (Avaliar / Avaliados / Todos) e janela de avaliação, como no site.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'radar.dart' show TelaLugar;

const _ufs = ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'];
const _rotulos = ['', 'Fraco', 'Regular', 'Bom', 'Ótimo', 'Fantástico'];
const _aspectos = {'estrutura': '🏛️ Estrutura', 'atendimento': '🤝 Atendimento', 'musica': '🎵 Música', 'frequentadores': '👥 Frequentadores', 'custo': '💰 Custo-benefício'};

String estrelas(num? m) { final n = (m ?? 0).round().clamp(0, 5); return '★' * n + '☆' * (5 - n); }

/// Janela de avaliação. Devolve true se salvou.
Future<bool> avaliarLugar(BuildContext context, String id, Map<String, dynamic> l) async {
  if (l['estive'] != true) {
    await showDialog<void>(context: context, builder: (c) => AlertDialog(backgroundColor: cartao, title: const Text('Avaliar este lugar'), content: const Text('Só quem fez check-in no lugar pode avaliar. Vá até lá e faça o check-in primeiro.', style: TextStyle(color: suave)), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Ok'))]));
    return false;
  }
  int nota = (l['minha_nota'] as num?)?.toInt() ?? 0;
  String? asp = l['meu_aspecto'] as String?;
  bool gostou = l['meu_gostou'] != false;
  final txt = TextEditingController(text: '${l['meu_texto'] ?? ''}');
  final ok = await showModalBottomSheet<bool>(
    context: context, isScrollControlled: true, backgroundColor: cartao,
    builder: (c) => StatefulBuilder(builder: (c, set) => Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${l['minha_nota'] != null ? 'Sua avaliação · ' : 'Avaliar · '}${l['nome']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(children: [for (var i = 1; i <= 5; i++) IconButton(onPressed: () => set(() => nota = i), icon: Icon(i <= nota ? Icons.star : Icons.star_border, color: ouro, size: 32))]),
        Text(nota == 0 ? 'Toque nas estrelas' : _rotulos[nota], style: const TextStyle(color: suave)),
        const SizedBox(height: 10),
        const Text('Sobre o quê? (opcional)', style: TextStyle(color: suave)),
        Wrap(spacing: 6, children: [for (final e in _aspectos.entries) ChoiceChip(label: Text(e.value), selected: asp == e.key, onSelected: (_) => set(() => asp = e.key))]),
        if (asp != null) Row(children: [
          ChoiceChip(label: const Text('👍 Gostei'), selected: gostou, onSelected: (_) => set(() => gostou = true)),
          const SizedBox(width: 8),
          ChoiceChip(label: const Text('👎 Não gostei'), selected: !gostou, onSelected: (_) => set(() => gostou = false)),
        ]),
        const SizedBox(height: 10),
        TextField(controller: txt, maxLines: 4, maxLength: 1000, decoration: const InputDecoration(hintText: 'Conte como foi (opcional)')),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408)),
          onPressed: () async {
            if (nota == 0) { aviso(c, 'Escolha de 1 a 5 estrelas.'); return; }
            try {
              await sb.rpc('avaliar_lugar', params: {'p_lugar': id, 'p_nota': nota, 'p_aspecto': asp, 'p_gostou': gostou, 'p_texto': txt.text});
              if (c.mounted) Navigator.pop(c, true);
            } catch (e) { if (c.mounted) aviso(c, 'Não foi possível salvar a avaliação.'); }
          },
          child: const Text('Salvar avaliação'),
        )),
      ])),
    )),
  );
  if (ok == true && context.mounted) aviso(context, 'Avaliação salva ✓');
  return ok == true;
}

class TelaLugares extends StatefulWidget {
  const TelaLugares({super.key});
  @override
  State<TelaLugares> createState() => _TelaLugaresState();
}

class _TelaLugaresState extends State<TelaLugares> {
  String aba = 'avaliar';
  String? uf;
  final busca = TextEditingController();
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;

  @override
  void initState() {
    super.initState();
    sb.from('perfis').select('uf').eq('id', sb.auth.currentUser!.id).maybeSingle().then((r) { if (mounted && r != null) { uf = r['uf'] as String?; carregar(); } }, onError: (_) {});
    carregar();
  }

  Future<void> carregar() async {
    setState(() => carregando = true);
    try {
      final t = busca.text.trim().replaceAll(RegExp(r'[%_\\]'), '');
      final r = await sb.rpc('lista_lugares', params: {'p_modo': aba, 'p_uf': aba == 'todos' ? uf : null, 'p_busca': t.isEmpty ? null : t});
      itens = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) { itens = []; }
    if (mounted) setState(() => carregando = false);
  }

  Widget _aba(String k, String t) => Expanded(
        child: InkWell(
          onTap: () { aba = k; carregar(); },
          child: Container(height: 40, alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == k ? ouro : linha, width: aba == k ? 2 : 1))), child: Text(t, style: TextStyle(color: aba == k ? ouro : suave, fontWeight: aba == k ? FontWeight.w700 : FontWeight.w500))),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Lugares')),
        body: Column(children: [
          Row(children: [_aba('avaliar', 'Para avaliar'), _aba('avaliados', 'Já avaliados'), _aba('todos', 'Todos')]),
          if (aba == 'todos')
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Row(children: [
                Expanded(child: TextField(controller: busca, onChanged: (_) => carregar(), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar lugar', isDense: true))),
                const SizedBox(width: 8),
                DropdownButton<String?>(value: uf, hint: const Text('UF'), dropdownColor: cartao2, underline: const SizedBox(), items: [const DropdownMenuItem<String?>(value: null, child: Text('Todos')), for (final u in _ufs) DropdownMenuItem<String?>(value: u, child: Text(u))], onChanged: (v) { uf = v; carregar(); }),
              ]),
            ),
          Expanded(
            child: carregando
                ? const Center(child: CircularProgressIndicator(color: ouro))
                : itens.isEmpty
                    ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(aba == 'avaliar' ? 'Não há lugares para avaliar. Depois de ir a um evento confirmado ou fazer check-in, o lugar aparece aqui.' : aba == 'avaliados' ? 'Você ainda não avaliou nenhum lugar.' : 'Nenhum lugar encontrado.', textAlign: TextAlign.center, style: const TextStyle(color: suave))))
                    : ListView.separated(
                        itemCount: itens.length,
                        separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
                        itemBuilder: (c, i) {
                          final l = itens[i];
                          final nota = aba == 'avaliados' ? l['minha_nota'] as num? : l['media'] as num?;
                          return ListTile(
                            onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: '${l['id']}'))); carregar(); },
                            title: Text('${l['nome']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${estrelas(nota)} ${aba == 'avaliados' ? 'sua nota' : '(${l['total'] ?? 0})'}\n${[l['endereco'], l['cidade'] != null ? '${l['cidade']}${l['uf'] != null ? ' - ${l['uf']}' : ''}' : null].where((e) => e != null && '$e'.isNotEmpty).join(' · ')}', style: const TextStyle(color: suave, fontSize: 12)),
                            isThreeLine: true,
                            trailing: const Icon(Icons.chevron_right, color: suave),
                          );
                        },
                      ),
          ),
        ]),
      );
}
