// Ao Vivo nativo: fotos das últimas 24 h (ver, curtir, comentar, apagar a minha). Postar continua no site por enquanto.
import 'package:flutter/material.dart';
import 'comum.dart';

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
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, title: Text('${widget.autor['apelido']}'), actions: [
        if (!souEu) PopupMenuButton<String>(onSelected: (_) => bloquear(), itemBuilder: (_) => const [PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))]),
      ]),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : itens.isEmpty
              ? const Center(child: Text('Nada no Ao Vivo agora.', style: TextStyle(color: suave)))
              : PageView.builder(
                  controller: pg,
                  itemCount: itens.length,
                  onPageChanged: (k) { setState(() => i = k); _visto(k); },
                  itemBuilder: (c, k) {
                    final it = itens[k];
                    return Column(children: [
                      Expanded(child: SizedBox(width: double.infinity, child: FotoProtegida(caminho: '${it['caminho']}', fit: BoxFit.contain))),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Align(alignment: Alignment.centerLeft, child: Text('${it['titulo'] ?? ''}', style: const TextStyle(fontSize: 14))),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Align(alignment: Alignment.centerLeft, child: Text('${tempo(it['criado_em'] as String?)}${it['cidade'] != null ? ' · 📍 ${it['cidade']}${it['uf'] != null ? ' - ${it['uf']}' : ''}' : ''}  (${k + 1}/${itens.length})', style: const TextStyle(color: suave, fontSize: 12))),
                      ),
                      SafeArea(
                        child: Row(children: [
                          if (!souEu) TextButton(onPressed: () => curtir(it), child: Text('${it['curti'] == true ? '❤️' : '🤍'} ${it['curtidas'] ?? 0}')),
                          TextButton(onPressed: () => comentarios(it), child: Text('💬 ${it['comentarios'] ?? 0}')),
                          Text('👁 ${it['visualizacoes'] ?? 0}', style: const TextStyle(color: suave)),
                          const Spacer(),
                          if (it['posso_apagar'] == true) IconButton(onPressed: () => apagar(it), icon: const Icon(Icons.delete_outline, color: suave)),
                        ]),
                      ),
                    ]);
                  },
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
