// Feed de publicações: Siga-me ('seguindo') e Últimas ('ultimas').
import 'package:flutter/material.dart';
import 'comum.dart';
import 'social.dart';
import 'postar.dart';
import 'dart:typed_data';

class Feed extends StatefulWidget {
  final String modo;
  final String? autor;
  const Feed({super.key, required this.modo, this.autor});
  @override
  State<Feed> createState() => _FeedState();
}

class _FeedState extends State<Feed> {
  final itens = <Map<String, dynamic>>[];
  bool carregando = false, acabou = false, erroCarga = false;
  String? ultimo;
  final texto_ = TextEditingController();
  bool publicando = false;
  final fotosNovas = <Uint8List>[];

  @override
  void initState() { super.initState(); carregar(true); }

  Future<void> carregar(bool reiniciar) async {
    if (carregando) return;
    setState(() { carregando = true; erroCarga = false; });
    if (reiniciar) { ultimo = null; acabou = false; itens.clear(); }
    try {
      final r = await sb.rpc('feed', params: {'p_modo': widget.modo, 'p_autor': widget.autor, 'p_antes': ultimo, 'p_limite': 15});
      final lista = (r as List).cast<Map<String, dynamic>>();
      itens.addAll(lista);
      if (lista.isNotEmpty) ultimo = lista.last['criado_em'] as String?;
      acabou = lista.length < 15;
    } catch (_) { erroCarga = true; }
    if (mounted) setState(() => carregando = false);
  }

  Future<void> anexar() async {
    if (fotosNovas.length >= 4) { aviso(context, 'No máximo 4 fotos por publicação.'); return; }
    final b = await escolherFoto(context);
    if (b != null && mounted) setState(() => fotosNovas.add(b));
  }

  Future<void> publicar() async {
    final t = texto_.text.trim();
    if ((t.isEmpty && fotosNovas.isEmpty) || publicando) return;
    setState(() => publicando = true);
    final caminhos = <String>[];
    try {
      for (final b in fotosNovas) { caminhos.add(await subirFoto(b, album: 'post', prefixo: 'post-')); }
      await sb.from('posts').insert({'autor': sb.auth.currentUser!.id, 'texto': t.isEmpty ? null : t, 'fotos': caminhos});
      texto_.clear();
      fotosNovas.clear();
      FocusManager.instance.primaryFocus?.unfocus();
      await carregar(true);
    } catch (_) {
      await apagarFotosEnviadas(caminhos);
      if (mounted) aviso(context, 'Não foi possível publicar. Tente de novo.');
    }
    if (mounted) setState(() => publicando = false);
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        color: ouro,
        onRefresh: () => carregar(true),
        child: ListView(children: [
          if (widget.autor == null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: linha))),
              child: Column(children: [
                Row(children: [
                  Expanded(child: TextField(controller: texto_, maxLength: 1000, decoration: const InputDecoration(hintText: 'No que você está pensando?', counterText: ''))),
                  IconButton(onPressed: publicando ? null : anexar, icon: const Icon(Icons.add_a_photo_outlined, color: ouro), tooltip: 'Foto'),
                  FilledButton(onPressed: publicando ? null : publicar, style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408)), child: Text(publicando ? '...' : 'Postar')),
                ]),
                if (fotosNovas.isNotEmpty)
                  SizedBox(
                    height: 76,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      for (var i = 0; i < fotosNovas.length; i++)
                        Stack(children: [
                          Padding(padding: const EdgeInsets.only(top: 8, right: 8), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(fotosNovas[i], width: 64, height: 64, fit: BoxFit.cover))),
                          Positioned(right: 0, top: 0, child: GestureDetector(onTap: () => setState(() => fotosNovas.removeAt(i)), child: const CircleAvatar(radius: 10, backgroundColor: erro, child: Icon(Icons.close, size: 12, color: Colors.white)))),
                        ]),
                    ]),
                  ),
              ]),
            ),
          ...itens.map((p) => Cartao(key: ValueKey(p['id']), p: p, aoMudar: () => carregar(true))),
          if (itens.isEmpty && !carregando) Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(erroCarga ? 'Erro ao carregar as publicações.' : 'Ainda não há publicações.', style: const TextStyle(color: suave)))),
          if (carregando) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: ouro))),
          if (!acabou && !carregando && itens.isNotEmpty) TextButton(onPressed: () => carregar(false), child: const Text('Ver mais', style: TextStyle(color: ouro))),
          const SizedBox(height: 24),
        ]),
      );
}

class Cartao extends StatefulWidget {
  final Map<String, dynamic> p;
  final VoidCallback aoMudar;
  const Cartao({super.key, required this.p, required this.aoMudar});
  @override
  State<Cartao> createState() => _CartaoState();
}

class _CartaoState extends State<Cartao> {
  late bool curti = widget.p['eu_curti'] == true;
  late int curtidas = (widget.p['curtidas'] ?? 0) as int;
  late int comentarios = (widget.p['comentarios'] ?? 0) as int;
  bool comentando = false;
  List<Map<String, dynamic>> lista = [];
  final novo = TextEditingController();

  Map<String, dynamic> get p => widget.p;
  bool get meu => p['autor'] == sb.auth.currentUser?.id;

  Future<void> curtir() async {
    try {
      final r = await sb.rpc('alternar_curtida', params: {'p_post': p['id']});
      setState(() { curti = !curti; curtidas += curti ? 1 : -1; if (curtidas < 0) curtidas = 0; });
      // r traz o estado oficial quando disponível
      if (r is Map && r['curtidas'] is int) setState(() => curtidas = r['curtidas'] as int);
    } catch (_) { if (mounted) aviso(context, 'Sem conexão.'); }
  }

  Future<void> abrirComentarios() async {
    setState(() => comentando = !comentando);
    if (!comentando) return;
    try {
      final r = await sb.rpc('comentarios_do_post', params: {'p_post': p['id']});
      setState(() => lista = (r as List).cast<Map<String, dynamic>>());
    } catch (_) {}
  }

  Future<void> comentar() async {
    final t = novo.text.trim();
    if (t.isEmpty) return;
    try {
      await sb.from('comentarios').insert({'post': p['id'], 'autor': sb.auth.currentUser!.id, 'texto': t});
      novo.clear();
      setState(() => comentarios++);
      final r = await sb.rpc('comentarios_do_post', params: {'p_post': p['id']});
      setState(() => lista = (r as List).cast<Map<String, dynamic>>());
    } catch (_) { if (mounted) aviso(context, 'Não foi possível comentar.'); }
  }

  Future<void> menu() async {
    final op = await showModalBottomSheet<String>(
      context: context, backgroundColor: cartao,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (meu) ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Apagar publicação'), onTap: () => Navigator.pop(c, 'apagar')),
        if (!meu) ListTile(leading: const Icon(Icons.flag_outlined), title: const Text('Denunciar publicação'), onTap: () => Navigator.pop(c, 'denunciar')),
        if (!meu) ListTile(leading: const Icon(Icons.block), title: const Text('Bloquear este perfil'), onTap: () => Navigator.pop(c, 'bloquear')),
      ])),
    );
    if (op == 'apagar') {
      try { await sb.from('posts').delete().eq('id', p['id']); widget.aoMudar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível apagar.'); }
    } else if (op == 'bloquear') {
      final ok = await confirmarBloqueio(context, '${p['apelido'] ?? 'este perfil'}');
      if (ok == true) {
        try { await sb.from('bloqueios').insert({'quem': sb.auth.currentUser!.id, 'bloqueado': p['autor']}); if (mounted) aviso(context, 'Perfil bloqueado.'); widget.aoMudar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível bloquear.'); }
      }
    } else if (op == 'denunciar') {
      try { await sb.rpc('denunciar_post', params: {'p_post': p['id'], 'p_motivo': 'conteudo_improprio'}); if (mounted) aviso(context, 'Denúncia enviada. Obrigado.'); } catch (_) { if (mounted) aviso(context, 'Não foi possível denunciar.'); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fotos = ((p['fotos'] as List?) ?? []).cast<String>();
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
          child: Row(children: [
            GestureDetector(onTap: () { if (p['autor'] != null) Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['autor']}'))); }, child: Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido'] ?? ''}', tam: 38)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['apelido'] ?? ''}${p['uf'] != null ? ' · ${p['uf']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(tempo(p['criado_em'] as String?), style: const TextStyle(color: suave, fontSize: 12)),
            ])),
            IconButton(onPressed: menu, icon: const Icon(Icons.more_vert, color: suave)),
          ]),
        ),
        if ((p['texto'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), child: Text('${p['texto']}')),
        for (final f in fotos) Padding(padding: const EdgeInsets.only(top: 8), child: FotoProtegida(caminho: f, altura: 260)),
        Row(children: [
          TextButton.icon(onPressed: curtir, icon: Icon(curti ? Icons.favorite : Icons.favorite_border, color: curti ? erro : suave, size: 20), label: Text('$curtidas', style: const TextStyle(color: suave))),
          TextButton.icon(onPressed: abrirComentarios, icon: const Icon(Icons.chat_bubble_outline, color: suave, size: 20), label: Text('$comentarios', style: const TextStyle(color: suave))),
        ]),
        if (comentando) Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(children: [
            for (final k in lista) Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${k['apelido'] ?? ''}: ${k['texto'] ?? ''}', style: const TextStyle(fontSize: 13)))),
            Row(children: [
              Expanded(child: TextField(controller: novo, decoration: const InputDecoration(hintText: 'Comentar…', isDense: true))),
              IconButton(onPressed: comentar, icon: const Icon(Icons.send, color: ouro)),
            ]),
          ]),
        ),
      ]),
    );
  }
}
