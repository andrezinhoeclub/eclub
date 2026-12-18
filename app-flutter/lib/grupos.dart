// Grupos (Círculos) nativos: lista, criar, entrar/sair, membros (dono aprova) e mural.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'eventos.dart' show TelaEvento;
import 'radar.dart' show TelaPapoRadar;

Future<List<Map<String, dynamic>>> _rows(String nome, Map<String, dynamic> p) async {
  final r = await sb.rpc(nome, params: p);
  return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

class Grupos extends StatefulWidget {
  const Grupos({super.key});
  @override
  State<Grupos> createState() => _GruposState();
}

const _mesesAbr = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];

class _GruposState extends State<Grupos> {
  bool meus = true, carregando = true, mostrarTopo = false;
  final busca = TextEditingController();
  final rolagem = ScrollController();
  List<Map<String, dynamic>> itens = [], meusC = [], eventos = [];
  int limite = 10;
  String? erro;

  @override
  void initState() {
    super.initState();
    rolagem.addListener(() {
      final v = rolagem.hasClients && rolagem.offset > 380;
      if (v != mostrarTopo && mounted) setState(() => mostrarTopo = v);
    });
    carregar();
  }

  @override
  void dispose() { rolagem.dispose(); busca.dispose(); super.dispose(); }

  Future<List<Map<String, dynamic>>> _eventosDe(String modo) async {
    try { return await _rows('lista_eventos', {'p_modo': modo, 'p_uf': null}); } catch (_) { return []; }
  }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = null; limite = 10; });
    try {
      if (meus) {
        meusC = await _rows('circulos_lista', {'p_busca': null, 'p_meus': true});
        final r = await Future.wait([_eventosDe('agenda'), _eventosDe('meus')]);
        final mapa = <String, Map<String, dynamic>>{};
        for (final e in [...r[0], ...r[1]]) { mapa['${e['id']}'] = e; }
        final agora = DateTime.now();
        eventos = mapa.values.where((e) {
          final fim = DateTime.tryParse('${e['fim'] ?? ''}')?.toLocal() ?? (DateTime.tryParse('${e['inicio'] ?? ''}')?.toLocal() ?? agora).add(const Duration(hours: 8));
          return fim.isAfter(agora);
        }).toList();
        eventos.sort((a, b) => '${a['inicio']}'.compareTo('${b['inicio']}'));
      } else {
        itens = await _rows('circulos_lista', {'p_busca': busca.text.trim().isEmpty ? null : busca.text.trim(), 'p_meus': false});
      }
    } catch (_) { erro = 'Não foi possível carregar os círculos.'; }
    if (mounted) setState(() => carregando = false);
  }

  Future<void> novo() async {
    if (!await liberadoParaCriar(context)) return;
    final id = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const NovoGrupo()));
    if (id != null && mounted) { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaGrupo(id: id))); carregar(); }
  }

  Widget _aba(bool m, String t) => Expanded(
        child: InkWell(
          onTap: () { if (meus != m) { meus = m; carregar(); } },
          child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: meus == m ? ouro : linha, width: meus == m ? 2.5 : 1))), child: Text(t, style: TextStyle(fontSize: 15, color: meus == m ? texto : suave, fontWeight: meus == m ? FontWeight.w700 : FontWeight.w500))),
        ),
      );

  Widget _selo(String t, Color c) => Container(margin: const EdgeInsets.only(right: 6, bottom: 3), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(5)), child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)));

  BoxDecoration get _caixaDec => BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha));

  Widget _cartaoEvento(Map<String, dynamic> e) {
    String? capa;
    try { if (e['capa'] != null && '${e['capa']}'.isNotEmpty) capa = sb.storage.from('eventos').getPublicUrl('${e['capa']}'); } catch (_) {}
    final d = DateTime.tryParse('${e['inicio'] ?? ''}')?.toLocal();
    final conf = (e['confirmados'] ?? 0) as num, msg = (e['mensagens'] ?? 0) as num;
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaEvento(id: (e['id'] as num).toInt()))); carregar(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10), decoration: _caixaDec,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipOval(child: SizedBox(width: 54, height: 54, child: capa != null ? reinv(Image.network(capa, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2, alignment: Alignment.center, child: const Text('🎉', style: TextStyle(fontSize: 22))))) : Container(color: cartao2, alignment: Alignment.center, child: const Text('🎉', style: TextStyle(fontSize: 22))))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(children: [_selo('EVENTO', const Color(0xFF2F9E44)), if (e['sou_dono'] == true) _selo('ADM', const Color(0xFFE8841E))]),
            Text('${e['titulo'] ?? ''}'.toUpperCase(), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text('${e['local'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 13)),
            Text('$conf ${conf == 1 ? 'Confirmado' : 'Confirmados'} • $msg ${msg == 1 ? 'Mensagem' : 'Mensagens'}', style: const TextStyle(color: suave, fontSize: 12.5)),
          ])),
          if (d != null) Text('${d.day} ${_mesesAbr[d.month - 1]}', style: const TextStyle(color: suave, fontSize: 12.5)),
          const Icon(Icons.chevron_right, color: suave, size: 18),
        ]),
      ),
    );
  }

  Widget _cartaoMeu(Map<String, dynamic> g) {
    final pend = g['meu_status'] == 'pendente';
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaGrupo(id: (g['id'] as num).toInt()))); carregar(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10), decoration: _caixaDec,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _iconeCirculo(g),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (g['sou_dono'] == true || pend) Wrap(children: [if (g['sou_dono'] == true) _selo('ADM', const Color(0xFFE8841E)), if (pend) _selo('PEDIDO ENVIADO', const Color(0xFF8A8A8A))]),
            Text('${g['nome']}'.toUpperCase(), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
            if ('${g['descricao'] ?? ''}'.isNotEmpty) Text('${g['descricao']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 13)),
            Text('${g['membros'] ?? 0} ${(g['membros'] ?? 0) == 1 ? 'Membro' : 'Membros'}', style: const TextStyle(color: suave, fontSize: 12.5)),
          ])),
          const Icon(Icons.chevron_right, color: suave, size: 18),
        ]),
      ),
    );
  }

  Widget _iconeCirculo(Map<String, dynamic> g) => Container(
        width: 54, height: 54, alignment: Alignment.center,
        decoration: BoxDecoration(color: g['entrada'] == 'aberta' ? const Color(0x33E0457B) : const Color(0x33A8998A), shape: BoxShape.circle),
        child: Text(g['entrada'] == 'aberta' ? '👥' : '🔒', style: const TextStyle(fontSize: 24)),
      );

  Widget _cartaoOutro(Map<String, dynamic> g) {
    final m = (g['membros'] ?? 0) as num;
    final st = g['meu_status'];
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaGrupo(id: (g['id'] as num).toInt()))); carregar(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), decoration: _caixaDec,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _iconeCirculo(g),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${g['nome']}${st == 'ativo' ? '  ✓' : st == 'pendente' ? '  (pedido enviado)' : ''}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            if ('${g['descricao'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${g['descricao']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 13.5))),
            const SizedBox(height: 6),
            Row(children: [
              Icon(g['entrada'] == 'aberta' ? Icons.groups : Icons.lock_outline, size: 15, color: suave),
              const SizedBox(width: 5),
              Text('Círculo ${g['entrada'] == 'aberta' ? 'Público' : 'Privado'}', style: const TextStyle(color: suave, fontSize: 12.5)),
              const Text('  •  ', style: TextStyle(color: suave)),
              Text('${_milhar(m)} ${m == 1 ? 'Membro' : 'Membros'}', style: const TextStyle(color: suave, fontSize: 12.5)),
            ]),
          ])),
        ]),
      ),
    );
  }

  Widget _fim(String t) => Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.all(14), alignment: Alignment.center, decoration: _caixaDec, child: Text(t, style: const TextStyle(color: suave, fontSize: 13)));

  @override
  Widget build(BuildContext context) {
    final visiveis = itens.length > limite ? itens.sublist(0, limite) : itens;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        RefreshIndicator(
          color: ouro,
          onRefresh: carregar,
          child: ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(10, 8, 10, 24), children: [
            Row(children: [
              const Icon(Icons.bubble_chart_outlined, color: suave),
              const SizedBox(width: 8),
              const Expanded(child: Text('Círculos', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
              TextButton(onPressed: novo, child: const Text('Criar Círculo', style: TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: 14))),
            ]),
            Row(children: [_aba(true, 'Meus Círculos'), _aba(false, 'outros')]),
            const SizedBox(height: 10),
            if (carregando) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: ouro)))
            else if (erro != null) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(erro!, style: const TextStyle(color: suave))))
            else if (meus) ...[
              InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaPapoRadar())),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), decoration: _caixaDec,
                  child: const Row(children: [
                    Text('📍💬', style: TextStyle(fontSize: 26)), SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Bate-papo do Radar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)), Text('Clique aqui para conversar', style: TextStyle(color: suave, fontSize: 13))])),
                    Icon(Icons.chevron_right, color: suave),
                  ]),
                ),
              ),
              for (final e in eventos) _cartaoEvento(e),
              for (final g in meusC) _cartaoMeu(g),
              if (eventos.isEmpty && meusC.isEmpty) _fim('você ainda não participa de nenhum círculo') else _fim('não há mais círculos...'),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF3B6FA0), foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 46)),
                onPressed: () { meus = false; carregar(); },
                child: const Text('Clique aqui para ver mais Círculos', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: const Color(0xFF6E6A68), borderRadius: BorderRadius.circular(8)),
                child: Row(children: [
                  const Expanded(child: Text('Todos os Círculos', style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w600))),
                  Text('${itens.length} ${itens.length == 1 ? 'círculo' : 'círculos'}', style: const TextStyle(color: Colors.white, fontStyle: FontStyle.italic, fontSize: 13)),
                ]),
              ),
              Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: TextField(controller: busca, onSubmitted: (_) => carregar(), textInputAction: TextInputAction.search, decoration: InputDecoration(hintText: 'Buscar círculo', prefixIcon: const Icon(Icons.search), isDense: true, suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: carregar)))),
              if (itens.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('Nenhum círculo encontrado. Que tal criar o primeiro?', textAlign: TextAlign.center, style: TextStyle(color: suave))),
              for (final g in visiveis) _cartaoOutro(g),
              if (itens.length > limite) InkWell(onTap: () => setState(() => limite += 10), child: Container(margin: const EdgeInsets.only(top: 2), padding: const EdgeInsets.all(14), alignment: Alignment.center, decoration: _caixaDec, child: const Text('mostrar mais círculos...', style: TextStyle(fontWeight: FontWeight.w600)))),
            ],
          ]),
        ),
        if (mostrarTopo) Positioned(top: 0, left: 0, right: 0, child: Material(color: cartao, elevation: 4, child: InkWell(
          onTap: () => rolagem.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Row(children: [
            const Icon(Icons.bubble_chart_outlined, color: ouro, size: 28),
            const SizedBox(width: 10),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('CÍRCULOS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              Text('Lista de Círculos', style: TextStyle(color: suave, fontSize: 11.5)),
            ])),
            const Text('TOPO', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 12)),
            const Icon(Icons.keyboard_arrow_up, color: ouro),
          ])),
        ))),
      ]),
    );
  }
}

String _milhar(dynamic n) {
  final s = '${(n is num ? n.toInt() : int.tryParse('$n') ?? 0)}';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) { if (i > 0 && (s.length - i) % 3 == 0) b.write('.'); b.write(s[i]); }
  return b.toString();
}

class NovoGrupo extends StatefulWidget {
  const NovoGrupo({super.key});
  @override
  State<NovoGrupo> createState() => _NovoGrupoState();
}

class _NovoGrupoState extends State<NovoGrupo> {
  final nome = TextEditingController(), desc = TextEditingController();
  String entrada = 'aberta';
  bool ocupado = false;

  Future<void> criar() async {
    if (nome.text.trim().length < 3) { aviso(context, 'O nome precisa ter pelo menos 3 letras.'); return; }
    setState(() => ocupado = true);
    try {
      final id = await sb.rpc('criar_circulo', params: {'p_nome': nome.text.trim(), 'p_descricao': desc.text.trim(), 'p_entrada': entrada});
      if (mounted) Navigator.pop(context, (id as num).toInt());
    } catch (_) { if (mounted) { aviso(context, 'Não foi possível criar o grupo agora.'); setState(() => ocupado = false); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Novo grupo')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          TextField(controller: nome, maxLength: 60, decoration: const InputDecoration(hintText: 'Nome do grupo')),
          const SizedBox(height: 8),
          TextField(controller: desc, minLines: 3, maxLines: 6, decoration: const InputDecoration(hintText: 'Descrição (opcional). Sem nudez e sem menores.')),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            ChoiceChip(label: const Text('⭕ Entrada livre'), selected: entrada == 'aberta', onSelected: (_) => setState(() => entrada = 'aberta')),
            ChoiceChip(label: const Text('✋ Com aprovação'), selected: entrada != 'aberta', onSelected: (_) => setState(() => entrada = 'aprovacao')),
          ]),
          const SizedBox(height: 14),
          FilledButton(onPressed: ocupado ? null : criar, child: Text(ocupado ? 'Criando…' : 'Criar grupo')),
        ]),
      );
}

class TelaGrupo extends StatefulWidget {
  final int id;
  const TelaGrupo({super.key, required this.id});
  @override
  State<TelaGrupo> createState() => _TelaGrupoState();
}

class _TelaGrupoState extends State<TelaGrupo> {
  Map<String, dynamic>? c;
  List<Map<String, dynamic>> membros = [], posts = [];
  bool carregando = true, enviando = false;
  final txt = TextEditingController();
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final r = await _rows('circulo_detalhe', {'p_id': widget.id});
      c = r.isNotEmpty ? r.first : null;
      if (c != null && c!['meu_status'] == 'ativo') {
        membros = await _rows('circulo_membros_lista', {'p_id': widget.id});
        posts = await _rows('circulo_posts_lista', {'p_id': widget.id, 'p_limite': 60});
      } else if (c != null && c!['sou_dono'] == true) {
        membros = await _rows('circulo_membros_lista', {'p_id': widget.id});
      }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<bool> chamar(String nome, Map<String, dynamic> p, {String? ok}) async {
    try { await sb.rpc(nome, params: p); if (ok != null && mounted) aviso(context, ok); return true; }
    catch (e) { if (mounted) aviso(context, 'Não foi possível agora.'); return false; }
  }

  Future<void> postar() async {
    final s = txt.text.trim();
    if (s.isEmpty) return;
    setState(() => enviando = true);
    if (await chamar('circulo_postar', {'p_id': widget.id, 'p_texto': s})) { txt.clear(); await carregar(); }
    if (mounted) setState(() => enviando = false);
  }

  Future<void> bloquear(String autor, String nome) async {
    final ok = await confirmarBloqueio(context, nome);
    if (ok != true) return;
    try { await sb.from('bloqueios').insert({'quem': eu, 'bloqueado': autor}); if (mounted) { aviso(context, 'Perfil bloqueado.'); carregar(); } } catch (_) { if (mounted) aviso(context, 'Não foi possível bloquear.'); }
  }

  @override
  Widget build(BuildContext context) {
    final g = c;
    final ativo = g != null && g['meu_status'] == 'ativo';
    final dono = g != null && g['sou_dono'] == true;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(g?['nome'] ?? 'Grupo')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : g == null
              ? const Center(child: Text('Grupo não encontrado.', style: TextStyle(color: suave)))
              : Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.all(12), children: [
                      Text('${g['nome']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      if ((g['descricao'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${g['descricao']}')),
                      Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('${g['membros']} membro(s) · criado por ${g['dono_apelido']} · ${g['entrada'] == 'aberta' ? 'entrada livre' : 'entra com aprovação do dono'}', style: const TextStyle(color: suave, fontSize: 12))),
                      Wrap(spacing: 8, children: [
                        if (g['meu_status'] == null) FilledButton(onPressed: () async { if (await chamar('entrar_circulo', {'p_id': widget.id})) carregar(); }, child: Text(g['entrada'] == 'aberta' ? 'Entrar no grupo' : 'Pedir para entrar')),
                        if (g['meu_status'] == 'pendente') OutlinedButton(onPressed: () async { if (await chamar('sair_circulo', {'p_id': widget.id})) carregar(); }, child: const Text('Cancelar meu pedido')),
                        if (ativo && !dono) OutlinedButton(onPressed: () async { if (await chamar('sair_circulo', {'p_id': widget.id})) carregar(); }, child: const Text('Sair do grupo')),
                        if (dono) OutlinedButton(
                          onPressed: () async {
                            final ok = await showDialog<bool>(context: context, builder: (x) => AlertDialog(backgroundColor: cartao, title: const Text('Apagar grupo?'), content: const Text('O grupo e todo o mural serão apagados.'), actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Apagar', style: TextStyle(color: erro)))]));
                            if (ok == true && await chamar('apagar_circulo', {'p_id': widget.id}) && mounted) Navigator.pop(context);
                          },
                          child: const Text('Apagar grupo', style: TextStyle(color: erro)),
                        ),
                      ]),
                      if (!ativo && !dono) const Padding(padding: EdgeInsets.only(top: 16), child: Text('O mural é só para quem participa do grupo.', style: TextStyle(color: suave))),
                      if (membros.isNotEmpty) ...[
                        const Padding(padding: EdgeInsets.only(top: 14, bottom: 4), child: Text('Membros', style: TextStyle(color: ouro))),
                        for (final m in membros)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Avatar(caminho: m['foto_perfil'] as String?, apelido: '${m['apelido']}', tam: 32),
                            title: Text('${m['papel'] == 'dono' ? '👑 ' : ''}${m['apelido']}${m['status'] == 'pendente' ? '  (quer entrar)' : ''}'),
                            trailing: dono && m['papel'] != 'dono'
                                ? Row(mainAxisSize: MainAxisSize.min, children: [
                                    if (m['status'] == 'pendente') TextButton(onPressed: () async { await chamar('decidir_membro_circulo', {'p_id': widget.id, 'p_membro': m['membro'], 'p_aceitar': true}); carregar(); }, child: const Text('Aceitar')),
                                    TextButton(onPressed: () async { await chamar('decidir_membro_circulo', {'p_id': widget.id, 'p_membro': m['membro'], 'p_aceitar': false}); carregar(); }, child: Text(m['status'] == 'pendente' ? 'Recusar' : 'Remover', style: const TextStyle(color: suave))),
                                  ])
                                : null,
                          ),
                      ],
                      if (ativo) ...[
                        const Padding(padding: EdgeInsets.only(top: 14, bottom: 4), child: Text('Mural', style: TextStyle(color: ouro))),
                        if (posts.isEmpty) const Text('Nenhuma mensagem ainda. Escreva a primeira!', style: TextStyle(color: suave)),
                        for (final p in posts)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text('${p['apelido']}  ·  ${tempo(p['criado_em'] as String?)}', style: const TextStyle(color: suave, fontSize: 12))),
                                if (p['autor'] != null && p['autor'] != eu)
                                  PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert, size: 18, color: suave),
                                    onSelected: (_) => bloquear('${p['autor']}', '${p['apelido']}'),
                                    itemBuilder: (_) => const [PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))],
                                  ),
                              ]),
                              const SizedBox(height: 4),
                              Text('${p['texto']}'),
                              if (p['posso_apagar'] == true) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () async { await chamar('circulo_apagar_post', {'p_post': p['id']}); carregar(); }, child: const Text('apagar', style: TextStyle(color: suave, fontSize: 12)))),
                            ]),
                          ),
                      ],
                    ]),
                  ),
                  if (ativo)
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                        child: Row(children: [
                          Expanded(child: TextField(controller: txt, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Escreva no mural', isDense: true))),
                          IconButton(onPressed: enviando ? null : postar, icon: const Icon(Icons.send, color: ouro)),
                        ]),
                      ),
                    ),
                ]),
    );
  }
}
