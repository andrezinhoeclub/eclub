// Galeria de fotos em tela cheia (igual à do APK): passar para o lado, marca d'água, curtir e comentar.
import 'package:flutter/material.dart';
import 'comum.dart';

class ItemGaleria {
  final String caminho;
  final int? post; // quando é foto de uma publicação: habilita curtir/comentar
  final String? texto, criadoEm, dono;
  int curtidas, comentarios;
  bool euCurti;
  ItemGaleria(this.caminho, {this.post, this.texto, this.criadoEm, this.dono, this.curtidas = 0, this.comentarios = 0, this.euCurti = false});
}

Future<void> abrirGaleria(BuildContext context, List<ItemGaleria> itens, int inicio, {void Function(ItemGaleria)? aoMudar}) {
  if (itens.isEmpty) return Future.value();
  return Navigator.of(context).push(PageRouteBuilder(
    opaque: true,
    pageBuilder: (_, __, ___) => _Galeria(itens: itens, inicio: inicio.clamp(0, itens.length - 1), aoMudar: aoMudar),
    transitionsBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
  ));
}

class _Galeria extends StatefulWidget {
  final List<ItemGaleria> itens;
  final int inicio;
  final void Function(ItemGaleria)? aoMudar;
  const _Galeria({required this.itens, required this.inicio, this.aoMudar});
  @override
  State<_Galeria> createState() => _GaleriaState();
}

class _GaleriaState extends State<_Galeria> {
  late final PageController pc = PageController(initialPage: widget.inicio);
  late int i = widget.inicio;
  bool comentando = false, zoom = false;
  List<Map<String, dynamic>> lista = [];
  final novo = TextEditingController();
  final eu = sb.auth.currentUser?.id;

  ItemGaleria get it => widget.itens[i];

  @override
  void dispose() { pc.dispose(); novo.dispose(); super.dispose(); }

  Future<void> curtir() async {
    final x = it;
    if (x.post == null) return;
    try {
      final r = await sb.rpc('alternar_curtida', params: {'p_post': x.post});
      final l = (r is List && r.isNotEmpty) ? r.first : r;
      setState(() {
        if (l is Map) { x.euCurti = l['curtido'] == true; x.curtidas = (l['total'] as num?)?.toInt() ?? x.curtidas; }
        else { x.euCurti = !x.euCurti; x.curtidas += x.euCurti ? 1 : -1; }
      });
      widget.aoMudar?.call(x);
    } catch (_) { if (mounted) aviso(context, 'Não foi possível curtir.'); }
  }

  Future<void> carregarComentarios() async {
    try {
      final r = await sb.rpc('comentarios_do_post', params: {'p_post': it.post});
      if (mounted) setState(() => lista = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {}
  }

  Future<void> comentar() async {
    final t = novo.text.trim();
    final x = it;
    if (t.isEmpty || x.post == null) return;
    try {
      await sb.from('comentarios').insert({'post': x.post, 'autor': eu, 'texto': t});
      novo.clear();
      setState(() => x.comentarios++);
      widget.aoMudar?.call(x);
      carregarComentarios();
    } catch (e) { if (mounted) aviso(context, '$e'.contains('Limite') ? 'Limite de comentários atingido.' : 'Não foi possível comentar.'); }
  }

  @override
  Widget build(BuildContext context) {
    final x = it;
    final leg = [x.texto, x.criadoEm != null ? tempo(x.criadoEm) : null].where((e) => e != null && e.isNotEmpty).join(' · ');
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(children: [
          Row(children: [
            const SizedBox(width: 14),
            Text(widget.itens.length > 1 ? '${i + 1} de ${widget.itens.length}' : '', style: const TextStyle(color: Colors.white70)),
            const Spacer(),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('✕ Fechar', style: TextStyle(color: Colors.white))),
          ]),
          Expanded(
            child: PageView.builder(
              controller: pc,
              physics: zoom ? const NeverScrollableScrollPhysics() : null,
              itemCount: widget.itens.length,
              onPageChanged: (n) => setState(() { i = n; comentando = false; lista = []; }),
              itemBuilder: (c, n) => InteractiveViewer(
                minScale: 1, maxScale: 4,
                onInteractionEnd: (d) => setState(() => zoom = false),
                onInteractionStart: (d) => setState(() => zoom = d.pointerCount > 1),
                child: Center(child: FotoProtegida(caminho: widget.itens[n].caminho, fit: BoxFit.contain)),
              ),
            ),
          ),
          if (leg.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 2), child: Align(alignment: Alignment.centerLeft, child: Text(leg, style: const TextStyle(color: Colors.white70, fontSize: 13)))),
          if (x.post != null)
            Row(children: [
              TextButton(
                onPressed: x.dono != null && x.dono == eu ? null : curtir,
                child: Text(x.dono != null && x.dono == eu ? '❤️ ${x.curtidas} ${x.curtidas == 1 ? 'curtida' : 'curtidas'}' : '${x.euCurti ? '❤️ Curtiu' : '🤍 Curtir'}${x.curtidas > 0 ? ' (${x.curtidas})' : ''}', style: TextStyle(color: x.euCurti ? erro : Colors.white)),
              ),
              TextButton(
                onPressed: () { setState(() => comentando = !comentando); if (comentando) carregarComentarios(); },
                child: Text('💬 Comentar${x.comentarios > 0 ? ' (${x.comentarios})' : ''}', style: const TextStyle(color: Colors.white)),
              ),
            ]),
          if (comentando && x.post != null)
            Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.32),
              color: const Color(0xFF151210),
              padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + MediaQuery.of(context).viewInsets.bottom),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: ListView(shrinkWrap: true, children: [
                  if (lista.isEmpty) const Text('Nenhum comentário ainda.', style: TextStyle(color: suave)),
                  for (final k in lista) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${k['apelido'] ?? ''}: ${k['texto'] ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 13.5))),
                ])),
                Row(children: [
                  Expanded(child: TextField(controller: novo, maxLength: 1000, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(hintText: 'Escreva um comentário…', isDense: true, counterText: ''))),
                  IconButton(onPressed: comentar, icon: const Icon(Icons.send, color: ouro)),
                ]),
              ]),
            ),
        ]),
      ),
    );
  }
}
