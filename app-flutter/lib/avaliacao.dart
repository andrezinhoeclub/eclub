// Avaliação anônima de Amigos Reais (medalhas) e Fotolog.
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'comum.dart';
import 'radar.dart' show TelaLugar;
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
  final String? abaInicial; // 'marido', 'esposa' ou 'casal'
  const TelaFotolog({super.key, this.id, this.abaInicial});
  @override
  State<TelaFotolog> createState() => _TelaFotologState();
}

class _TelaFotologState extends State<TelaFotolog> {
  List<Map<String, dynamic>> fotos = [];
  Map<String, dynamic>? perfil;
  int certificados = 0;
  late String aba = widget.abaInicial ?? 'todas';
  String ordem = 'recentes';
  bool miniaturas = false;
  bool carregando = true;
  late final String alvo = widget.id ?? sb.auth.currentUser!.id;
  final rolagem = ScrollController();
  bool mostrarTopo = false;
  Map<String, Map<String, dynamic>> lugares = {}; // id do post -> lugar

  @override
  void initState() {
    super.initState();
    rolagem.addListener(() {
      final v = rolagem.hasClients && rolagem.offset > 480;
      if (v != mostrarTopo && mounted) setState(() => mostrarTopo = v);
    });
    carregar();
  }

  @override
  void dispose() { rolagem.dispose(); super.dispose(); }

  Future<void> _carregarLugares() async {
    try {
      final ids = [for (final f in fotos) if (f['post'] != null) f['post']];
      if (ids.isEmpty) return;
      final ps = await sb.from('posts').select('id, lugar').inFilter('id', ids);
      final porPost = <String, String>{};
      for (final q in ps) { if (q['lugar'] != null) porPost['${q['id']}'] = '${q['lugar']}'; }
      if (porPost.isEmpty) return;
      final lids = porPost.values.toSet().toList();
      List ls;
      try { ls = await sb.from('lugares').select('id, nome, endereco, cidade, uf').inFilter('id', lids); }
      catch (_) { ls = await sb.from('lugares').select('id, nome').inFilter('id', lids); }
      final porLugar = {for (final l in ls) '${l['id']}': Map<String, dynamic>.from(l as Map)};
      lugares = {for (final e in porPost.entries) if (porLugar[e.value] != null) e.key: porLugar[e.value]!};
    } catch (_) {}
  }

  Future<void> carregar() async {
    try { fotos = ((await sb.rpc('fotolog_de2', params: {'p_id': alvo})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); }
    catch (_) { try { fotos = ((await sb.rpc('fotolog_de', params: {'p_id': alvo})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) {} }
    try { final q = await sb.from('perfis_publicos').select('apelido, tipo, sexo_1, sexo_2, idade_1, idade_2, cidade, uf, foto_perfil, verificado, procura, detalhes').eq('id', alvo).maybeSingle(); perfil = q == null ? null : Map<String, dynamic>.from(q); } catch (_) {}
    if (widget.id != null) {
      try { final c = await sb.rpc('certificacao_info', params: {'p_alvo': alvo}); final m = (c is List && c.isNotEmpty) ? c.first : c; if (m is Map) certificados = ((m['total'] ?? 0) as num).toInt(); } catch (_) {}
    }
    await _carregarLugares();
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
      await _marcar(caminho);
    } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar a foto.'); }
    carregar();
  }

  Widget _pilula(String emoji, String nome, dynamic idade, String? orient, String? sx) {
    final cor = sx == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B);
    final o = (orient ?? '').replaceAll('Heterossexual', 'Hetero');
    return Container(
      margin: const EdgeInsets.only(top: 6), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: cor.withOpacity(.14), borderRadius: BorderRadius.circular(18)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$emoji ', style: const TextStyle(fontSize: 15)),
        Flexible(child: Text('$nome${idade != null ? ' . $idade Anos' : ''}${o.isNotEmpty ? ' ($o)' : ''}', style: TextStyle(color: cor, fontSize: 13.5, fontWeight: FontWeight.w600))),
      ]),
    );
  }

  String _rotuloPessoa(String k) => k == 'marido' ? 'Marido' : k == 'esposa' ? 'Esposa' : 'Casal';
  String _tabNome(String k) => k == 'marido' ? 'Imagens do Marido' : k == 'esposa' ? 'Imagens da Esposa' : 'Imagens do Casal';

  List<Widget> _secaoFotos() {
    if (fotos.isEmpty) return [Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(widget.id == null ? 'Você ainda não tem fotos no seu Real Fotolog. Toque em Adicionar foto.' : 'Sem fotos públicas.', textAlign: TextAlign.center, style: const TextStyle(color: suave))))];
    final total = fotos.length;
    int cont(String k) => fotos.where((f) => f['pessoa'] == k).length;
    var lista = [for (var i = 0; i < fotos.length; i++) {...fotos[i], '_pos': total - i}];
    if (aba != 'todas') lista = lista.where((f) => f['pessoa'] == aba).toList();
    if (ordem == 'antigas') lista = lista.reversed.toList();
    if (ordem == 'votadas') lista.sort((x, y) => ((y['curtidas'] ?? 0) as num).compareTo((x['curtidas'] ?? 0) as num));
    Widget caixa(Widget filho) => Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)), child: filho);
    Widget tabTxt(String rot, String k) => Expanded(child: InkWell(
          onTap: () => setState(() => aba = k),
          child: Container(padding: const EdgeInsets.symmetric(vertical: 12), alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == k ? ouro : Colors.transparent, width: 2.5))), child: Text(rot, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: aba == k ? texto : suave, fontWeight: aba == k ? FontWeight.w700 : FontWeight.w500))),
        ));
    final marcas = [for (final k in ['marido', 'esposa', 'casal']) if (cont(k) > 0) k];
    return [
      caixa(Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: Row(children: [
        const Text('Fotos e Vídeos', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 17)),
        const Spacer(),
        DropdownButton<String>(
          value: ordem, underline: const SizedBox.shrink(), dropdownColor: cartao, style: const TextStyle(color: suave, fontSize: 13),
          items: const [DropdownMenuItem(value: 'recentes', child: Text('mais recentes')), DropdownMenuItem(value: 'antigas', child: Text('mais antigas')), DropdownMenuItem(value: 'votadas', child: Text('mais votadas'))],
          onChanged: (v) => setState(() => ordem = v ?? 'recentes'),
        ),
      ]))),
      caixa(Row(children: [
        Expanded(child: InkWell(onTap: () => setState(() => miniaturas = false), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.view_agenda_outlined, size: 18, color: miniaturas ? suave : ouro), const SizedBox(width: 6), Text('Lista', style: TextStyle(color: miniaturas ? suave : texto))])))),
        Expanded(child: InkWell(onTap: () => setState(() => miniaturas = true), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.grid_view, size: 18, color: miniaturas ? ouro : suave), const SizedBox(width: 6), Text('Miniaturas', style: TextStyle(color: miniaturas ? texto : suave))])))),
      ])),
      if (marcas.isNotEmpty) caixa(Row(children: [tabTxt('Todas as Imagens ($total)', 'todas'), for (final k in marcas) tabTxt('${_tabNome(k)} (${cont(k)})', k)])),
      if (lista.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nenhuma foto nesta aba.', style: TextStyle(color: suave)))),
      if (miniaturas)
        GridView.count(
          crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 6, mainAxisSpacing: 6,
          children: [for (var i = 0; i < lista.length; i++) GestureDetector(onLongPress: widget.id == null ? () => opcoes(lista[i]) : null, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoProtegida(caminho: '${lista[i]['caminho']}', aoAbrir: () => abrirGaleria(context, [for (final g in lista) ItemGaleria('${g['caminho']}', dono: alvo)], i))))],
        )
      else
        for (final f in lista) _CartaoFoto(key: ValueKey('${f['caminho']}'), foto: f, total: total, dono: alvo, meu: widget.id == null, casal: perfil?['tipo'] == 'casal', lugar: f['post'] == null ? null : lugares['${f['post']}'], aoMudar: carregar, rotuloPessoa: f['pessoa'] == null ? null : _rotuloPessoa('${f['pessoa']}'), perfilSexos: [perfil?['sexo_1'], perfil?['sexo_2']], aoAbrir: () => abrirGaleria(context, [for (final g in lista) ItemGaleria('${g['caminho']}', dono: alvo)], lista.indexOf(f))),
    ];
  }

  Widget _faixa(String t, Color c) => Container(
        width: double.infinity, margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
        child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
      );

  Widget _corpoMembro() {
    final p = perfil;
    final d = (p?['detalhes'] is Map) ? Map<String, dynamic>.from(p!['detalhes'] as Map) : <String, dynamic>{};
    final casal = p?['tipo'] == 'casal';
    Map<String, dynamic> pessoa(int n) => (d['p$n'] is Map) ? Map<String, dynamic>.from(d['p$n'] as Map) : <String, dynamic>{};
    String nomeDe(String? sx, int n) => ('${pessoa(n)['nome'] ?? ''}'.isNotEmpty) ? '${pessoa(n)['nome']}' : (sx == 'M' ? 'Ele' : 'Ela');
    final faixas = <Widget>[];
    if (p?['procura'] is List && (p!['procura'] as List).isNotEmpty) faixas.add(_faixa('Procura ${(p!['procura'] as List).join(', ')}.', const Color(0xFF8E3AAE)));
    for (final n in [1, if (casal) 2]) {
      final sx = p?[n == 1 ? 'sexo_1' : 'sexo_2'] as String?;
      if (d['sai_sozinho_$n'] == true) faixas.add(_faixa('${sx == 'M' ? 'Ele é liberado' : 'Ela é liberada'} para sair sozinh${sx == 'M' ? 'o' : 'a'}.', sx == 'M' ? const Color(0xFF2B8FC4) : const Color(0xFFD63AB4)));
    }
    return ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(10, 10, 10, 90), children: [
      ...faixas,
      if (p != null) InkWell(
        onTap: widget.id == null ? null : () => Navigator.pop(context),
        child: Container(
          padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}', tam: 54, emoji: casal ? '💑' : p['tipo'] == 'solteira' ? '👩' : '👨'),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final sx in [p['sexo_1'], if (casal) p['sexo_2']]) if (sx != null) Text('${sx == 'M' ? '♂' : '♀'} ', style: TextStyle(color: sx == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w700, fontSize: 17)),
                Text('${p['apelido']} ', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                if (certificados > 0) const Text('👑 ', style: TextStyle(fontSize: 15)),
                if (p['verificado'] == true) const Text('✅', style: TextStyle(fontSize: 14)),
              ]),
              Text('${p['cidade'] ?? ''} . ${p['uf'] ?? ''}', style: const TextStyle(color: suave, fontSize: 12.5)),
              _pilula(p['sexo_1'] == 'M' ? '😈' : '🍑', nomeDe(p['sexo_1'] as String?, 1), p['idade_1'], pessoa(1)['orientacao'] as String?, p['sexo_1'] as String?),
              if (casal) _pilula(p['sexo_2'] == 'M' ? '😈' : '🍑', nomeDe(p['sexo_2'] as String?, 2), p['idade_2'], pessoa(2)['orientacao'] as String?, p['sexo_2'] as String?),
            ])),
            const Icon(Icons.expand_more, color: suave),
          ]),
        ),
      ),
      ..._secaoFotos(),
    ]);
  }

  Widget _barraTopo() {
    final p = perfil;
    return Positioned(top: 0, left: 0, right: 0, child: Material(color: cartao, elevation: 4, child: InkWell(
      onTap: () => rolagem.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Row(children: [
        Avatar(caminho: p?['foto_perfil'] as String?, apelido: '${p?['apelido'] ?? ''}', tam: 34, emoji: '👤'),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p?['apelido'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const Text('REAL FOTOLOG', style: TextStyle(color: suave, fontSize: 11, letterSpacing: .5)),
        ])),
        const Text('TOPO', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 12)),
        const Icon(Icons.keyboard_arrow_up, color: ouro),
      ])),
    )));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('REAL FOTOLOG', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
        floatingActionButton: widget.id == null ? FloatingActionButton.extended(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), icon: const Icon(Icons.add_a_photo), label: const Text('Adicionar foto'), onPressed: adicionar) : null,
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : Stack(children: [
                RefreshIndicator(color: ouro, onRefresh: carregar, child: _corpoMembro()),
                if (mostrarTopo) _barraTopo(),
              ]),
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

  /// Marca quem aparece na foto (só perfis de casal).
  Future<void> _marcar(String caminho) async {
    final eu = sb.auth.currentUser!.id;
    try {
      final p = await sb.from('perfis').select('tipo').eq('id', eu).maybeSingle();
      if (p == null || p['tipo'] != 'casal') { if (mounted) aviso(context, 'Só perfis de casal marcam quem aparece na foto.'); return; }
      if (!mounted) return;
      final v = await showModalBottomSheet<String>(context: context, backgroundColor: cartao, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(12), child: Text('Quem aparece nesta foto?', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
        ListTile(leading: const Text('♂'), title: const Text('Imagem do Marido'), onTap: () => Navigator.pop(c, 'marido')),
        ListTile(leading: const Text('♀'), title: const Text('Imagem da Esposa'), onTap: () => Navigator.pop(c, 'esposa')),
        ListTile(leading: const Text('♂♀'), title: const Text('Imagem do Casal'), onTap: () => Navigator.pop(c, 'casal')),
        ListTile(leading: const Icon(Icons.close), title: const Text('Sem marca'), onTap: () => Navigator.pop(c, '')),
      ])));
      if (v == null) return;
      final f = await sb.from('fotos').select('id').eq('caminho', caminho).single();
      await sb.rpc('foto_marcar', params: {'p_foto': f['id'], 'p_pessoa': v.isEmpty ? null : v});
      if (mounted) aviso(context, 'Marca salva ✓');
    } catch (_) { if (mounted) aviso(context, 'Não foi possível marcar a foto.'); }
  }

  Future<void> opcoes(Map<String, dynamic> f) async {
    final op = await showModalBottomSheet<String>(
      context: context, backgroundColor: cartao,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.account_circle_outlined), title: const Text('Usar como foto do perfil'), onTap: () => Navigator.pop(c, 'perfil')),
        ListTile(leading: const Text('♂♀'), title: const Text('Marcar quem aparece (Marido, Esposa, Casal)'), onTap: () => Navigator.pop(c, 'marca')),
        ListTile(leading: const Text('🔒'), title: const Text('Mover para álbum privado'), onTap: () => Navigator.pop(c, 'mover')),
        ListTile(leading: const Icon(Icons.delete_outline, color: erro), title: const Text('Apagar foto', style: TextStyle(color: erro)), onTap: () => Navigator.pop(c, 'apagar')),
      ])),
    );
    final eu = sb.auth.currentUser!.id;
    if (op == 'mover') { await _moverPrivado(f); return; }
    if (op == 'marca') { await _marcar('${f['caminho']}'); carregar(); return; }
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

String _dataFoto(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '';
  String z(int n) => n.toString().padLeft(2, '0');
  return '${d.day}/${d.month}/${d.year}, às ${z(d.hour)}:${z(d.minute)}h';
}

class _CartaoFoto extends StatefulWidget {
  final Map<String, dynamic> foto;
  final int total;
  final String dono;
  final String? rotuloPessoa;
  final List<dynamic> perfilSexos;
  final bool meu;
  final bool casal;
  final Map<String, dynamic>? lugar;
  final VoidCallback aoMudar;
  final VoidCallback aoAbrir;
  const _CartaoFoto({super.key, required this.foto, required this.total, required this.dono, required this.rotuloPessoa, required this.perfilSexos, required this.meu, required this.casal, required this.lugar, required this.aoMudar, required this.aoAbrir});
  @override
  State<_CartaoFoto> createState() => _CartaoFotoState();
}

class _CartaoFotoState extends State<_CartaoFoto> {
  late bool votei = widget.foto['eu_curti'] == true;
  late int votos = ((widget.foto['curtidas'] ?? 0) as num).toInt();
  late int coments = ((widget.foto['comentarios'] ?? 0) as num).toInt();
  final ctl = TextEditingController();
  List<Map<String, dynamic>>? lista;
  bool enviando = false;
  bool ocupado = false;
  late int visitasN = ((widget.foto['visitas'] ?? 0) as num).toInt();

  int? get post => widget.foto['post'] == null ? null : (widget.foto['post'] as num).toInt();

  @override
  void dispose() { ctl.dispose(); super.dispose(); }

  Future<void> visitar() async {
    widget.aoAbrir();
    if (widget.meu) return; // visita à própria foto não conta
    final id = widget.foto['foto_id'];
    if (id == null) return;
    try {
      final n = await sb.rpc('registrar_visita_foto', params: {'p_foto': id});
      if (n is num && n > 0 && mounted) setState(() => visitasN = n.toInt());
    } catch (_) {}
  }

  Future<void> votar() async {
    if (post == null || widget.meu) return;
    try {
      final r = await sb.rpc('alternar_curtida', params: {'p_post': post});
      final l = (r is List && r.isNotEmpty) ? r.first : r;
      if (l is Map && mounted) setState(() { votei = l['curtido'] == true; votos = ((l['total'] ?? votos) as num).toInt(); });
    } catch (_) { if (mounted) aviso(context, 'Não foi possível votar.'); }
  }

  Future<void> carregarComentarios() async {
    if (post == null) return;
    try { final r = await sb.rpc('comentarios_do_post', params: {'p_post': post}); lista = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) { lista = []; }
    if (mounted) setState(() {});
  }

  Future<void> comentar() async {
    final t = ctl.text.trim();
    if (t.isEmpty || post == null) return;
    setState(() => enviando = true);
    try {
      await sb.from('comentarios').insert({'post': post, 'autor': sb.auth.currentUser!.id, 'texto': t});
      ctl.clear();
      coments++;
      await carregarComentarios();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível comentar.'); }
    if (mounted) setState(() => enviando = false);
  }

  Future<bool> _confirma(String titulo, String msg, String ok) async {
    final r = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: cartao, title: Text(titulo), content: Text(msg, style: const TextStyle(color: suave)),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok))],
    ));
    return r == true;
  }

  /// Borrar Rosto: baixa a própria foto, abre o editor de rostos e troca pela versão borrada.
  Future<void> _borrarRosto() async {
    final id = widget.foto['foto_id'];
    if (id == null) { aviso(context, 'Não foi possível abrir esta foto.'); return; }
    final antigo = '${widget.foto['caminho']}';
    setState(() => ocupado = true);
    try {
      final bytes = await sb.storage.from('fotos').download(antigo);
      final arq = File('${Directory.systemTemp.path}/borrar-${DateTime.now().millisecondsSinceEpoch}.jpg');
      await arq.writeAsBytes(bytes);
      if (!mounted) return;
      final novo = await Navigator.push<Uint8List>(context, MaterialPageRoute(builder: (_) => EditorRosto(caminho: arq.path)));
      try { await arq.delete(); } catch (_) {}
      if (novo == null || !mounted) { if (mounted) setState(() => ocupado = false); return; }
      final eu = sb.auth.currentUser!.id;
      final caminho = '$eu/${DateTime.now().microsecondsSinceEpoch}-r.jpg';
      await sb.storage.from('fotos').uploadBinary(caminho, novo, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false));
      await sb.rpc('foto_substituir', params: {'p_foto': id, 'p_caminho': caminho});
      try { await sb.storage.from('fotos').remove([antigo]); } catch (_) {}
      if (mounted) aviso(context, 'Rosto borrado ✓');
      widget.aoMudar();
    } catch (_) {
      if (mounted) aviso(context, 'Não foi possível borrar o rosto desta foto.');
    }
    if (mounted) setState(() => ocupado = false);
  }

  Future<void> _editar() async {
    final tctl = TextEditingController(text: '${widget.foto['texto'] ?? ''}');
    var marca = '${widget.foto['pessoa'] ?? ''}';
    final marcaOriginal = marca;
    final ok = await showDialog<bool>(context: context, builder: (c) => StatefulBuilder(builder: (c, st) => AlertDialog(
      backgroundColor: cartao, title: const Text('Editar foto'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (post != null) TextField(controller: tctl, maxLength: 300, minLines: 2, maxLines: 4, decoration: const InputDecoration(hintText: 'Título ou legenda da foto')),
        if (widget.casal) ...[
          const SizedBox(height: 8),
          const Text('Quem aparece na foto?', style: TextStyle(color: suave, fontSize: 13)),
          Wrap(spacing: 6, children: [
            for (final k in const [['marido', '♂ Marido'], ['esposa', '♀ Esposa'], ['casal', '♂♀ Casal'], ['', 'Sem marca']])
              ChoiceChip(label: Text(k[1]), selected: marca == k[0], onSelected: (_) => st(() => marca = k[0])),
          ]),
        ],
        if (post == null && !widget.casal) const Text('Esta foto não tem título para editar.', style: TextStyle(color: suave)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Salvar'))],
    )));
    if (ok != true) return;
    try {
      final novoTxt = tctl.text.trim();
      if (post != null && novoTxt != '${widget.foto['texto'] ?? ''}'.trim()) await sb.rpc('foto_editar', params: {'p_post': post, 'p_texto': novoTxt});
      if (widget.casal && marca != marcaOriginal) await sb.rpc('foto_marcar', params: {'p_foto': widget.foto['foto_id'], 'p_pessoa': marca.isEmpty ? null : marca});
      if (mounted) aviso(context, 'Foto atualizada ✓');
      widget.aoMudar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível salvar.'); }
  }

  Future<void> _repostar() async {
    if (!await _confirma('Repostar', 'A foto volta para o topo do seu Real Fotolog como se tivesse sido postada agora. Continuar?', 'Repostar')) return;
    try {
      await sb.rpc('foto_repostar', params: {'p_foto': widget.foto['foto_id'], 'p_post': post});
      if (mounted) aviso(context, 'Foto repostada ✓');
      widget.aoMudar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível repostar.'); }
  }

  Future<void> _excluir() async {
    if (!await _confirma('Excluir foto', 'A foto, os votos e os comentários dela serão apagados. Não dá para desfazer.', 'Excluir')) return;
    try {
      await sb.rpc('foto_excluir', params: {'p_foto': widget.foto['foto_id']});
      try { await sb.storage.from('fotos').remove(['${widget.foto['caminho']}']); } catch (_) {}
      if (mounted) aviso(context, 'Foto excluída.');
      widget.aoMudar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível excluir.'); }
  }

  Widget _acao(IconData ic, String rot, VoidCallback f, {Color? cor}) => InkWell(
        onTap: ocupado ? null : f,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ic, size: 17, color: cor ?? const Color(0xFF3C93C9)),
          const SizedBox(width: 5),
          Text(rot, style: TextStyle(fontSize: 13, color: cor ?? suave)),
        ])),
      );

  @override
  Widget build(BuildContext context) {
    final f = widget.foto;
    final pessoa = '${f['pessoa'] ?? ''}';
    final cor = pessoa == 'esposa' ? const Color(0xFFD63AB4) : const Color(0xFF2F94D8);
    final visitas = visitasN;
    final texto0 = '${f['texto'] ?? ''}'.trim();
    final lg = widget.lugar;
    final endLugar = lg == null ? '' : [lg['endereco'], lg['cidade'] != null ? '${lg['cidade']}${lg['uf'] != null ? ' - ${lg['uf']}' : ''}' : null].where((e) => e != null && '$e'.isNotEmpty).join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // foto primeiro, como combinado
        GestureDetector(onTap: widget.aoAbrir, child: FotoProtegida(caminho: '${f['caminho']}', fit: BoxFit.fitWidth, aoAbrir: widget.aoAbrir)),
        if (lg != null) Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: '${lg['id']}'))),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)),
              child: Row(children: [
                const Icon(Icons.place, color: ouro, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${lg['nome']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  if (endLugar.isNotEmpty) Text(endLugar, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 12.5)),
                ])),
                const Icon(Icons.chevron_right, color: suave),
              ]),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.rotuloPessoa != null) Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(6)),
            child: Text('${pessoa == 'marido' ? '♂ ' : pessoa == 'esposa' ? '♀ ' : '♂♀ '}Imagem ${pessoa == 'esposa' ? 'da' : 'do'} ${widget.rotuloPessoa}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
          if (texto0.isNotEmpty) Text(texto0, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, height: 1.3)),
          const SizedBox(height: 8),
          Text('$coments ${coments == 1 ? 'comentário' : 'comentários'} . $visitas ${visitas == 1 ? 'visita' : 'visitas'} . $votos ${votos == 1 ? 'voto' : 'votos'}', style: const TextStyle(color: suave, fontSize: 12.5)),
          const SizedBox(height: 2),
          Text('${f['_pos']}ª de ${widget.total}, postada em ${_dataFoto(f['criado_em'] as String?)}', style: const TextStyle(color: suave, fontSize: 12.5)),
          if (widget.meu) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(children: [
            _acao(Icons.blur_on, 'Borrar Rosto', _borrarRosto),
            _acao(Icons.edit_outlined, 'Editar', _editar),
            _acao(Icons.repeat, 'Repostar', _repostar),
            _acao(Icons.close, 'Excluir', _excluir, cor: erro),
          ])),
          const SizedBox(height: 10),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: visitar, icon: const Icon(Icons.image_outlined, size: 18, color: suave), label: const Text('Visitar', style: TextStyle(color: texto)))),
          if (post != null) ...[
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
              onPressed: widget.meu ? null : votar,
              icon: Icon(widget.meu ? Icons.close : votei ? Icons.check_circle : Icons.check, size: 18, color: votei ? const Color(0xFF51B36A) : suave),
              label: Text(votei ? 'Votado' : 'Votar', style: TextStyle(color: votei ? const Color(0xFF51B36A) : widget.meu ? suave : texto)),
            )),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: () { if (lista == null) { carregarComentarios(); } else { setState(() => lista = null); } }, icon: const Icon(Icons.chat_bubble_outline, size: 17, color: suave), label: const Text('Comentários', style: TextStyle(color: texto)))),
          ],
        ])),
        if (lista != null) Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (lista!.isEmpty) const Text('Sem comentários ainda.', style: TextStyle(color: suave, fontSize: 13)),
          for (final c in lista!) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text.rich(TextSpan(children: [TextSpan(text: '${c['apelido']}: ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: '${c['texto']}')]), style: const TextStyle(fontSize: 13.5))),
        ])),
        if (post != null) Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 12), child: Column(children: [
          TextField(controller: ctl, maxLength: 1024, minLines: 2, maxLines: 4, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Escreva aqui seu comentário para esta foto...', counterText: '')),
          Row(children: [
            Text('${ctl.text.length} de 1024 caracteres', style: const TextStyle(color: suave, fontSize: 12)),
            const Spacer(),
            FilledButton(onPressed: enviando || ctl.text.trim().isEmpty ? null : comentar, child: const Text('Postar Comentário')),
          ]),
        ])) else const SizedBox(height: 12),
      ]),
    );
  }
}
