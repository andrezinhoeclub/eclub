// Avaliação anônima de Amigos Reais (medalhas) e Fotolog.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'galeria.dart';
import 'social.dart';
import 'postar.dart';

const _gerais = [
  ['interessante', '💡 Interessante', 'Muito mais que sexo…'], ['melhor_ao_vivo', '🌟 Ainda Melhor Ao Vivo', 'Supera expectativas…'],
  ['sexy', '💋 Sexy', 'Atraente, sedutor…'], ['da_pegada', '😈 Da Pegada!', 'Curte sexo! Sem figuração…'], ['baladeiro', '🎵 Baladeiro', 'Curte festas e baladas…'],
  ['divertido', '😃 Divertido', 'Cia agradável, alto astral…'], ['inteligente', '🧠 Inteligente', 'Culto, bom papo…'], ['elegante', '🎩 Elegante', 'Fino, requintado…'],
  ['autentico', '✅ Autêntico', 'Verdadeiro, confiável…'],
];
const _pessoa = {'gostoso': ['Gostoso', 'Gostosa'], 'sarado': ['Sarado', 'Sarada'], 'bonito': ['Bonito', 'Bonita'], 'sexy': ['Sexy', 'Sexy'], 'safado': ['Safado', 'Safada']};
String _nomeMed(String k, String? sx) => (_pessoa[k] ?? ['', ''])[sx == 'M' ? 0 : 1];

Map<String, dynamic> _um(dynamic r) {
  if (r is List) return r.isNotEmpty ? Map<String, dynamic>.from(r.first as Map) : {};
  if (r is Map) return Map<String, dynamic>.from(r);
  return {};
}

/// Linha de medalhas de um perfil (vazia se não tiver).
Future<List<String>> medalhasDe(String id, Map<String, dynamic> p) async {
  try {
    final m = _um(await sb.rpc('medalhas_de', params: {'p_id': id}));
    final out = <String>[];
    if (m['pessoa1'] != null) out.add('${m['pessoa1'] == 'safado' ? '😈' : '🏅'} ${_nomeMed('${m['pessoa1']}', p['sexo_1'] as String?)}');
    if (p['tipo'] == 'casal' && m['pessoa2'] != null) out.add('${m['pessoa2'] == 'safado' ? '😈' : '🏅'} ${_nomeMed('${m['pessoa2']}', p['sexo_2'] as String?)}');
    for (final k in ((m['gerais'] ?? []) as List)) {
      final g = _gerais.where((x) => x[0] == '$k');
      if (g.isNotEmpty) out.add(g.first[1]);
    }
    return out;
  } catch (_) { return []; }
}

// ------------------------------------------------------------ formulário
Future<void> avaliarPerfil(BuildContext context, String id) async {
  Map<String, dynamic>? p;
  Map<String, dynamic> atual = {};
  try { p = await sb.from('perfis_publicos').select('apelido, tipo, sexo_1, sexo_2').eq('id', id).maybeSingle(); } catch (_) {}
  try { atual = _um(await sb.rpc('minha_avaliacao', params: {'p_id': id})); } catch (_) {}
  if (p == null || !context.mounted) return;
  final marcados = <String>{...((atual['gerais'] ?? []) as List).map((e) => '$e')};
  final escolhas = <int, String?>{1: atual['pessoa1'] as String?, 2: atual['pessoa2'] as String?};
  final casal = p['tipo'] == 'casal';
  await showModalBottomSheet(
    context: context, isScrollControlled: true, backgroundColor: cartao,
    builder: (c) => StatefulBuilder(builder: (c, set) => SafeArea(
      child: SizedBox(
        height: MediaQuery.of(c).size.height * 0.88,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Avaliar ${p!['apelido']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(atual['gerais'] != null ? 'Você já avaliou. Salvar de novo substitui a avaliação anterior.' : 'Sua avaliação é anônima! Ninguém vai saber como você avaliou.', style: const TextStyle(color: suave, fontSize: 13)),
          const SizedBox(height: 12),
          const Text('Quais características melhor descrevem este perfil? (até 3)', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
          for (final g in _gerais)
            CheckboxListTile(
              value: marcados.contains(g[0]), activeColor: ouro, contentPadding: EdgeInsets.zero, dense: true,
              title: Text(g[1]), subtitle: Text(g[2], style: const TextStyle(color: suave, fontSize: 12)),
              onChanged: (v) { if (v == true && marcados.length >= 3) { aviso(c, 'Marque até 3 opções.'); return; } set(() => v == true ? marcados.add(g[0]) : marcados.remove(g[0])); },
            ),
          for (final n in casal ? [1, 2] : [1]) ...[
            const SizedBox(height: 10),
            Text('Qual característica melhor descreve ${casal ? 'a pessoa $n' : p['apelido']}? (1 opção)', style: const TextStyle(color: ouro, fontWeight: FontWeight.w700)),
            for (final k in _pessoa.keys)
              RadioListTile<String>(value: k, groupValue: escolhas[n], activeColor: ouro, dense: true, contentPadding: EdgeInsets.zero, title: Text(_nomeMed(k, p['sexo_$n'] as String?)), onChanged: (v) => set(() => escolhas[n] = v)),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              try {
                await sb.rpc('avaliar_perfil', params: {'p_id': id, 'p_gerais': marcados.toList(), 'p_p1': escolhas[1], 'p_p2': casal ? escolhas[2] : null});
                if (c.mounted) { Navigator.pop(c); aviso(context, 'Avaliação salva ✓ (anônima)'); }
              } catch (_) { if (c.mounted) aviso(c, 'Não foi possível salvar.'); }
            },
            child: const Text('Salvar avaliação'),
          ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
        ]),
      ),
    )),
  );
}

// ------------------------------------------------------------ amigos para avaliar
class TelaAvaliar extends StatefulWidget {
  const TelaAvaliar({super.key});
  @override
  State<TelaAvaliar> createState() => _TelaAvaliarState();
}

class _TelaAvaliarState extends State<TelaAvaliar> {
  bool ja = false, carregando = true;
  List<Map<String, dynamic>> itens = [];

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() => carregando = true);
    try { itens = ((await sb.rpc('amigos_para_avaliar', params: {'p_ja': ja})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) { itens = []; }
    if (mounted) setState(() => carregando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Avaliar amigos')),
        body: Column(children: [
          Padding(padding: const EdgeInsets.all(10), child: Row(children: [
            ChoiceChip(label: const Text('Para avaliar'), selected: !ja, selectedColor: ouro, labelStyle: TextStyle(color: !ja ? const Color(0xFF1B1408) : texto), onSelected: (_) { ja = false; carregar(); }),
            const SizedBox(width: 8),
            ChoiceChip(label: const Text('Já avaliados'), selected: ja, selectedColor: ouro, labelStyle: TextStyle(color: ja ? const Color(0xFF1B1408) : texto), onSelected: (_) { ja = true; carregar(); }),
          ])),
          const Padding(padding: EdgeInsets.fromLTRB(14, 0, 14, 6), child: Text('🔒 Sua avaliação é anônima. Só Amigos Reais avaliam e são avaliados.', style: TextStyle(color: suave, fontSize: 12))),
          Expanded(
            child: carregando
                ? const Center(child: CircularProgressIndicator(color: ouro))
                : itens.isEmpty
                    ? Center(child: Text(ja ? 'Você ainda não avaliou ninguém.' : 'Não há mais Amigos Reais para avaliar.', style: const TextStyle(color: suave)))
                    : ListView(children: [
                        for (final p in itens)
                          ListTile(
                            leading: Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido'] ?? ''}', tam: 44),
                            title: Text('${p['apelido'] ?? ''}'),
                            subtitle: Text('${p['cidade'] ?? ''}', style: const TextStyle(color: suave, fontSize: 12)),
                            trailing: FilledButton(onPressed: () async { await avaliarPerfil(context, '${p['membro']}'); carregar(); }, child: Text(ja ? 'Reavaliar' : '⭐ Avaliar')),
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['membro']}'))),
                          ),
                      ]),
          ),
        ]),
      );
}

// ------------------------------------------------------------ fotolog
class TelaFotolog extends StatefulWidget {
  final String? id; // null = meu
  const TelaFotolog({super.key, this.id});
  @override
  State<TelaFotolog> createState() => _TelaFotologState();
}

class _TelaFotologState extends State<TelaFotolog> {
  List<Map<String, dynamic>> fotos = [];
  bool carregando = true;
  late final String alvo = widget.id ?? sb.auth.currentUser!.id;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try { fotos = ((await sb.rpc('fotolog_de', params: {'p_id': alvo})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> adicionar() async {
    final b = await escolherFoto(context);
    if (b == null || !mounted) return;
    try {
      final caminho = await subirFoto(b, album: 'publico');
      final eu = sb.auth.currentUser!.id;
      final p = await sb.from('perfis').select('foto_perfil').eq('id', eu).maybeSingle();
      if (p != null && (p['foto_perfil'] == null || '${p['foto_perfil']}'.isEmpty)) { await sb.from('perfis').update({'foto_perfil': caminho}).eq('id', eu); }
      if (mounted) aviso(context, 'Foto adicionada ✓');
    } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar a foto.'); }
    carregar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: Text(widget.id == null ? 'Meu fotolog' : 'Fotolog')),
        floatingActionButton: widget.id == null ? FloatingActionButton.extended(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), icon: const Icon(Icons.add_a_photo), label: const Text('Adicionar foto'), onPressed: adicionar) : null,
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : fotos.isEmpty
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(widget.id == null ? 'Você ainda não tem fotos públicas. Para postar fotos, use o site (a proteção de rostos é aplicada lá).' : 'Sem fotos públicas.', textAlign: TextAlign.center, style: const TextStyle(color: suave))))
                : GridView.builder(
                    padding: const EdgeInsets.all(8),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
                    itemCount: fotos.length,
                    itemBuilder: (c, i) {
                      final f = fotos[i];
                      return GestureDetector(onLongPress: widget.id == null ? () => opcoes(f) : null, child: Stack(fit: StackFit.expand, children: [
                        ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoProtegida(caminho: '${f['caminho']}', aoAbrir: () => abrirGaleria(context, [for (final g in fotos) ItemGaleria('${g['caminho']}', dono: alvo)], i))),
                        if ((f['curtidas'] ?? 0) != 0) Positioned(left: 4, bottom: 4, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: const Color(0xAA000000), borderRadius: BorderRadius.circular(8)), child: Text('❤️ ${f['curtidas']}', style: const TextStyle(fontSize: 11)))),
                      ]));
                    },
                  ),
      );

  Future<void> _moverPrivado(Map<String, dynamic> f) async {
    try {
      final al = ((await sb.rpc('meus_albuns')) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (al.isEmpty) { if (mounted) aviso(context, 'Você ainda não tem álbum privado. Crie um em "Álbuns privados" no seu perfil.'); return; }
      if (!mounted) return;
      final id = await showModalBottomSheet<int>(context: context, backgroundColor: cartao, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(12), child: Text('Mover para qual álbum?', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
        for (final a in al) ListTile(leading: const Text('🔒'), title: Text('${a['nome']}'), onTap: () => Navigator.pop(c, (a['id'] as num).toInt())),
      ])));
      if (id == null) return;
      var fid = f['id'];
      fid ??= (await sb.from('fotos').select('id').eq('caminho', f['caminho']).maybeSingle())?['id'];
      await sb.rpc('mover_foto_album', params: {'p_foto': fid, 'p_album': id});
      if (mounted) aviso(context, 'Foto movida para o álbum privado ✓');
      carregar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível mover.'); }
  }

  Future<void> opcoes(Map<String, dynamic> f) async {
    final op = await showModalBottomSheet<String>(
      context: context, backgroundColor: cartao,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.account_circle_outlined), title: const Text('Usar como foto do perfil'), onTap: () => Navigator.pop(c, 'perfil')),
        ListTile(leading: const Text('🔒'), title: const Text('Mover para álbum privado'), onTap: () => Navigator.pop(c, 'mover')),
        ListTile(leading: const Icon(Icons.delete_outline, color: erro), title: const Text('Apagar foto', style: TextStyle(color: erro)), onTap: () => Navigator.pop(c, 'apagar')),
      ])),
    );
    final eu = sb.auth.currentUser!.id;
    if (op == 'mover') { await _moverPrivado(f); return; }
    try {
      if (op == 'perfil') { await sb.from('perfis').update({'foto_perfil': f['caminho']}).eq('id', eu); if (mounted) aviso(context, 'Foto do perfil atualizada ✓'); }
      if (op == 'apagar') {
        await sb.from('fotos').delete().eq('caminho', f['caminho']);
        try { await sb.storage.from('fotos').remove(['${f['caminho']}']); } catch (_) {}
        if (mounted) aviso(context, 'Foto apagada.');
        carregar();
      }
    } catch (_) { if (mounted) aviso(context, 'Não foi possível.'); }
  }
}
