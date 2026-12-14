// Eventos nativos: agenda, minha agenda, anteriores, criados por mim; detalhe com "Eu vou", conversa e confirmados.
import 'package:flutter/material.dart';
import 'comum.dart';

Future<List<Map<String, dynamic>>> _rows(String nome, Map<String, dynamic> p) async {
  final r = await sb.rpc(nome, params: p);
  return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

String _quando(dynamic iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  if (d == null) return '';
  const dias = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
  String z(int n) => n.toString().padLeft(2, '0');
  return '${dias[d.weekday - 1]}, ${z(d.day)}/${z(d.month)} às ${z(d.hour)}:${z(d.minute)}';
}

String? _capa(dynamic c) => (c == null || '$c'.isEmpty) ? null : sb.storage.from('eventos').getPublicUrl('$c');

class Eventos extends StatefulWidget {
  const Eventos({super.key});
  @override
  State<Eventos> createState() => _EventosState();
}

class _EventosState extends State<Eventos> {
  String aba = 'proximos';
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;
  String? erro;
  static const abas = {'proximos': 'Próximos', 'agenda': 'Minha agenda', 'anteriores': 'Anteriores', 'meus': 'Criados por mim'};

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = null; });
    try { itens = await _rows('lista_eventos', {'p_modo': aba, 'p_uf': null}); }
    catch (_) { erro = 'Não foi possível carregar os eventos.'; }
    if (mounted) setState(() => carregando = false);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
          child: Row(children: [
            for (final a in abas.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(a.value), selected: aba == a.key, onSelected: (_) { aba = a.key; carregar(); }, selectedColor: const Color(0x33D6B26E), backgroundColor: cartao, labelStyle: TextStyle(color: aba == a.key ? ouro : suave, fontSize: 12)),
              ),
          ]),
        ),
        Expanded(
          child: carregando
              ? const Center(child: CircularProgressIndicator(color: ouro))
              : erro != null
                  ? Center(child: Text(erro!, style: const TextStyle(color: suave)))
                  : RefreshIndicator(
                      color: ouro,
                      onRefresh: carregar,
                      child: itens.isEmpty
                          ? ListView(children: const [Padding(padding: EdgeInsets.all(40), child: Text('Nenhum evento aqui.', textAlign: TextAlign.center, style: TextStyle(color: suave)))])
                          : ListView.separated(
                              itemCount: itens.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
                              itemBuilder: (c, i) {
                                final e = itens[i];
                                final capa = _capa(e['capa']);
                                return ListTile(
                                  leading: capa == null ? const SizedBox(width: 56, child: Icon(Icons.event, color: ouro)) : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(capa, width: 56, height: 56, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 56, child: Icon(Icons.event, color: ouro)))),
                                  title: Text('${e['titulo']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  subtitle: Text('${_quando(e['inicio'])}\n${[e['local'], e['cidade']].where((x) => x != null && '$x'.isNotEmpty).join(' · ')}\n${e['confirmados'] ?? 0} confirmado(s)${e['meu_status'] == 'confirmado' ? ' · ♥ Eu vou' : e['meu_status'] == 'pendente' ? ' · ⏳ pendente' : ''}', style: const TextStyle(color: suave, fontSize: 12)),
                                  isThreeLine: true,
                                  onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaEvento(id: (e['id'] as num).toInt()))); carregar(); },
                                );
                              },
                            ),
                    ),
        ),
      ]);
}

class TelaEvento extends StatefulWidget {
  final int id;
  const TelaEvento({super.key, required this.id});
  @override
  State<TelaEvento> createState() => _TelaEventoState();
}

class _TelaEventoState extends State<TelaEvento> {
  Map<String, dynamic>? e;
  List<Map<String, dynamic>> msgs = [], conf = [];
  bool carregando = true, enviando = false;
  final txt = TextEditingController();
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final r = await _rows('evento_detalhe', {'p_evento': widget.id});
      e = r.isNotEmpty ? r.first : null;
      if (e != null) {
        try { msgs = await _rows('mensagens_evento', {'p_evento': widget.id}); } catch (_) {}
        try { conf = await _rows('participantes_evento', {'p_evento': widget.id, 'p_status': 'confirmado'}); } catch (_) {}
      }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  bool get passado {
    final d = DateTime.tryParse('${e?['fim'] ?? e?['inicio']}')?.toLocal();
    if (d == null) return false;
    return (e?['fim'] != null ? d : d.add(const Duration(hours: 8))).isBefore(DateTime.now());
  }

  Future<void> participar() async {
    try {
      if (e!['meu_status'] != null) {
        await sb.rpc('sair_evento', params: {'p_evento': widget.id});
        if (mounted) aviso(context, 'Você saiu da lista.');
      } else {
        final r = await sb.rpc('participar_evento', params: {'p_evento': widget.id});
        if (mounted) aviso(context, r == 'pendente' ? 'Pedido enviado! O organizador vai aprovar.' : 'Presença confirmada ✓');
      }
      await carregar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível agora.'); }
  }

  Future<void> enviar() async {
    final s = txt.text.trim();
    if (s.isEmpty) return;
    setState(() => enviando = true);
    try { await sb.from('evento_msgs').insert({'evento': widget.id, 'autor': eu, 'texto': s}); txt.clear(); await carregar(); }
    catch (_) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
    if (mounted) setState(() => enviando = false);
  }

  Future<void> bloquear(String autor, String nome) async {
    final ok = await confirmarBloqueio(context, nome);
    if (ok != true) return;
    try { await sb.from('bloqueios').insert({'quem': eu, 'bloqueado': autor}); if (mounted) { aviso(context, 'Perfil bloqueado.'); carregar(); } } catch (_) { if (mounted) aviso(context, 'Não foi possível bloquear.'); }
  }

  @override
  Widget build(BuildContext context) {
    final d = e;
    final capa = _capa(d?['capa']);
    String rotulo() {
      if (passado) return 'Este evento já aconteceu';
      if (d?['meu_status'] == 'confirmado') return '♥ Eu vou · toque para sair da lista';
      if (d?['meu_status'] == 'pendente') return '⏳ Pedido enviado · toque para cancelar';
      if (d?['lista'] == 'fechada') return '♥ Pedir para entrar na lista';
      if (d?['lista'] == 'secreta') return '🔒 Só o organizador adiciona participantes';
      return '♥ Eu vou';
    }
    final bloqueado = passado || d?['lista'] == 'secreta' && d?['meu_status'] == null || d?['criador'] == eu;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(d?['titulo'] ?? 'Evento')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : d == null
              ? const Center(child: Text('Evento não encontrado ou sem acesso.', style: TextStyle(color: suave)))
              : Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.all(12), children: [
                      if (capa != null) ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(capa, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())),
                      const SizedBox(height: 10),
                      Text('${d['titulo']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      if ((d['chamada'] ?? '').toString().isNotEmpty) Text('${d['chamada']}', style: const TextStyle(color: suave)),
                      const SizedBox(height: 6),
                      Text('🗓 ${_quando(d['inicio'])}', style: const TextStyle(color: ouro)),
                      if ((d['local'] ?? '').toString().isNotEmpty) Text('📍 ${d['local']}'),
                      Text([d['endereco'], d['cidade'] != null ? '${d['cidade']}${d['uf'] != null ? ' - ${d['uf']}' : ''}' : null].where((x) => x != null && '$x'.isNotEmpty).join(', '), style: const TextStyle(color: suave, fontSize: 12)),
                      if (d['criador_apelido'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Organizador: ${d['criador_apelido']}', style: const TextStyle(color: suave, fontSize: 12))),
                      if ((d['descricao'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${d['descricao']}')),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: bloqueado ? null : participar, child: Text(rotulo())),
                      Padding(padding: const EdgeInsets.only(top: 14, bottom: 4), child: Text('Confirmados (${d['confirmados'] ?? conf.length})', style: const TextStyle(color: ouro))),
                      if (conf.isNotEmpty) Wrap(spacing: 6, runSpacing: 6, children: [for (final p in conf) Chip(label: Text('${p['apelido']}', style: const TextStyle(fontSize: 12)), backgroundColor: cartao)]),
                      Padding(padding: const EdgeInsets.only(top: 14, bottom: 4), child: Text('Conversa (${msgs.length})', style: const TextStyle(color: ouro))),
                      if (msgs.isEmpty) const Text('Nenhuma mensagem ainda.', style: TextStyle(color: suave)),
                      for (final m in msgs)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text('${m['apelido']}  ·  ${tempo(m['criado_em'] as String?)}', style: const TextStyle(color: suave, fontSize: 12))),
                              if (m['autor'] != null && m['autor'] != eu)
                                PopupMenuButton<String>(icon: const Icon(Icons.more_vert, size: 18, color: suave), onSelected: (_) => bloquear('${m['autor']}', '${m['apelido']}'), itemBuilder: (_) => const [PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))]),
                            ]),
                            const SizedBox(height: 4),
                            Text('${m['texto']}'),
                          ]),
                        ),
                    ]),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                      child: Row(children: [
                        Expanded(child: TextField(controller: txt, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Mensagem no evento', isDense: true))),
                        IconButton(onPressed: enviando ? null : enviar, icon: const Icon(Icons.send, color: ouro)),
                      ]),
                    ),
                  ),
                ]),
    );
  }
}
