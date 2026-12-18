// Câmera do topo: atividade do Fotolog (comentários, visitas e votos, recebidos e enviados).
import 'package:flutter/material.dart';
import 'aovivo.dart' show VerAoVivo;
import 'avaliacao.dart' show TelaFotolog;
import 'inicio.dart' show Atividades;
import 'comum.dart';
import 'galeria.dart';
import 'rosto.dart' show TelaFotosRosto;
import 'social.dart' show PerfilMembro;

const _rotulosNota = ['', 'Fraco', 'Regular', 'Bom', 'Ótimo', 'Fantástico'];

class TelaAtividadeFotos extends StatefulWidget {
  final VoidCallback aoPostar;
  const TelaAtividadeFotos({super.key, required this.aoPostar});
  @override
  State<TelaAtividadeFotos> createState() => _TelaAtividadeFotosState();
}

class _TelaAtividadeFotosState extends State<TelaAtividadeFotos> {
  String tipo = 'comentarios', dir = 'recebidos', ordem = 'recentes';
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;
  int mostrar = 30;
  final eu = sb.auth.currentUser!.id;
  final ctrl = ScrollController();
  bool topo = false;

  @override
  void initState() {
    super.initState();
    ctrl.addListener(() { final v = ctrl.hasClients && ctrl.offset > 400; if (v != topo && mounted) setState(() => topo = v); });
    // Quem abre esta tela já viu as curtidas e comentários novos: limpa a bolinha da câmera.
    sb.rpc('marcar_visto', params: {'p_chave': 'fotolog'}).then((_) => carregarNotif(), onError: (_) {});
    carregar();
  }

  @override
  void dispose() { ctrl.dispose(); carregarNotif(); super.dispose(); }

  Future<void> carregar() async {
    setState(() { carregando = true; mostrar = 30; });
    try {
      final r = await sb.rpc('fotolog_atividade', params: {'p_tipo': tipo, 'p_dir': dir});
      itens = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) { itens = []; }
    if (mounted) setState(() => carregando = false);
  }

  List<Map<String, dynamic>> get _ordenados {
    final l = [...itens];
    l.sort((a, b) => ordem == 'recentes' ? '${b['quando']}'.compareTo('${a['quando']}') : '${a['quando']}'.compareTo('${b['quando']}'));
    return l;
  }

  String _data(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    String z(int n) => n.toString().padLeft(2, '0');
    return '${z(d.day)}/${z(d.month)}/${d.year} ${z(d.hour)}:${z(d.minute)}h';
  }

  Widget _glifos(Map<String, dynamic> p) {
    final t = '${p['tipo'] ?? ''}';
    final s1 = p['sexo_1'] ?? (t == 'solteira' ? 'F' : (t == 'casal' || t == 'solteiro') ? 'M' : null);
    final s2 = t == 'casal' ? (p['sexo_2'] ?? 'F') : null;
    Widget g(dynamic x) => Text(x == 'M' ? '♂' : '♀', style: TextStyle(color: x == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w800, fontSize: 15));
    return Row(mainAxisSize: MainAxisSize.min, children: [if (s1 != null) g(s1), if (s2 != null) g(s2)]);
  }

  void _abrirFoto(Map<String, dynamic> m) {
    final c = m['caminho'] as String?;
    if (c == null || c.isEmpty) return;
    final dono = dir == 'recebidos' ? eu : '${m['outro']}';
    abrirGaleria(context, [ItemGaleria(c, post: (m['post'] as num?)?.toInt(), dono: dono)], 0).then((_) { if (tipo == 'comentarios') carregar(); });
  }

  Future<void> _avaliar(Map<String, dynamic> m) async {
    int nota = (m['nota'] as num?)?.toInt() ?? 0;
    final r = await showDialog<int>(context: context, builder: (c) => StatefulBuilder(builder: (c, set) => AlertDialog(
      backgroundColor: cartao,
      title: const Text('Avaliar comentário'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 1; i <= 5; i++) IconButton(onPressed: () => set(() => nota = i), icon: Icon(i <= nota ? Icons.star : Icons.star_border, color: ouro, size: 32))]),
        Text(nota == 0 ? 'Toque nas estrelas' : _rotulosNota[nota], style: const TextStyle(color: suave)),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')), TextButton(onPressed: nota == 0 ? null : () => Navigator.pop(c, nota), child: const Text('Salvar'))],
    )));
    if (r == null) return;
    try { await sb.rpc('fotolog_nota_set', params: {'p_comentario': m['id'], 'p_nota': r}); setState(() => m['nota'] = r); } catch (_) { if (mounted) aviso(context, 'Não foi possível avaliar.'); }
  }

  Future<void> _excluir(Map<String, dynamic> m) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Excluir comentário?'),
      content: const Text('O comentário será apagado.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Excluir'))],
    ));
    if (ok != true) return;
    try { await sb.rpc('comentario_apagar', params: {'p_id': m['id']}); setState(() => itens.remove(m)); } catch (_) { if (mounted) aviso(context, 'Não foi possível excluir.'); }
  }

  Widget _estrelas(Map<String, dynamic> m) {
    final nota = (m['nota'] as num?)?.toInt() ?? 0;
    final meu = dir == 'recebidos';
    if (!meu && nota == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        for (var i = 1; i <= 5; i++) Icon(i <= nota ? Icons.star : Icons.star_border, color: ouro, size: 20),
        const SizedBox(width: 8),
        if (nota > 0) Text('$nota ${nota == 1 ? 'Estrela' : 'Estrelas'} (${_rotulosNota[nota]})', style: const TextStyle(color: suave, fontSize: 13))
        else InkWell(onTap: () => _avaliar(m), child: const Text('Avaliar Comentário', style: TextStyle(color: suave, fontSize: 13))),
      ]),
    );
  }

  Widget _item(Map<String, dynamic> m) {
    final uf = '${m['uf'] ?? ''}';
    final id = '${m['outro']}';
    final rec = dir == 'recebidos';
    String corpo;
    if (tipo == 'comentarios') { corpo = '${m['texto'] ?? ''}'; }
    else if (tipo == 'votos') { corpo = rec ? 'votou na sua foto' : 'Você votou nesta foto'; }
    else { corpo = rec ? 'visitou a sua foto' : 'Você visitou esta foto'; }
    final cam = m['caminho'] as String?;
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: id))), child: Avatar(caminho: m['foto_perfil'] as String?, apelido: '${m['apelido'] ?? ''}', tam: 44, emoji: m['tipo'] == 'casal' ? '💑' : m['tipo'] == 'solteira' ? '👩' : '👨')),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [_glifos(m), const SizedBox(width: 4), Flexible(child: Text('${m['apelido'] ?? ''}${uf.isNotEmpty ? ' . $uf' : ''}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)))]),
          const SizedBox(height: 2),
          Text(corpo, style: TextStyle(fontSize: 15, color: tipo == 'comentarios' ? null : suave)),
          if (tipo == 'comentarios') _estrelas(m),
          const SizedBox(height: 6),
          Wrap(spacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(_data(m['quando']), style: const TextStyle(color: suave, fontSize: 12)),
            if (tipo == 'comentarios') InkWell(onTap: () => _abrirFoto(m), child: const Text('Responder', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
            if (tipo == 'comentarios') InkWell(onTap: () => _excluir(m), child: const Text('Excluir', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
          ]),
        ])),
        if (cam != null && cam.isNotEmpty) ...[
          const SizedBox(width: 8),
          GestureDetector(onTap: () => _abrirFoto(m), child: ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox(width: 68, height: 68, child: FotoProtegida(caminho: cam, altura: 68)))),
        ],
      ]),
    );
  }

  Widget _aba(String v, String rot, bool tipoAba) {
    final ativo = (tipoAba ? tipo : dir) == v;
    return Expanded(child: InkWell(
      onTap: () { if (ativo) return; setState(() { if (tipoAba) { tipo = v; } else { dir = v; } }); carregar(); },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: ativo ? cartao2 : cartao, border: Border(bottom: BorderSide(color: ativo ? ouro : linha, width: ativo ? 2 : 1))),
        child: Center(child: Text(rot, style: TextStyle(fontWeight: ativo ? FontWeight.w800 : FontWeight.w500, color: ativo ? ouro : null))),
      ),
    ));
  }

  Future<void> _abrirMeuAoVivo() async {
    try { await sb.rpc('marcar_visto', params: {'p_chave': 'aovivo'}); } catch (_) {}
    carregarNotif();
    try {
      final p = await sb.from('perfis').select('apelido, tipo, foto_perfil').eq('id', eu).maybeSingle();
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => VerAoVivo(autor: {'autor': eu, 'apelido': p?['apelido'] ?? '', 'tipo': p?['tipo'], 'foto_perfil': p?['foto_perfil'], 'eu': true})));
    } catch (_) { if (mounted) aviso(context, 'Não foi possível abrir agora.'); }
    carregarNotif();
  }

  Widget _linha(IconData ic, String t, VoidCallback f, {int badge = 0}) => InkWell(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
          child: Row(children: [Icon(ic, color: ouro, size: 28), const SizedBox(width: 14), Expanded(child: Text(t, style: const TextStyle(fontSize: 16))), if (badge > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: erro, borderRadius: BorderRadius.circular(10)), child: Text(bolinhaTxt(badge), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)))]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l = _ordenados;
    final vis = l.take(mostrar).toList();
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('📷 FOTOLOG', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
      floatingActionButton: topo ? FloatingActionButton.small(backgroundColor: cartao2, onPressed: () => ctrl.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut), child: const Icon(Icons.keyboard_arrow_up, color: ouro)) : null,
      body: RefreshIndicator(
        color: ouro,
        onRefresh: carregar,
        child: ListView(controller: ctrl, padding: const EdgeInsets.only(bottom: 30), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: FilledButton(
              onPressed: widget.aoPostar,
              style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('Postar Foto, Vídeo ou Rosto', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ),
          _linha(Icons.photo_camera_outlined, 'Meu Fotolog', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaFotolog()))),
          _linha(Icons.face_retouching_natural, 'Fotos de Rosto', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaFotosRosto()))),
          ValueListenableBuilder<Map<String, int>>(valueListenable: notif, builder: (_, n, __) => (n['aovivo'] ?? 0) > 0 ? _linha(Icons.bolt, 'Meu Ao Vivo (novidades)', _abrirMeuAoVivo, badge: n['aovivo'] ?? 0) : const SizedBox.shrink()),
          _linha(Icons.favorite_border, 'Curtidas, comentários e seguidores', () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('ATIVIDADES')), body: const SingleChildScrollView(child: Atividades()))))),
          Container(
            margin: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
            child: Row(children: [
              const Text('Meu Fotolog', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const Spacer(),
              PopupMenuButton<String>(
                onSelected: (v) => setState(() => ordem = v),
                itemBuilder: (_) => const [PopupMenuItem(value: 'recentes', child: Text('mais recentes')), PopupMenuItem(value: 'antigos', child: Text('mais antigos'))],
                child: Row(children: [Text(ordem == 'recentes' ? 'mais recentes' : 'mais antigos', style: const TextStyle(color: suave)), const Icon(Icons.keyboard_arrow_down, color: suave)]),
              ),
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: Row(children: [_aba('comentarios', 'Comentários', true), _aba('visitas', 'Visitas', true), _aba('votos', 'Votos', true)])),
          Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 4), child: Row(children: [_aba('recebidos', '↓ Recebidos', false), _aba('enviados', '↑ Enviados', false)])),
          if (carregando) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: ouro)))
          else if (l.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('Nada por aqui ainda.', textAlign: TextAlign.center, style: TextStyle(color: suave)))
          else ...[
            for (final m in vis) _item(m),
            if (l.length > mostrar) Padding(padding: const EdgeInsets.all(12), child: OutlinedButton(onPressed: () => setState(() => mostrar += 30), child: const Text('mostrar mais…'))),
          ],
        ]),
      ),
    );
  }
}
