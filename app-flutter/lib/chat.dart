// Chat: lista de conversas e conversa.
import 'dart:async';
import 'package:flutter/material.dart';
import 'comum.dart';

class Conversas extends StatefulWidget {
  const Conversas({super.key});
  @override
  State<Conversas> createState() => _ConversasState();
}

class _ConversasState extends State<Conversas> {
  List<Map<String, dynamic>> lista = [];
  bool carregando = true;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final r = await sb.rpc('minhas_conversas');
      lista = (r as List).cast<Map<String, dynamic>>();
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  @override
  Widget build(BuildContext context) {
    if (carregando) return const Center(child: CircularProgressIndicator(color: ouro));
    if (lista.isEmpty) return const Center(child: Text('Nenhuma conversa ainda.', style: TextStyle(color: suave)));
    return RefreshIndicator(
      color: ouro, onRefresh: carregar,
      child: ListView.separated(
        itemCount: lista.length,
        separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
        itemBuilder: (c, i) {
          final x = lista[i];
          final n = (x['nao_lidas'] ?? 0) as int;
          return ListTile(
            leading: Avatar(caminho: x['foto_perfil'] as String?, apelido: '${x['apelido'] ?? ''}', tam: 46),
            title: Text('${x['apelido'] ?? ''}', style: TextStyle(fontWeight: n > 0 ? FontWeight.w800 : FontWeight.w600)),
            subtitle: Text('${x['ultima_minha'] == true ? 'Você: ' : ''}${x['ultima'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave)),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(tempo(x['quando'] as String?), style: const TextStyle(color: suave, fontSize: 12)),
              if (n > 0) Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: ouro, borderRadius: BorderRadius.circular(10)), child: Text('$n', style: const TextStyle(color: Color(0xFF1B1408), fontSize: 12, fontWeight: FontWeight.w700))),
            ]),
            onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => Conversa(outro: '${x['outro']}', apelido: '${x['apelido'] ?? ''}'))); carregar(); carregarNotif(); },
          );
        },
      ),
    );
  }
}

class Conversa extends StatefulWidget {
  final String outro, apelido;
  const Conversa({super.key, required this.outro, required this.apelido});
  @override
  State<Conversa> createState() => _ConversaState();
}

class _ConversaState extends State<Conversa> {
  List<Map<String, dynamic>> msgs = [];
  final campo = TextEditingController();
  Timer? _t;
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    conversaAberta = widget.outro;
    carregar();
    _t = Timer.periodic(const Duration(seconds: 5), (_) => carregar());
  }

  @override
  void dispose() { _t?.cancel(); if (conversaAberta == widget.outro) conversaAberta = null; super.dispose(); }

  Future<void> carregar() async {
    try {
      final r = await sb.rpc('conversa_com', params: {'p_outro': widget.outro, 'p_antes': null, 'p_limite': 60});
      final l = (r as List).cast<Map<String, dynamic>>();
      l.sort((a, b) => '${a['criado_em']}'.compareTo('${b['criado_em']}'));
      if (mounted) setState(() => msgs = l);
      await sb.rpc('marcar_lidas', params: {'p_outro': widget.outro});
      carregarNotif();
    } catch (_) {}
  }

  Future<void> enviar() async {
    final t = campo.text.trim();
    if (t.isEmpty) return;
    try {
      final pode = await sb.rpc('posso_mandar_msg', params: {'p_para': widget.outro});
      if (pode == false) { if (mounted) aviso(context, 'Esta pessoa não recebe mensagens suas agora.'); return; }
      campo.clear();
      await sb.from('mensagens').insert({'de': eu, 'para': widget.outro, 'texto': t});
      await carregar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: Text(widget.apelido), actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              final ok = await confirmarBloqueio(context, widget.apelido);
              if (ok != true) return;
              try { await sb.from('bloqueios').insert({'quem': eu, 'bloqueado': widget.outro}); if (mounted) { aviso(context, 'Perfil bloqueado.'); Navigator.pop(context); } } catch (_) { if (mounted) aviso(context, 'Não foi possível bloquear.'); }
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))],
          ),
        ]),
        body: Column(children: [
          Expanded(
            child: ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(10),
              itemCount: msgs.length,
              itemBuilder: (c, i) {
                final m = msgs[msgs.length - 1 - i];
                final minha = m['de'] == eu;
                return Align(
                  alignment: minha ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: minha ? ouro : cartao2, borderRadius: BorderRadius.circular(14)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (m['foto'] != null && '${m['foto']}'.isNotEmpty) const Text('📷 Foto (veja no site)', style: TextStyle(fontSize: 12)),
                      if ((m['texto'] ?? '').toString().isNotEmpty) Text('${m['texto']}', style: TextStyle(color: minha ? const Color(0xFF1B1408) : texto)),
                      Text(tempo(m['criado_em'] as String?), style: TextStyle(fontSize: 10, color: minha ? const Color(0xFF5b4a25) : suave)),
                    ]),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                Expanded(child: TextField(controller: campo, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Mensagem', isDense: true), onSubmitted: (_) => enviar())),
                IconButton(onPressed: enviar, icon: const Icon(Icons.send, color: ouro)),
              ]),
            ),
          ),
        ]),
      );
}
