// Social: perfil de outro membro, Amigos, Seguidores, Paqueras/Favoritos, Recados, Depoimentos, Anotações.
import 'package:flutter/material.dart';
import 'chat.dart';
import 'comum.dart';
import 'avaliacao.dart';

Future<List<Map<String, dynamic>>> _lista(String nome, [Map<String, dynamic>? p]) async {
  final r = await sb.rpc(nome, params: p);
  return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

String _data(dynamic iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  return d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

String _idDe(Map<String, dynamic> p) => '${p['membro'] ?? p['outro'] ?? p['autor'] ?? p['id']}';

Future<String?> _pedirTexto(BuildContext c, String titulo, String dica, {String inicial = '', String ok = 'Enviar'}) {
  final t = TextEditingController(text: inicial);
  return showDialog<String>(
    context: c,
    builder: (x) => AlertDialog(
      backgroundColor: cartao,
      title: Text(titulo),
      content: TextField(controller: t, minLines: 3, maxLines: 6, maxLength: 2000, decoration: InputDecoration(hintText: dica)),
      actions: [TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(x, t.text.trim()), child: Text(ok))],
    ),
  );
}

class _Pessoa extends StatelessWidget {
  final Map<String, dynamic> p;
  final String sub;
  final List<Widget> botoes;
  const _Pessoa({required this.p, required this.sub, this.botoes = const []});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
        child: Column(children: [
          ListTile(
            leading: Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido'] ?? ''}', tam: 46),
            title: Text('${p['apelido'] ?? ''}${p['uf'] != null ? ' . ${p['uf']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(sub, style: const TextStyle(color: suave, fontSize: 12)),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: _idDe(p)))),
          ),
          if (botoes.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: Wrap(spacing: 8, runSpacing: 4, children: botoes)),
        ]),
      );
}

Widget _bt(String t, VoidCallback f, {bool ouroBt = false}) => ouroBt ? FilledButton(onPressed: f, child: Text(t)) : OutlinedButton(onPressed: f, child: Text(t));

// ---------------------------------------------------------------- Lista genérica com abas
class _ListaAbas extends StatefulWidget {
  final String titulo;
  final List<List<String>> abas; // [chave, rótulo]
  final Future<List<Map<String, dynamic>>> Function(String aba) carregar;
  final Widget Function(BuildContext, String aba, Map<String, dynamic> p, VoidCallback recarregar) item;
  final String vazio;
  final String? aviso;
  const _ListaAbas({required this.titulo, required this.abas, required this.carregar, required this.item, this.vazio = 'Ninguém por aqui.', this.aviso});
  @override
  State<_ListaAbas> createState() => _ListaAbasState();
}

class _ListaAbasState extends State<_ListaAbas> {
  late String aba = widget.abas.first[0];
  List<Map<String, dynamic>> itens = [];
  bool carregando = true, falhou = false;

  @override
  void initState() { super.initState(); recarregar(); }

  Future<void> recarregar() async {
    setState(() { carregando = true; falhou = false; });
    try { itens = await widget.carregar(aba); } catch (_) { itens = []; falhou = true; }
    if (mounted) setState(() => carregando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: Text(widget.titulo)),
        body: Column(children: [
          if (widget.abas.length > 1)
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8), children: [
                for (final a in widget.abas)
                  Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(a[1]), selected: aba == a[0], selectedColor: ouro, labelStyle: TextStyle(color: aba == a[0] ? const Color(0xFF1B1408) : texto), onSelected: (_) { aba = a[0]; recarregar(); })),
              ]),
            ),
          if (widget.aviso != null) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 6), child: Text(widget.aviso!, style: const TextStyle(color: suave, fontSize: 12))),
          Expanded(
            child: carregando
                ? const Center(child: CircularProgressIndicator(color: ouro))
                : itens.isEmpty
                    ? Center(child: Text(falhou ? 'Não foi possível carregar.' : widget.vazio, style: const TextStyle(color: suave)))
                    : RefreshIndicator(onRefresh: recarregar, child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [for (final p in itens) widget.item(context, aba, p, recarregar)])),
          ),
        ]),
      );
}

// ---------------------------------------------------------------- Amigos
class TelaAmigos extends StatelessWidget {
  const TelaAmigos({super.key});
  @override
  Widget build(BuildContext context) => _ListaAbas(
        titulo: 'Meus amigos',
        abas: const [['todos', 'Todos'], ['pedidos', 'Pedidos'], ['intimos', '🔥 Íntimos'], ['reais', 'Reais'], ['virtuais', 'Virtuais'], ['conflitos', 'Conflitos'], ['verificados', '📍 Verificados'], ['enviados', 'Enviados']],
        aviso: 'Amigo Real é quem você conhece pessoalmente. Marcar como Real quem você nunca encontrou pode tirar você da comunidade.',
        vazio: 'Ninguém por aqui.',
        carregar: (aba) => _lista('lista_amigos', {'p_dono': null, 'p_filtro': aba, 'p_tipo': null, 'p_uf': null}),
        item: (c, aba, p, rec) {
          final tipo = {'real': 'Real', 'virtual': 'Virtual', 'conflito': 'Conflito'}['${p['tipo_amizade']}'] ?? '';
          final sub = aba == 'pedidos'
              ? (p['pedido_real'] == true ? 'Diz que conhece você na vida real' : 'Diz que conhece você só no virtual')
              : '${tipo.isEmpty ? '' : 'Amizade $tipo · '}${p['intimo'] == true ? '🔥 ' : ''}${p['gps'] == true ? '📍 ' : ''}${p['cidade'] ?? ''} · desde ${_data(p['desde'])}';
          Future<void> responder(bool aceitar, bool real) async {
            try { await sb.rpc('responder_amizade', params: {'p_id': p['membro'], 'p_aceitar': aceitar, 'p_real': real}); if (c.mounted) aviso(c, aceitar ? 'Agora vocês são amigos ✓' : 'Pedido recusado'); } catch (_) { if (c.mounted) aviso(c, 'Não foi possível.'); }
            rec();
          }
          final bts = <Widget>[];
          if (aba == 'pedidos') {
            bts.addAll([_bt('Conheço no real', () => responder(true, true), ouroBt: true), _bt('Só virtual', () => responder(true, false)), _bt('Recusar', () => responder(false, false))]);
          } else if (aba == 'enviados') {
            bts.add(_bt('Cancelar pedido', () async { try { await sb.rpc('remover_amizade', params: {'p_id': p['membro']}); } catch (_) {} rec(); }));
          } else {
            bts.add(_bt(p['intimo'] == true ? 'Tirar íntimo' : '🔥 Íntimo', () async { try { await sb.rpc('marcar_intimo', params: {'p_id': p['membro'], 'p_sim': p['intimo'] != true}); } catch (_) {} rec(); }));
          }
          return _Pessoa(p: p, sub: sub, botoes: bts);
        },
      );
}

// ---------------------------------------------------------------- Seguidores
class TelaSeguidores extends StatelessWidget {
  const TelaSeguidores({super.key});
  @override
  Widget build(BuildContext context) => _ListaAbas(
        titulo: 'Seguidores',
        abas: const [['me_seguem', 'Me seguem'], ['eu_sigo', 'Eu sigo']],
        carregar: (aba) => _lista('lista_seguidores', {'p_dono': null, 'p_modo': aba, 'p_tipo': null, 'p_uf': null}),
        item: (c, aba, p, rec) => _Pessoa(p: p, sub: '${p['online'] == true ? '🟢 online · ' : ''}${p['cidade'] ?? ''} · desde ${_data(p['desde'])}'),
      );
}

// ---------------------------------------------------------------- Paqueras e favoritos
class TelaPaqueras extends StatelessWidget {
  const TelaPaqueras({super.key});
  @override
  Widget build(BuildContext context) => _ListaAbas(
        titulo: 'Paqueras e favoritos',
        abas: const [['todas', '💘 Todas'], ['retribuidas', '💞 Retribuídas'], ['favoritos', '⭐ Favoritos']],
        aviso: 'Paquera é segredo: a pessoa só fica sabendo se também paquerar você. Favoritos só você vê.',
        carregar: (aba) => aba == 'favoritos' ? _lista('meus_favoritos') : _lista('minhas_paqueras', {'p_modo': aba}),
        item: (c, aba, p, rec) {
          if (aba == 'favoritos') {
            return _Pessoa(p: p, sub: '${p['cidade'] ?? ''}', botoes: [_bt('Tirar ⭐', () async { try { await sb.rpc('favoritar', params: {'p_id': p['membro']}); } catch (_) {} rec(); })]);
          }
          return _Pessoa(p: p, sub: 'paquerado em ${_data(p['criado_em'])}${p['retribuida'] == true ? ' · 💞 Retribuída' : ''}', botoes: [
            if (p['retribuida'] == true) _bt('💬 Conversar', () => Navigator.push(c, MaterialPageRoute(builder: (_) => Conversa(outro: '${p['membro']}', apelido: '${p['apelido']}'))), ouroBt: true),
            _bt('Desfazer', () async { try { await sb.rpc('paquerar', params: {'p_id': p['membro']}); } catch (_) {} rec(); }),
          ]);
        },
      );
}

// ---------------------------------------------------------------- Anotações
class TelaAnotacoes extends StatelessWidget {
  const TelaAnotacoes({super.key});
  @override
  Widget build(BuildContext context) => _ListaAbas(
        titulo: 'Minhas anotações',
        abas: const [['x', 'Anotações']],
        aviso: 'Só você vê. Para anotar, abra o perfil de alguém e toque em Anotação.',
        vazio: 'Você ainda não fez anotações.',
        carregar: (_) => _lista('minhas_anotacoes'),
        item: (c, aba, p, rec) => _Pessoa(p: p, sub: '${p['texto']}\natualizada em ${_data(p['atualizado_em'])}', botoes: [
          _bt('Editar', () async {
            final t = await _pedirTexto(c, 'Anotação', 'Só você vê', inicial: '${p['texto'] ?? ''}', ok: 'Salvar');
            if (t != null) { try { await sb.rpc('salvar_anotacao', params: {'p_id': p['membro'], 'p_texto': t}); } catch (_) {} rec(); }
          }),
          _bt('Apagar', () async { try { await sb.rpc('salvar_anotacao', params: {'p_id': p['membro'], 'p_texto': ''}); } catch (_) {} rec(); }),
        ]),
      );
}

// ---------------------------------------------------------------- Depoimentos
class TelaDepoimentos extends StatelessWidget {
  const TelaDepoimentos({super.key});
  @override
  Widget build(BuildContext context) {
    final eu = sb.auth.currentUser!.id;
    return _ListaAbas(
      titulo: 'Depoimentos',
      abas: const [['recebidos', 'Recebidos'], ['enviados', 'Enviados']],
      aviso: 'Depoimentos só são trocados entre Amigos Reais. Os recebidos só aparecem no seu perfil depois que você aceita.',
      vazio: 'Nenhum depoimento.',
      carregar: (aba) => _lista('depoimentos_de', {'p_id': eu, 'p_modo': aba}),
      item: (c, aba, d, rec) {
        Future<void> acao(Future<dynamic> f, String ok) async { try { await f; if (c.mounted) aviso(c, ok); } catch (_) { if (c.mounted) aviso(c, 'Não foi possível.'); } rec(); }
        return _Pessoa(p: d, sub: '${aba == 'enviados' ? 'para ' : ''}${d['apelido']} · ${_data(d['criado_em'])}${d['status'] == 'pendente' ? ' · ⏳ pendente' : ''}\n${d['texto']}', botoes: [
          if (d['posso_aceitar'] == true) _bt('Aceitar', () => acao(sb.rpc('responder_depoimento', params: {'p_id': d['id'], 'p_aceitar': true}), 'Depoimento aceito ✓'), ouroBt: true),
          if (d['posso_aceitar'] == true) _bt('Recusar', () => acao(sb.rpc('responder_depoimento', params: {'p_id': d['id'], 'p_aceitar': false}), 'Recusado')),
          if (d['posso_aceitar'] != true && d['posso_apagar'] == true) _bt('Apagar', () => acao(sb.rpc('apagar_depoimento', params: {'p_id': d['id']}), 'Apagado')),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------- Recados (mural)
class TelaRecados extends StatefulWidget {
  final String? perfil; // null = meu mural
  const TelaRecados({super.key, this.perfil});
  @override
  State<TelaRecados> createState() => _TelaRecadosState();
}

class _TelaRecadosState extends State<TelaRecados> {
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;
  final eu = sb.auth.currentUser!.id;
  late final String alvo = widget.perfil ?? eu;

  @override
  void initState() {
    super.initState();
    carregar();
    if (alvo == eu) sb.rpc('vi_meus_recados').then((_) {}, onError: (_) {});
  }

  Future<void> carregar() async {
    try { itens = await _lista('recados_do_perfil', {'p_perfil': alvo, 'p_antes': null}); } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> escrever([String? para]) async {
    final t = await _pedirTexto(context, 'Deixar recado', 'Escreva o recado', inicial: para == null ? '' : '');
    if (t == null || t.length < 2) return;
    try { await sb.from('recados').insert({'perfil': para ?? alvo, 'autor': eu, 'texto': t}); if (mounted) aviso(context, 'Recado enviado ✓'); } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
    carregar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: Text(widget.perfil == null ? 'Meus recados' : 'Recados')),
        floatingActionButton: widget.perfil == null ? null : FloatingActionButton.extended(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), icon: const Icon(Icons.edit), label: const Text('Deixar recado'), onPressed: () => escrever()),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : itens.isEmpty
                ? Center(child: Text(widget.perfil == null ? 'Ninguém deixou recado ainda.' : 'Seja o primeiro a deixar um recado!', style: const TextStyle(color: suave)))
                : ListView(padding: const EdgeInsets.only(bottom: 90), children: [
                    for (final r in itens)
                      _Pessoa(p: {...r, 'membro': r['autor']}, sub: '${tempo(r['criado_em'] as String?)}\n${r['texto']}', botoes: [
                        if (r['autor'] != eu) _bt('↩ Responder no mural dele', () => escrever('${r['autor']}')),
                        if (r['autor'] != eu) _bt('💬 Chat', () => Navigator.push(context, MaterialPageRoute(builder: (_) => Conversa(outro: '${r['autor']}', apelido: '${r['apelido']}')))),
                        if (r['posso_apagar'] == true) _bt('Apagar', () async { try { await sb.from('recados').delete().eq('id', r['id']); } catch (_) {} carregar(); }),
                      ]),
                  ]),
      );
}

// ---------------------------------------------------------------- Perfil de outro membro
class PerfilMembro extends StatefulWidget {
  final String id;
  const PerfilMembro({super.key, required this.id});
  @override
  State<PerfilMembro> createState() => _PerfilMembroState();
}

class _PerfilMembroState extends State<PerfilMembro> {
  Map<String, dynamic>? p;
  Map<String, dynamic> r = {}, n = {};
  List<String> medalhas = [];
  bool carregando = true;
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    carregar();
    if (widget.id != eu) sb.rpc('registrar_visita', params: {'p_id': widget.id}).then((_) {}, onError: (_) {});
  }

  Future<void> carregar() async {
    try { p = await sb.from('perfis_publicos').select('id, apelido, tipo, sexo_1, sexo_2, cidade, uf, bio, foto_perfil, ultimo_acesso, procura').eq('id', widget.id).maybeSingle(); } catch (_) {}
    try { final l = await _lista('relacao_com', {'p_id': widget.id}); r = l.isNotEmpty ? l.first : {}; } catch (_) {}
    try { final l = await _lista('numeros_perfil', {'p_id': widget.id}); n = l.isNotEmpty ? l.first : {}; } catch (_) {}
    if (p != null) medalhas = await medalhasDe(widget.id, p!);
    if (mounted) setState(() => carregando = false);
  }

  Future<void> rpc(String nome, Map<String, dynamic> pr, [String? ok]) async {
    try { await sb.rpc(nome, params: pr); if (ok != null && mounted) aviso(context, ok); } catch (e) { if (mounted) aviso(context, 'Não foi possível.'); }
    carregar();
  }

  Future<void> pedirAmizade() async {
    final real = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: cartao,
        title: const Text('Adicionar amigo'),
        content: const Text('Você conhece essa pessoa pessoalmente? Marcar como Amigo Real quem você nunca encontrou é fraude e pode tirar você da comunidade.', style: TextStyle(color: suave)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Só virtual')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Conheço pessoalmente'))],
      ),
    );
    if (real == null) return;
    rpc('pedir_amizade', {'p_id': widget.id, 'p_real': real}, 'Pedido enviado ✓');
  }

  Future<void> bloquear() async {
    final nome = '${p?['apelido'] ?? ''}';
    final ok = await confirmarBloqueio(context, nome);
    if (ok != true) return;
    try { await sb.from('bloqueios').insert({'quem': eu, 'bloqueado': widget.id}); if (mounted) { aviso(context, 'Perfil bloqueado.'); Navigator.pop(context); } } catch (_) { if (mounted) aviso(context, 'Não foi possível bloquear.'); }
  }

  Future<void> denunciar() async {
    try { await sb.rpc('abrir_chamado', params: {'p_assunto': 'Denúncia de perfil ou golpe', 'p_texto': 'Denúncia do perfil ${p?['apelido']} (id ${widget.id}).'}); if (mounted) aviso(context, 'Denúncia enviada. Obrigado.'); } catch (_) { if (mounted) aviso(context, 'Não foi possível denunciar.'); }
  }

  @override
  Widget build(BuildContext context) {
    if (carregando) return Scaffold(appBar: AppBar(backgroundColor: cartao), body: const Center(child: CircularProgressIndicator(color: ouro)));
    if (p == null) return Scaffold(appBar: AppBar(backgroundColor: cartao), body: const Center(child: Text('Perfil não encontrado.', style: TextStyle(color: suave))));
    final meu = widget.id == eu;
    final am = '${r['amizade'] ?? 'nenhuma'}';
    final nome = '${p!['apelido']}';
    final tipoT = {'real': 'Amigo Real', 'virtual': 'Amigo Virtual', 'conflito': 'Conflito'}['${r['tipo']}'] ?? '';
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(nome), actions: [
        if (!meu) PopupMenuButton<String>(
          color: cartao,
          onSelected: (v) => v == 'd' ? denunciar() : bloquear(),
          itemBuilder: (_) => const [PopupMenuItem(value: 'd', child: Text('Denunciar perfil')), PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))],
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(child: Avatar(caminho: p!['foto_perfil'] as String?, apelido: nome, tam: 110)),
        const SizedBox(height: 10),
        Center(child: Text('$nome${p!['uf'] != null ? ' . ${p!['uf']}' : ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
        Center(child: Text([p!['cidade'], p!['uf']].where((e) => e != null && '$e'.isNotEmpty).join(' - '), style: const TextStyle(color: suave))),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _num('${n['seguidores'] ?? 0}', 'Seguidores'),
          _num('${n['seguindo'] ?? 0}', 'Seguindo'),
          _num('${n['publicacoes'] ?? 0}', 'Posts'),
          _num('${r['amigos'] ?? 0}', 'Amigos'),
        ]),
        if (medalhas.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 4, children: [for (final m in medalhas) Chip(label: Text(m, style: const TextStyle(fontSize: 12)), backgroundColor: cartao2, visualDensity: VisualDensity.compact)])),
        if (tipoT.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Center(child: Text('Vocês são: $tipoT${r['intimo'] == true ? ' · 🔥 Íntimo' : ''}', style: const TextStyle(color: ouro)))),
        if ((p!['bio'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text('${p!['bio']}')),
        if (!meu) ...[
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (am == 'nenhuma') _bt('👥 Add amigo', pedirAmizade, ouroBt: true),
            if (am == 'recebida') _bt('Aceitar (conheço)', () => rpc('responder_amizade', {'p_id': widget.id, 'p_aceitar': true, 'p_real': true}, 'Agora vocês são amigos ✓'), ouroBt: true),
            if (am == 'recebida') _bt('Aceitar (virtual)', () => rpc('responder_amizade', {'p_id': widget.id, 'p_aceitar': true, 'p_real': false}, 'Agora vocês são amigos ✓')),
            if (am == 'recebida') _bt('Recusar', () => rpc('responder_amizade', {'p_id': widget.id, 'p_aceitar': false, 'p_real': false})),
            if (am == 'enviada') _bt('Pedido enviado · cancelar', () => rpc('remover_amizade', {'p_id': widget.id}, 'Pedido cancelado')),
            if (am == 'amigos') _bt(r['intimo'] == true ? 'Tirar íntimo' : '🔥 Íntimo', () => rpc('marcar_intimo', {'p_id': widget.id, 'p_sim': r['intimo'] != true})),
            if (am == 'amigos') _bt('Desfazer amizade', () => rpc('remover_amizade', {'p_id': widget.id}, 'Amizade desfeita')),
            _bt(n['sigo'] == true ? 'Seguindo' : 'Seguir', () => rpc('alternar_seguir', {'p_membro': widget.id})),
            _bt(r['retribuida'] == true ? '💞 Retribuída' : r['paquerei'] == true ? '💘 Paquerado' : '💘 Paquerar', () => rpc('paquerar', {'p_id': widget.id})),
            _bt(r['favorito'] == true ? '⭐ Favorito' : '⭐ Favoritar', () => rpc('favoritar', {'p_id': widget.id})),
            _bt('💬 Mensagem', () => Navigator.push(context, MaterialPageRoute(builder: (_) => Conversa(outro: widget.id, apelido: nome))), ouroBt: true),
            _bt('📷 Fotolog', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaFotolog(id: widget.id)))),
            if (am == 'amigos' && r['tipo'] == 'real') _bt('⭐ Avaliar', () async { await avaliarPerfil(context, widget.id); carregar(); }),
            _bt('✉️ Recados', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaRecados(perfil: widget.id)))),
            if (r['posso_depoimento'] == true) _bt('📝 Depoimento', () async {
              final t = await _pedirTexto(context, 'Depoimento para $nome', 'Conte como é a amizade de vocês');
              if (t == null || t.length < 5) return;
              try { final m = await sb.rpc('postar_depoimento', params: {'p_para': widget.id, 'p_texto': t}); if (mounted) aviso(context, '$m'); } catch (e) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
            }),
            _bt('🗒 Anotação', () async {
              final t = await _pedirTexto(context, 'Anotação sobre $nome', 'Só você vê', inicial: '${r['anotacao'] ?? ''}', ok: 'Salvar');
              if (t != null) rpc('salvar_anotacao', {'p_id': widget.id, 'p_texto': t}, 'Anotação salva ✓');
            }),
          ]),
        ],
      ]),
    );
  }

  Widget _num(String v, String t) => Column(children: [Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ouro)), Text(t, style: const TextStyle(color: suave, fontSize: 12))]);
}
