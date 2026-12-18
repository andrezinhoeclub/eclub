// Ao Vivo nativo: fotos das últimas 24 h (ver, curtir, comentar, apagar a minha, postar e ver quem viu).
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'comum.dart';
import 'postar.dart';
import 'radar.dart' show posicaoSilenciosa, cidadeDe;

Future<List<Map<String, dynamic>>> _rows(String nome, Map<String, dynamic> p) async {
  final r = await sb.rpc(nome, params: p);
  return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

class TelaAoVivo extends StatefulWidget {
  const TelaAoVivo({super.key});
  @override
  State<TelaAoVivo> createState() => _TelaAoVivoState();
}

class _TelaAoVivoState extends State<TelaAoVivo> {
  List<Map<String, dynamic>> autores = [];
  bool carregando = true;
  String? erro;
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = null; });
    try {
      autores = await _rows('aovivo_barra', {'p_uf': null, 'p_limite': 60, 'p_pular': 0});
      final fotos = await linksFotos(autores.map((e) => e['foto_perfil'] as String?));
      for (final a in autores) { a['_url'] = fotos[a['foto_perfil']]; }
    } catch (_) { erro = 'Não foi possível carregar o Ao Vivo.'; }
    if (mounted) setState(() => carregando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Ao Vivo')),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : erro != null
                ? Center(child: Text(erro!, style: const TextStyle(color: suave)))
                : RefreshIndicator(
                    color: ouro,
                    onRefresh: carregar,
                    child: ListView(padding: const EdgeInsets.all(12), children: [
                      const Text('Fotos das últimas 24 horas. Toque numa pessoa para ver. Para postar, use o site por enquanto.', style: TextStyle(color: suave, fontSize: 12)),
                      const SizedBox(height: 12),
                      if (autores.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('Ninguém no Ao Vivo agora.', textAlign: TextAlign.center, style: TextStyle(color: suave)))
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: autores.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 12, crossAxisSpacing: 8, childAspectRatio: 0.78),
                          itemBuilder: (c, i) {
                            final a = autores[i];
                            final novo = (a['nao_vistos'] ?? 0) is num && (a['nao_vistos'] as num) > 0;
                            return GestureDetector(
                              onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => VerAoVivo(autor: a))); carregar(); },
                              child: Column(children: [
                                Container(
                                  padding: const EdgeInsets.all(2.5),
                                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: novo ? ouro : linha, width: 2)),
                                  child: Avatar(caminho: a['foto_perfil'] as String?, apelido: '${a['apelido']}', tam: 56),
                                ),
                                const SizedBox(height: 4),
                                Text('${a['apelido']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                              ]),
                            );
                          },
                        ),
                    ]),
                  ),
      );
}

class VerAoVivo extends StatefulWidget {
  final Map<String, dynamic> autor;
  const VerAoVivo({super.key, required this.autor});
  @override
  State<VerAoVivo> createState() => _VerAoVivoState();
}

class _VerAoVivoState extends State<VerAoVivo> {
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;
  final pg = PageController();
  int i = 0;
  final eu = sb.auth.currentUser!.id;

  String get autorId => '${widget.autor['autor']}';

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try { itens = await _rows('aovivo_de', {'p_autor': autorId}); } catch (_) {}
    if (mounted) setState(() => carregando = false);
    if (itens.isNotEmpty) _visto(0);
  }

  void _visto(int k) {
    final it = itens[k];
    if (it['visto'] != true && autorId != eu) { it['visto'] = true; sb.rpc('aovivo_ver', params: {'p_id': it['id']}); }
  }

  Future<void> curtir(Map<String, dynamic> it) async {
    try {
      final r = await sb.rpc('aovivo_curtir', params: {'p_id': it['id']});
      final x = (r is List && r.isNotEmpty) ? r.first : r;
      if (x is Map) setState(() { it['curti'] = x['curti']; it['curtidas'] = x['total']; });
    } catch (_) { if (mounted) aviso(context, 'Não foi possível curtir.'); }
  }

  Future<void> apagar(Map<String, dynamic> it) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(backgroundColor: cartao, title: const Text('Apagar foto do Ao Vivo?'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Apagar', style: TextStyle(color: erro)))]));
    if (ok != true) return;
    try {
      final r = await sb.rpc('aovivo_apagar', params: {'p_id': it['id']});
      if (r is String && r.isNotEmpty) { try { await sb.storage.from('fotos').remove([r]); } catch (_) {} }
      if (mounted) { aviso(context, 'Foto apagada ✓'); Navigator.pop(context); }
    } catch (_) { if (mounted) aviso(context, 'Não foi possível apagar.'); }
  }

  Future<void> bloquear() async {
    final nome = '${widget.autor['apelido']}';
    final ok = await confirmarBloqueio(context, nome);
    if (ok != true) return;
    try { await sb.from('bloqueios').insert({'quem': eu, 'bloqueado': autorId}); if (mounted) { aviso(context, 'Perfil bloqueado.'); Navigator.pop(context); } } catch (_) { if (mounted) aviso(context, 'Não foi possível bloquear.'); }
  }

  void comentarios(Map<String, dynamic> it) {
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: cartao, builder: (_) => _Comentarios(item: it, aoMudar: () => setState(() {})));
  }

  @override
  Widget build(BuildContext context) {
    final souEu = autorId == eu;
    final tp = '${widget.autor['tipo'] ?? ''}';
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : itens.isEmpty
                ? Stack(children: [
                    const Center(child: Text('Nada no Ao Vivo agora.', style: TextStyle(color: suave))),
                    Positioned(top: 6, right: 6, child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white70))),
                  ])
                : Column(children: [
                    // barras de progresso (uma por foto)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                      child: Row(children: [
                        for (var k = 0; k < itens.length; k++)
                          Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: k <= i ? Colors.white : Colors.white24, borderRadius: BorderRadius.circular(2)))),
                      ]),
                    ),
                    // cabeçalho: foto, nome, tempo, menu, fechar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 4, 6),
                      child: Row(children: [
                        Avatar(caminho: widget.autor['foto_perfil'] as String?, apelido: '${widget.autor['apelido']}', tam: 36, emoji: tp == 'casal' ? '💑' : tp == 'solteira' ? '👩' : '👨'),
                        const SizedBox(width: 10),
                        Expanded(child: Text.rich(TextSpan(children: [
                          TextSpan(text: '${widget.autor['apelido']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(text: '  ${tempo(itens[i]['criado_em'] as String?)}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        ]), maxLines: 1, overflow: TextOverflow.ellipsis)),
                        if (!souEu) PopupMenuButton<String>(onSelected: (_) => bloquear(), itemBuilder: (_) => const [PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))]),
                        if (itens[i]['posso_apagar'] == true) IconButton(onPressed: () => apagar(itens[i]), icon: const Icon(Icons.delete_outline, color: Colors.white70)),
                        IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white70)),
                      ]),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: pg,
                        itemCount: itens.length,
                        onPageChanged: (k) { setState(() => i = k); _visto(k); },
                        itemBuilder: (c, k) {
                          final it = itens[k];
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) {
                              final w = MediaQuery.of(context).size.width;
                              if (d.localPosition.dx < w * .3) { if (k > 0) pg.previousPage(duration: const Duration(milliseconds: 200), curve: Curves.easeOut); }
                              else if (k < itens.length - 1) { pg.nextPage(duration: const Duration(milliseconds: 200), curve: Curves.easeOut); }
                              else { Navigator.pop(context); }
                            },
                            child: Stack(children: [
                              Positioned.fill(child: FotoProtegida(caminho: '${it['caminho']}', fit: BoxFit.contain)),
                              Positioned(
                                left: 10, top: 6,
                                child: Container(
                                  constraints: const BoxConstraints(maxWidth: 240),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                    if (it['cidade'] != null) Text('📍 ${it['cidade']}${it['uf'] != null ? ' - ${it['uf']}' : ''}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                                    Text('${it['visualizacoes'] ?? 0} ${(it['visualizacoes'] ?? 0) == 1 ? 'visualização' : 'visualizações'}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                                    if ('${it['titulo'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${it['titulo']}', style: const TextStyle(fontSize: 14))),
                                  ]),
                                ),
                              ),
                            ]),
                          );
                        },
                      ),
                    ),
                    // barra de baixo: Comentários, Curtidas, coração
                    Builder(builder: (_) {
                      final it = itens[i];
                      return Container(
                        margin: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          Expanded(child: TextButton(onPressed: () => comentarios(it), child: Text('Comentários (${it['comentarios'] ?? 0})', style: const TextStyle(color: Color(0xFF333333), fontSize: 13.5)))),
                          Expanded(child: TextButton(onPressed: souEu ? () => quemViu(context, it) : null, child: Text('Curtidas (${it['curtidas'] ?? 0})', style: const TextStyle(color: Color(0xFF333333), fontSize: 13.5)))),
                          if (!souEu) IconButton(onPressed: () => curtir(it), icon: Icon(it['curti'] == true ? Icons.favorite : Icons.favorite_border, color: it['curti'] == true ? const Color(0xFFE0457B) : Colors.grey)),
                          if (souEu) const SizedBox(width: 8),
                        ]),
                      );
                    }),
                  ]),
      ),
    );
  }
}

class _Comentarios extends StatefulWidget {
  final Map<String, dynamic> item;
  final VoidCallback aoMudar;
  const _Comentarios({required this.item, required this.aoMudar});
  @override
  State<_Comentarios> createState() => _ComentariosState();
}

class _ComentariosState extends State<_Comentarios> {
  List<Map<String, dynamic>> lista = [];
  final txt = TextEditingController();
  bool carregando = true;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try { lista = await _rows('aovivo_lista_comentarios', {'p_id': widget.item['id']}); } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> enviar() async {
    final s = txt.text.trim();
    if (s.isEmpty) return;
    try {
      await sb.rpc('aovivo_comentar', params: {'p_id': widget.item['id'], 'p_texto': s});
      txt.clear();
      widget.item['comentarios'] = ((widget.item['comentarios'] ?? 0) as num) + 1;
      widget.aoMudar();
      carregar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível comentar.'); }
  }

  Future<void> apagar(dynamic id) async {
    try {
      await sb.rpc('aovivo_apagar_comentario', params: {'p_id': id});
      widget.item['comentarios'] = (((widget.item['comentarios'] ?? 1) as num) - 1).clamp(0, 99999);
      widget.aoMudar();
      carregar();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: 420,
          child: Column(children: [
            const Padding(padding: EdgeInsets.all(12), child: Text('Comentários', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
            Expanded(
              child: carregando
                  ? const Center(child: CircularProgressIndicator(color: ouro))
                  : lista.isEmpty
                      ? const Center(child: Text('Nenhum comentário ainda.', style: TextStyle(color: suave)))
                      : ListView(children: [
                          for (final c in lista)
                            ListTile(
                              dense: true,
                              leading: Avatar(caminho: c['foto_perfil'] as String?, apelido: '${c['apelido']}', tam: 30),
                              title: Text('${c['apelido']}', style: const TextStyle(fontSize: 12, color: suave)),
                              subtitle: Text('${c['texto']}', style: const TextStyle(color: texto)),
                              trailing: c['posso_apagar'] == true ? IconButton(icon: const Icon(Icons.close, size: 16, color: suave), onPressed: () => apagar(c['id'])) : null,
                            ),
                        ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: Row(children: [
                Expanded(child: TextField(controller: txt, maxLength: 500, buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null, decoration: const InputDecoration(hintText: 'Escreva um comentário', isDense: true))),
                IconButton(onPressed: enviar, icon: const Icon(Icons.send, color: ouro)),
              ]),
            ),
          ]),
        ),
      );
}


/// Lista de quem viu uma foto do meu Ao Vivo.
Future<void> quemViu(BuildContext context, Map<String, dynamic> it) async {
  List<Map<String, dynamic>> l = [];
  try { l = await _rows('aovivo_quem_viu', {'p_id': it['id']}); } catch (_) {}
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context, backgroundColor: cartao, isScrollControlled: true,
    builder: (c) => SafeArea(child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .6),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(14), child: Text('Quem viu (${it['visualizacoes'] ?? l.length})', style: const TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: 16))),
        if (l.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Ninguém viu ainda.', style: TextStyle(color: suave)))
        else Flexible(child: ListView(shrinkWrap: true, children: [
          for (final v in l) ListTile(
            leading: Avatar(caminho: v['foto_perfil'] as String?, apelido: '${v['apelido']}', emoji: v['tipo'] == 'casal' ? '💑' : v['tipo'] == 'solteira' ? '👩' : '👨'),
            title: Text('${v['apelido']}'),
            subtitle: Text(tempo(v['visto_em'] as String?), style: const TextStyle(color: suave, fontSize: 12)),
            trailing: v['curtiu'] == true ? const Text('❤️') : null,
          ),
        ])),
      ]),
    )),
  );
}

/// Apaga do cofre as minhas fotos do Ao Vivo que passaram de 24 horas.
Future<void> limparAoVivo() async {
  try {
    final r = await sb.rpc('aovivo_limpar');
    if (r is List && r.isNotEmpty) await sb.storage.from('fotos').remove(r.map((e) => '$e').toList());
  } catch (_) {}
}

/// Postar no CL Ao Vivo (a foto fica 24 horas e mostra a cidade; atualiza o Radar).
class TelaPostarAoVivo extends StatefulWidget {
  const TelaPostarAoVivo({super.key});
  @override
  State<TelaPostarAoVivo> createState() => _TelaPostarAoVivoState();
}

class _TelaPostarAoVivoState extends State<TelaPostarAoVivo> {
  Uint8List? foto;
  final legenda = TextEditingController();
  bool enviando = false;
  String msg = '';

  Future<void> escolher() async {
    final b = await escolherFoto(context);
    if (b != null && mounted) setState(() { foto = b; msg = ''; });
  }

  Future<void> publicar() async {
    if (foto == null) return;
    setState(() { enviando = true; msg = 'Atualizando o Radar (localização)…'; });
    String? caminho;
    try {
      final pos = await posicaoSilenciosa();
      if (pos == null) throw 'Ligue o GPS e permita a localização para postar no Ao Vivo.';
      await sb.rpc('radar_atualizar', params: {'p_lat': pos.latitude, 'p_lng': pos.longitude, 'p_precisao': pos.accuracy.round()});
      final c = await cidadeDe(pos);
      if (mounted) setState(() => msg = 'Enviando a foto…');
      caminho = await subirFoto(foto!, album: 'aovivo', prefixo: 'aovivo-');
      await sb.rpc('aovivo_postar', params: {'p_caminho': caminho, 'p_titulo': legenda.text.trim().isEmpty ? null : legenda.text.trim(), 'p_cidade': c['cidade'] == '' ? null : c['cidade'], 'p_uf': c['uf'] == '' ? null : c['uf']});
      if (mounted) { aviso(context, 'Foto publicada no Ao Vivo ✓'); Navigator.pop(context, true); }
      return;
    } catch (e) {
      if (caminho != null) { try { await sb.from('fotos').delete().eq('caminho', caminho); await sb.storage.from('fotos').remove([caminho]); } catch (_) {} }
      final t = '$e';
      msg = t.startsWith('Ligue') ? t : (t.contains('RADAR') || t.contains('limite') ? 'Não foi possível publicar agora (limite ou Radar desligado).' : 'Não foi possível publicar. Tente de novo.');
    }
    if (mounted) setState(() => enviando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('📸 Postar no CL Ao Vivo')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          const Text('A foto fica no Ao Vivo por 24 horas e mostra a sua cidade. Ao publicar, a sua localização do Radar é atualizada.', style: TextStyle(color: suave, fontSize: 13)),
          const SizedBox(height: 10),
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)), child: const Text('🚫 Proibido rosto à mostra. Ao escolher a foto, o app procura os rostos e esconde; confira antes de publicar.', style: TextStyle(color: suave, fontSize: 12.5))),
          const SizedBox(height: 12),
          if (foto != null) GestureDetector(onTap: escolher, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: reinv(Image.memory(foto!, height: 280, fit: BoxFit.cover)))),
          OutlinedButton.icon(onPressed: enviando ? null : escolher, icon: const Icon(Icons.add_a_photo_outlined), label: Text(foto == null ? 'Tirar foto ou escolher da galeria' : 'Trocar foto')),
          const SizedBox(height: 10),
          TextField(controller: legenda, maxLength: 150, decoration: const InputDecoration(hintText: 'Legenda (opcional)')),
          if (msg.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(msg, style: const TextStyle(color: suave))),
          FilledButton(onPressed: foto == null || enviando ? null : publicar, child: Text(enviando ? 'Publicando…' : 'Publicar no Ao Vivo')),
        ]),
      );
}
