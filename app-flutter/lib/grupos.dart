// Grupos (Círculos) nativos: lista, criar, entrar/sair, membros (dono aprova) e mural.
import 'package:flutter/material.dart';
import 'comum.dart';

Future<List<Map<String, dynamic>>> _rows(String nome, Map<String, dynamic> p) async {
  final r = await sb.rpc(nome, params: p);
  return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

class Grupos extends StatefulWidget {
  const Grupos({super.key});
  @override
  State<Grupos> createState() => _GruposState();
}

class _GruposState extends State<Grupos> {
  bool meus = false, carregando = true;
  final busca = TextEditingController();
  List<Map<String, dynamic>> itens = [];
  String? erro;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = null; });
    try { itens = await _rows('circulos_lista', {'p_busca': busca.text.trim().isEmpty ? null : busca.text.trim(), 'p_meus': meus}); }
    catch (_) { erro = 'Não foi possível carregar os grupos.'; }
    if (mounted) setState(() => carregando = false);
  }

  Future<void> novo() async {
    if (!await liberadoParaCriar(context)) return;
    final id = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const NovoGrupo()));
    if (id != null && mounted) { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaGrupo(id: id))); carregar(); }
  }

  Widget chip(String t, bool m) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(t), selected: meus == m, onSelected: (_) { meus = m; carregar(); }, selectedColor: const Color(0x33D6B26E), backgroundColor: cartao, labelStyle: TextStyle(color: meus == m ? ouro : suave, fontSize: 12)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(onPressed: novo, backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), icon: const Icon(Icons.add), label: const Text('Novo grupo')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
            child: TextField(controller: busca, onSubmitted: (_) => carregar(), textInputAction: TextInputAction.search, decoration: InputDecoration(hintText: 'Buscar grupo', prefixIcon: const Icon(Icons.search), isDense: true, suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: carregar))),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Row(children: [chip('Todos', false), chip('Meus', true)])),
          Expanded(
            child: carregando
                ? const Center(child: CircularProgressIndicator(color: ouro))
                : erro != null
                    ? Center(child: Text(erro!, style: const TextStyle(color: suave)))
                    : RefreshIndicator(
                        color: ouro,
                        onRefresh: carregar,
                        child: itens.isEmpty
                            ? ListView(children: [Padding(padding: const EdgeInsets.all(40), child: Text(meus ? 'Você ainda não participa de nenhum grupo.' : 'Nenhum grupo encontrado. Que tal criar o primeiro?', textAlign: TextAlign.center, style: const TextStyle(color: suave)))])
                            : ListView.separated(
                                padding: const EdgeInsets.only(bottom: 80),
                                itemCount: itens.length,
                                separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
                                itemBuilder: (c, i) {
                                  final g = itens[i];
                                  final st = g['meu_status'];
                                  final m = g['membros'] ?? 0;
                                  return ListTile(
                                    leading: Text(g['entrada'] == 'aberta' ? '⭕' : '✋', style: const TextStyle(fontSize: 22)),
                                    title: Text('${g['nome']}${st == 'ativo' ? '  ✓' : st == 'pendente' ? '  (pedido enviado)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: Text('$m ${m == 1 ? 'membro' : 'membros'} · criado por ${g['dono_apelido'] ?? ''}${(g['descricao'] ?? '').toString().isNotEmpty ? '\n${g['descricao']}' : ''}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 12)),
                                    onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaGrupo(id: (g['id'] as num).toInt()))); carregar(); },
                                  );
                                },
                              ),
                      ),
          ),
        ]),
      );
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
