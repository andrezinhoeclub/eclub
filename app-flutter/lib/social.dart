// Social: perfil de outro membro, Amigos, Seguidores, Paqueras/Favoritos, Recados, Depoimentos, Anotações.
import 'package:flutter/material.dart';
import 'chat.dart';
import 'comum.dart';
import 'galeria.dart';
import 'feed.dart';
import 'package:url_launcher/url_launcher.dart';
import 'avaliacao.dart';
import 'albuns.dart';
import 'campos.dart';
import 'conta.dart';
import 'editar.dart';
import 'postar.dart';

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
  final List<Widget>? info; // linhas de informação (como no site); se vier, substitui `sub`
  final List<Widget> botoes;
  const _Pessoa({required this.p, this.sub = '', this.info, this.botoes = const []});
  @override
  Widget build(BuildContext context) {
    final tipo = '${p['tipo'] ?? p['tipo_perfil'] ?? ''}';
    final nome = '${p['apelido'] ?? ''}';
    final sx = <Widget>[];
    for (final s in [p['sexo_1'], if (tipo == 'casal') p['sexo_2']]) {
      if (s == null) continue;
      sx.add(Text('${s == 'M' ? '♂' : '♀'} ', style: TextStyle(color: s == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w700)));
    }
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: _idDe(p)))),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))),
        child: Row(children: [
          Avatar(caminho: p['foto_perfil'] as String?, apelido: nome, tam: 52, emoji: tipo == 'casal' ? '💑' : tipo == 'solteira' ? '👩' : tipo == 'solteiro' ? '👨' : null),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              ...sx,
              Text('$nome${p['uf'] != null ? ' . ${p['uf']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            if (info != null) ...info! else if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: const TextStyle(color: suave, fontSize: 12.5))),
          ])),
          if (botoes.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 8), child: IntrinsicWidth(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [for (final b in botoes) Padding(padding: const EdgeInsets.only(bottom: 6), child: b)]))),
        ]),
      ),
    );
  }
}

Widget _tag(String t, Color c) => Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: c.withOpacity(.14), borderRadius: BorderRadius.circular(99), border: Border.all(color: c.withOpacity(.4))),
      child: Text(t, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700)),
    );

Widget _bt(String t, VoidCallback f, {bool ouroBt = false}) {
  final st = ButtonStyle(padding: MaterialStateProperty.all(const EdgeInsets.symmetric(horizontal: 10, vertical: 6)), minimumSize: MaterialStateProperty.all(const Size(0, 34)), textStyle: MaterialStateProperty.all(const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)), tapTargetSize: MaterialTapTargetSize.shrinkWrap);
  return ouroBt ? FilledButton(style: st, onPressed: f, child: Text(t)) : OutlinedButton(style: st, onPressed: f, child: Text(t));
}

// ---------------------------------------------------------------- Lista genérica com abas
class _ListaAbas extends StatefulWidget {
  final String titulo;
  final List<List<String>> abas; // [chave, rótulo]
  final Future<List<Map<String, dynamic>>> Function(String aba) carregar;
  final Widget Function(BuildContext, String aba, Map<String, dynamic> p, VoidCallback recarregar) item;
  final String vazio;
  final String? abaInicial;
  final String? aviso;
  final bool filtros; // Estado + Tipo (como no site)
  final Future<List<Map<String, dynamic>>> Function(String aba, String? tipo, String? uf)? carregarF;
  final Future<Map<String, dynamic>> Function()? contagens; // números nas abas e no topo
  final Widget Function(BuildContext, Map<String, dynamic> cont)? topo;
  const _ListaAbas({required this.titulo, required this.abas, required this.carregar, required this.item, this.vazio = 'Ninguém por aqui.', this.abaInicial, this.aviso, this.filtros = false, this.carregarF, this.contagens, this.topo});
  @override
  State<_ListaAbas> createState() => _ListaAbasState();
}

class _ListaAbasState extends State<_ListaAbas> {
  late String aba = widget.abaInicial ?? widget.abas.first[0];
  List<Map<String, dynamic>> itens = [];
  Map<String, dynamic> cont = {};
  String uf = '', tipo = '';
  bool carregando = true, falhou = false;

  @override
  void initState() { super.initState(); recarregar(); }

  Future<void> recarregar() async {
    setState(() { carregando = true; falhou = false; });
    try {
      if (widget.contagens != null) { try { cont = await widget.contagens!(); } catch (_) {} }
      itens = widget.carregarF != null ? await widget.carregarF!(aba, tipo.isEmpty ? null : tipo, uf.isEmpty ? null : uf) : await widget.carregar(aba);
    } catch (_) { itens = []; falhou = true; }
    if (mounted) setState(() => carregando = false);
  }

  String _rot(List<String> a) {
    final n = cont[a.length > 2 ? a[2] : a[0]];
    return n == null ? a[1] : '${a[1]} ($n)';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: Text(widget.titulo)),
        body: Column(children: [
          if (widget.abas.length > 1)
            Container(
              decoration: BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))),
              height: 46,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final a in widget.abas)
                  InkWell(
                    onTap: () { aba = a[0]; recarregar(); },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == a[0] ? ouro : Colors.transparent, width: 3))),
                      child: Text(_rot(a), style: TextStyle(color: aba == a[0] ? texto : suave, fontSize: 14, fontWeight: aba == a[0] ? FontWeight.w600 : FontWeight.w500)),
                    ),
                  ),
              ]),
            ),
          if (widget.filtros)
            Container(
              decoration: BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(children: [
                Expanded(child: DropdownButtonFormField<String>(
                  value: uf, isExpanded: true, dropdownColor: cartao, decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                  items: [const DropdownMenuItem(value: '', child: Text('de todos os estados')), for (final u in const ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO']) DropdownMenuItem(value: u, child: Text(u))],
                  onChanged: (v) { uf = v ?? ''; recarregar(); },
                )),
                const SizedBox(width: 8),
                Expanded(child: DropdownButtonFormField<String>(
                  value: tipo, isExpanded: true, dropdownColor: cartao, decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                  items: const [DropdownMenuItem(value: '', child: Text('Todos')), DropdownMenuItem(value: 'casal', child: Text('Casais')), DropdownMenuItem(value: 'solteiro', child: Text('Homens')), DropdownMenuItem(value: 'solteira', child: Text('Mulheres'))],
                  onChanged: (v) { tipo = v ?? ''; recarregar(); },
                )),
              ]),
            ),
          Expanded(
            child: carregando
                ? const Center(child: CircularProgressIndicator(color: ouro))
                : RefreshIndicator(
                    onRefresh: recarregar,
                    child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                      if (widget.topo != null) widget.topo!(context, cont),
                      if (widget.aviso != null && widget.topo == null) Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 6), child: Text(widget.aviso!, style: const TextStyle(color: suave, fontSize: 12))),
                      if (itens.isEmpty) Padding(padding: const EdgeInsets.all(28), child: Center(child: Text(falhou ? 'Não foi possível carregar.' : widget.vazio, style: const TextStyle(color: suave)))),
                      for (final p in itens) widget.item(context, aba, p, recarregar),
                    ]),
                  ),
          ),
        ]),
      );
}

// ---------------------------------------------------------------- Amigos
class TelaAmigos extends StatelessWidget {
  final String? perfil;
  final bool completo;
  final String? abaInicial;
  const TelaAmigos({super.key, this.perfil, this.completo = false, this.abaInicial});
  @override
  Widget build(BuildContext context) => (perfil == null && !completo) ? const _AmigosHome() : _lista_(context);

  Widget _lista_(BuildContext context) => _ListaAbas(
        titulo: perfil == null ? 'Lista de Amigos' : 'Amigos',
        abaInicial: abaInicial,
        abas: perfil == null
            ? const [['todos', 'Todos os Amigos', 'total'], ['verificados', '📍 Verificados'], ['intimos', '🔥 Íntimos'], ['reais', 'Reais'], ['virtuais', 'Virtuais'], ['conflitos', 'Conflitos'], ['pedidos', '📩 Pedidos'], ['enviados', 'Enviados']]
            : const [['reais', 'Amigos Reais'], ['verificados', 'Verificados por GPS'], ['comum', 'Em comum'], ['todos', 'Todos']],
        filtros: true,
        contagens: perfil == null ? () async { final r = await sb.rpc('contagem_amigos'); final l = (r is List && r.isNotEmpty) ? r.first : r; return l is Map ? Map<String, dynamic>.from(l) : <String, dynamic>{}; } : null,
        topo: perfil == null ? (ctx, n) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => const TelaAvaliar())),
                child: Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))), child: const Text('⭐ Amigos para Avaliar ›', style: TextStyle(fontWeight: FontWeight.w600))),
              ),
              Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))), child: Text('Estatísticas: ${n['total'] ?? 0} amigos · ${n['reais'] ?? 0} Reais · ${n['virtuais'] ?? 0} Virtuais · ${n['conflitos'] ?? 0} Conflitos', style: const TextStyle(color: suave, fontSize: 12.5))),
              Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))), child: const Text('⚠️ Amigo Real é quem você conhece pessoalmente. Adicionar um perfil como Amigo Real sem conhecê-lo pessoalmente é fraude e pode tirar você da comunidade. Íntimo é quem você já se relacionou intimamente — só você sabe quem marcou. Conflito: um disse Real e o outro Virtual.', style: TextStyle(color: suave, fontSize: 12, height: 1.4))),
            ]) : null,
        vazio: 'Ninguém por aqui.',
        carregar: (aba) => _lista('lista_amigos', {'p_dono': perfil, 'p_filtro': aba, 'p_tipo': null, 'p_uf': null}),
        carregarF: (aba, tipo, uf) => _lista('lista_amigos', {'p_dono': perfil, 'p_filtro': aba, 'p_tipo': tipo, 'p_uf': uf}),
        item: (c, aba, p, rec) {
          final tipo = {'real': 'Real', 'virtual': 'Virtual', 'conflito': 'Conflito'}['${p['tipo_amizade']}'] ?? '';
          final corT = {'real': const Color(0xFF51B36A), 'virtual': const Color(0xFF91A7FF), 'conflito': const Color(0xFFFF8787)}['${p['tipo_amizade']}'] ?? suave;
          final linhaInfo = Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (tipo.isNotEmpty) const Text('Amizade ', style: TextStyle(color: suave, fontSize: 12.5)),
            if (tipo.isNotEmpty) _tag(tipo, corT),
            if (p['intimo'] == true) _tag('🔥 Íntimo', const Color(0xFFFF8FAB)),
            if (p['gps'] == true) _tag('📍 GPS', const Color(0xFF51B36A)),
            Text(' · ${p['cidade'] != null && '${p['cidade']}'.isNotEmpty ? '${p['cidade']} · ' : ''}desde ${_data(p['desde'])}', style: const TextStyle(color: suave, fontSize: 12.5)),
          ]);
          final infos = <Widget>[
            Padding(padding: const EdgeInsets.only(top: 2), child: linhaInfo),
            if (aba == 'pedidos') Padding(padding: const EdgeInsets.only(top: 2), child: Text(p['pedido_real'] == true ? 'Disse que conhece você na vida real' : 'Disse que conhece você só no virtual', style: const TextStyle(color: suave, fontSize: 12.5))),
          ];
          Future<void> responder(bool aceitar, bool real) async {
            try { await sb.rpc('responder_amizade', params: {'p_id': p['membro'], 'p_aceitar': aceitar, 'p_real': real}); if (c.mounted) aviso(c, aceitar ? 'Agora vocês são amigos ✓' : 'Pedido recusado'); } catch (_) { if (c.mounted) aviso(c, 'Não foi possível.'); }
            rec();
          }
          final bts = <Widget>[];
          if (aba == 'pedidos') {
            bts.addAll([_bt('Conheço no Real', () => responder(true, true), ouroBt: true), _bt('Só no Virtual', () => responder(true, false)), _bt('Recusar', () => responder(false, false))]);
          } else if (aba == 'enviados') {
            bts.add(_bt('Cancelar pedido', () async { try { await sb.rpc('remover_amizade', params: {'p_id': p['membro']}); } catch (_) {} rec(); }));
          } else {
            bts.add(_bt(p['intimo'] == true ? 'Tirar íntimo' : '🔥 Íntimo', () async { try { await sb.rpc('marcar_intimo', params: {'p_id': p['membro'], 'p_sim': p['intimo'] != true}); } catch (_) {} rec(); }));
          }
          return _Pessoa(p: p, info: infos, botoes: bts);
        },
      );
}


// ---------------------------------------------------------------- Amigos (tela principal, no estilo do CRS)
class _AmigosHome extends StatefulWidget {
  const _AmigosHome();
  @override
  State<_AmigosHome> createState() => _AmigosHomeState();
}

class _AmigosHomeState extends State<_AmigosHome> {
  String tipo = '', uf = '';
  List<Map<String, dynamic>> itens = [];
  int pedidos = 0;
  bool carregando = true, falhou = false;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() { carregando = true; falhou = false; });
    try {
      itens = await _lista('lista_amigos', {'p_dono': null, 'p_filtro': 'todos', 'p_tipo': tipo.isEmpty ? null : tipo, 'p_uf': uf.isEmpty ? null : uf});
    } catch (_) { itens = []; falhou = true; }
    try { pedidos = (await _lista('lista_amigos', {'p_dono': null, 'p_filtro': 'pedidos', 'p_tipo': null, 'p_uf': null})).length; } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Widget _atalho(String icone, String t, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 8), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
          child: Row(children: [SizedBox(width: 34, child: Text(icone, style: const TextStyle(fontSize: 20))), Expanded(child: Text(t, style: const TextStyle(fontSize: 15.5)))]),
        ),
      );

  Widget _aba(String rot, String v) => Expanded(child: InkWell(
        onTap: () { tipo = v; carregar(); },
        child: Container(
          height: 44, alignment: Alignment.center,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tipo == v ? ouro : Colors.transparent, width: 3))),
          child: Text(rot, style: TextStyle(color: tipo == v ? texto : suave, fontWeight: tipo == v ? FontWeight.w700 : FontWeight.w500)),
        ),
      ));

  Widget _linha(Map<String, dynamic> p) {
    final t = '${p['tipo'] ?? p['tipo_perfil'] ?? ''}';
    final am = {'real': 'Amigo Real', 'virtual': 'Amigo Virtual', 'conflito': 'Conflito de amizade'}['${p['tipo_amizade']}'] ?? '';
    final cor = {'real': const Color(0xFF51B36A), 'conflito': const Color(0xFFFF8787)}['${p['tipo_amizade']}'] ?? suave;
    final sx = <InlineSpan>[
      for (final s in [p['sexo_1'], if (t == 'casal') p['sexo_2']])
        if (s != null) TextSpan(text: s == 'M' ? '♂ ' : '♀ ', style: TextStyle(color: s == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w700)),
    ];
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: _idDe(p)))); carregar(); },
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 8), padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Row(children: [
          Stack(children: [
            Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}', tam: 52, emoji: t == 'casal' ? '💑' : t == 'solteira' ? '👩' : t == 'solteiro' ? '👨' : null),
            if (p['online'] == true) Positioned(left: 0, bottom: 0, child: Container(width: 13, height: 13, decoration: BoxDecoration(color: const Color(0xFF51B36A), shape: BoxShape.circle, border: Border.all(color: cartao, width: 2)))),
          ]),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [...sx, TextSpan(text: '${p['apelido']}${p['uf'] != null ? ' . ${p['uf']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w700))]), maxLines: 1, overflow: TextOverflow.ellipsis),
            if ('${p['cidade'] ?? ''}'.isNotEmpty) Text('${p['cidade']}${p['uf'] != null ? ' . ${p['uf']}' : ''}', style: const TextStyle(color: suave, fontSize: 12.5)),
            Row(children: [
              if (am.isNotEmpty) Text(am, style: TextStyle(color: cor, fontSize: 12.5)),
              if (p['intimo'] == true) const Text('  🔥', style: TextStyle(fontSize: 12.5)),
              if (p['gps'] == true) const Text('  📍', style: TextStyle(fontSize: 12.5)),
            ]),
          ])),
          const Icon(Icons.chevron_right, color: suave),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Amigos')),
        body: RefreshIndicator(
          color: ouro, onRefresh: carregar,
          child: ListView(padding: const EdgeInsets.only(top: 10, bottom: 30), children: [
            _atalho('➕', 'Pedidos de Amizade ($pedidos)', () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const _PedidosAmizade())); carregar(); }),
            _atalho('✅', 'Amigos para Avaliar', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaAvaliar()))),
            _atalho('📋', 'Mais listas: Íntimos, Verificados, Conflitos', () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaAmigos(completo: true))); carregar(); }),
            Container(
              margin: const EdgeInsets.fromLTRB(10, 4, 10, 8), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
              child: Row(children: [
                const Text('Meus Amigos', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 17)),
                const Spacer(),
                DropdownButton<String>(
                  value: uf, underline: const SizedBox.shrink(), dropdownColor: cartao, style: const TextStyle(color: suave, fontSize: 13),
                  items: [const DropdownMenuItem(value: '', child: Text('de todos os estados')), for (final u in const ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO']) DropdownMenuItem(value: u, child: Text(u))],
                  onChanged: (v) { uf = v ?? ''; carregar(); },
                ),
              ]),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
              child: Row(children: [_aba('Todos', ''), _aba('Casais', 'casal'), _aba('Homens', 'solteiro'), _aba('Mulheres', 'solteira')]),
            ),
            if (carregando) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: ouro)))
            else if (itens.isEmpty) Padding(padding: const EdgeInsets.all(28), child: Center(child: Text(falhou ? 'Não foi possível carregar.' : 'Ninguém por aqui.', style: const TextStyle(color: suave))))
            else for (final p in itens) _linha(p),
          ]),
        ),
      );
}

/// Pedidos de amizade recebidos e enviados.
class _PedidosAmizade extends StatelessWidget {
  const _PedidosAmizade();
  @override
  Widget build(BuildContext context) => const TelaAmigos(completo: true, abaInicial: 'pedidos');
}

// ---------------------------------------------------------------- Seguidores
class TelaSeguidores extends StatelessWidget {
  const TelaSeguidores({super.key});
  @override
  Widget build(BuildContext context) => _ListaAbas(
        titulo: 'Lista de Seguidores',
        abas: const [['me_seguem', 'Me Seguem'], ['eu_sigo', 'Eu Sigo']],
        filtros: true,
        carregar: (aba) => _lista('lista_seguidores', {'p_dono': null, 'p_modo': aba, 'p_tipo': null, 'p_uf': null}),
        carregarF: (aba, tipo, uf) => _lista('lista_seguidores', {'p_dono': null, 'p_modo': aba, 'p_tipo': tipo, 'p_uf': uf}),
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
  final String? perfil;
  const TelaDepoimentos({super.key, this.perfil});
  @override
  Widget build(BuildContext context) {
    final eu = perfil ?? sb.auth.currentUser!.id;
    return _ListaAbas(
      titulo: 'Depoimentos',
      abas: perfil != null && perfil != sb.auth.currentUser!.id ? const [['recebidos', 'Recebidos']] : const [['recebidos', 'Recebidos'], ['enviados', 'Enviados']],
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
  List<Map<String, dynamic>> fotos = [];
  List<Map<String, dynamic>> visitas = [];
  bool soQuemSigo = false;
  String? capaUrl, aFimDe;
  int naAgenda = 0;
  bool carregando = true;
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    carregar();
    if (widget.id != eu) sb.rpc('registrar_visita', params: {'p_id': widget.id}).then((_) {}, onError: (_) {});
  }

  Future<void> carregar() async {
    try { p = await sb.from('perfis_publicos').select('id, numero, apelido, tipo, sexo_1, sexo_2, idade_1, idade_2, cidade, uf, bio, foto_perfil, ultimo_acesso, criado_em, verificado, capa, procura, detalhes').eq('id', widget.id).maybeSingle(); } catch (_) {}
    try { final l = await _lista('relacao_com', {'p_id': widget.id}); r = l.isNotEmpty ? l.first : {}; } catch (_) {}
    try { final l = await _lista('numeros_perfil', {'p_id': widget.id}); n = l.isNotEmpty ? l.first : {}; } catch (_) {}
    if (p != null) medalhas = await medalhasDe(widget.id, p!);
    try { final a = await sb.rpc('a_fim_de', params: {'p_membro': widget.id}); aFimDe = (a is String && a.isNotEmpty) ? a : null; } catch (_) {}
    try { final a = await sb.rpc('eventos_na_agenda', params: {'p_id': widget.id}); naAgenda = a is num ? a.toInt() : 0; } catch (_) {}
    try { fotos = await _lista('fotolog_de', {'p_id': widget.id}); } catch (_) {}
    if (widget.id == eu) {
      try { final q = await sb.from('perfis').select('msg_so_quem_sigo').eq('id', eu).maybeSingle(); soQuemSigo = q?['msg_so_quem_sigo'] == true; } catch (_) {}
      try { visitas = await _lista('minhas_visitas', {'p_limite': 20}); } catch (_) {}
    }
    if (p != null && p!['capa'] != null) { try { capaUrl = (await linksFotos([p!['capa'] as String?]))[p!['capa']]; } catch (_) {} }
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

  Future<void> trocarCapa() async {
    final b = await escolherFoto(context);
    if (b == null || !mounted) return;
    try {
      final caminho = await subirFoto(b, album: 'capa', prefixo: 'capa-');
      final velha = await sb.rpc('definir_capa', params: {'p_caminho': caminho});
      if (velha is String && velha.isNotEmpty) { try { await sb.storage.from('fotos').remove([velha]); } catch (_) {} }
      if (mounted) aviso(context, 'Capa atualizada ✓');
    } catch (_) { if (mounted) aviso(context, 'Não foi possível trocar a capa.'); }
    carregar();
  }

  Future<void> trocarFoto() async {
    final b = await escolherFoto(context);
    if (b == null || !mounted) return;
    try {
      final caminho = await subirFoto(b, album: 'publico');
      await sb.from('perfis').update({'foto_perfil': caminho}).eq('id', eu);
      if (mounted) aviso(context, 'Foto do perfil atualizada ✓');
    } catch (_) { if (mounted) aviso(context, 'Não foi possível trocar a foto.'); }
    carregar();
  }

  String _quando(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '';
    final h = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}h';
    final hoje = DateTime.now();
    if (d.year == hoje.year && d.month == hoje.month && d.day == hoje.day) return 'Visitou hoje às $h';
    return 'Visitou em ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}, às $h';
  }

  String _sexos(Map<String, dynamic> p) {
    String f(dynamic x) => x == 'M' ? '♂' : (x == 'F' ? '♀' : '');
    return p['tipo'] == 'casal' ? '${f(p['sexo_1'])}${f(p['sexo_2'])}' : f(p['sexo_1']);
  }

  String _visto(String? iso) {
    final u = DateTime.tryParse(iso ?? '');
    if (u == null) return '';
    final m = DateTime.now().toUtc().difference(u.toUtc()).inMinutes;
    if (m < 15) return 'Online agora';
    return 'Visto ${tempo(iso)}';
  }

  Widget _badge(String t, Color cor) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: cor.withOpacity(.16), borderRadius: BorderRadius.circular(14), border: Border.all(color: cor.withOpacity(.7))),
        child: Text(t, style: TextStyle(color: cor, fontSize: 12, fontWeight: FontWeight.w600)),
      );

  Widget _acao(String ic, String t, VoidCallback f, {bool on = false}) => InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(color: on ? const Color(0x24D6B26E) : cartao2, borderRadius: BorderRadius.circular(10), border: Border.all(color: on ? ouro : linha)),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(ic, style: const TextStyle(fontSize: 20)), const SizedBox(height: 2), Text(t, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: on ? ouro : texto))]),
        ),
      );

  Widget _cont(String ic, String v, String t, [VoidCallback? f]) => InkWell(
        onTap: f,
        child: Container(
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(children: [Text('$ic $v', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ouro)), Text(t, style: const TextStyle(color: suave, fontSize: 11.5))]),
        ),
      );

  List<Widget> _detalhes(bool casal) {
    final d = p!['detalhes'];
    if (d is! Map || d.isEmpty) return [];
    Widget cx(String titulo, List<Widget> filhos) => Container(
          width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(titulo, style: const TextStyle(color: ouro, fontWeight: FontWeight.w700)), const SizedBox(height: 6), ...filhos]),
        );
    Widget lin(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 120, child: Text(k, style: const TextStyle(color: suave, fontSize: 13))), Expanded(child: Text(v, style: const TextStyle(fontSize: 13.5)))]));
    final out = <Widget>[_titulo('Informações')];
    final geral = <Widget>[];
    for (final c in camposGeral) { final v = d[c[0]]; if (v != null && '$v'.isNotEmpty) geral.add(lin('${c[1]}', '$v')); }
    final inter = d['interesse'];
    if (inter is List && inter.isNotEmpty) geral.add(lin('Interesse em', inter.join(', ')));
    if (geral.isNotEmpty) out.add(cx('Geral', geral));
    for (final n in [1, 2]) {
      final pi = d['p$n'];
      if (pi is! Map || pi.isEmpty || (n == 2 && !casal)) continue;
      final sx = n == 1 ? p!['sexo_1'] : p!['sexo_2'];
      final linhas = <Widget>[];
      for (final c in camposPessoa) { final v = pi[c[0]]; if (v != null && '$v'.isNotEmpty) linhas.add(lin('${c[1]}', '$v')); }
      if (linhas.isEmpty) continue;
      final nome = '${pi['nome'] ?? ''}'.trim();
      out.add(cx(nome.isNotEmpty ? nome : (casal ? (sx == 'M' ? 'Ele' : 'Ela') : 'Sobre mim'), linhas));
    }
    final pr = d['praticas'];
    if (pr is Map && pr.isNotEmpty) {
      out.add(cx('O que curtem', [for (final e in pr.entries) lin('${e.key}', praticaNiveis['${e.value}'] ?? '${e.value}')]));
    }
    return out.length == 1 ? [] : out;
  }

  Widget _titulo(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: Text(t, style: const TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: 15)));

  @override
  Widget build(BuildContext context) {
    if (carregando) return Scaffold(appBar: AppBar(backgroundColor: cartao), body: const Center(child: CircularProgressIndicator(color: ouro)));
    if (p == null) return Scaffold(appBar: AppBar(backgroundColor: cartao), body: const Center(child: Text('Perfil indisponível: não existe, não está ativo ou há um bloqueio entre vocês.', textAlign: TextAlign.center, style: TextStyle(color: suave))));
    final meu = widget.id == eu;
    final am = '${r['amizade'] ?? 'nenhuma'}';
    final nome = '${p!['apelido']}';
    final tipoT = {'real': 'Amigo Real', 'virtual': 'Amigo Virtual', 'conflito': 'Conflito'}['${r['tipo']}'] ?? '';
    final u = DateTime.tryParse('${p!['ultimo_acesso'] ?? ''}');
    final online = u != null && DateTime.now().toUtc().difference(u.toUtc()).inMinutes < 15;
    final criado = DateTime.tryParse('${p!['criado_em'] ?? ''}');
    final anos = criado == null ? 0 : DateTime.now().difference(criado).inDays ~/ 365;
    final casal = p!['tipo'] == 'casal';
    Color corSexo(dynamic x) => x == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B);
    final amigosReais = (r['amigos_reais'] ?? 0) as num;
    final emComum = (r['em_comum'] ?? 0) as num;
    final verif = (r['verificados_gps'] ?? 0) as num;
    final intimos = (r['intimos_mutuos'] ?? 0) as num;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(nome), actions: [
        if (!meu) PopupMenuButton<String>(
          color: cartao,
          onSelected: (v) => v == 'd' ? denunciar() : bloquear(),
          itemBuilder: (_) => const [PopupMenuItem(value: 'd', child: Text('Denunciar perfil')), PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))],
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(10, 10, 10, 30), children: [
        Container(
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            SizedBox(
              height: 160,
              width: double.infinity,
              child: capaUrl != null
                  ? Image.network(capaUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2))
                  : Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B2118), Color(0xFF4A3520), Color(0xFF1D1712)]))),
            ),
            Transform.translate(
              offset: const Offset(0, -56),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: cartao, border: Border.all(color: ouro, width: 1.5)),
                  child: Stack(children: [
                    Avatar(caminho: p!['foto_perfil'] as String?, apelido: nome, tam: 104),
                    if (online) Positioned(right: 4, bottom: 4, child: Container(width: 16, height: 16, decoration: BoxDecoration(color: const Color(0xFF51B36A), shape: BoxShape.circle, border: Border.all(color: cartao, width: 2)))),
                  ]),
                ),
                const SizedBox(height: 6),
                Text('${_sexos(p!)} $nome  . ${p!['uf'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                Text(_visto(p!['ultimo_acesso'] as String?), style: TextStyle(color: online ? const Color(0xFF51B36A) : suave, fontSize: 13, fontWeight: FontWeight.w600)),
                Text('${p!['cidade'] ?? ''} . ${p!['uf'] ?? ''}', style: const TextStyle(color: suave)),
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(children: [
                  Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                    if (aFimDe != null) _badge('🔥 A FIM DE ${aFimDe!.toUpperCase()} HOJE!', const Color(0xFFE0457B)),
                    if (p!['verificado'] == true) _badge('✓ Maioridade Verificada', const Color(0xFF51B36A)),
                    _badge('👑 ${anos >= 1 ? '$anos ${anos == 1 ? 'Ano' : 'Anos'}' : 'Novo'} na comunidade', ouro),
                    if (amigosReais > 0) _badge('✓ $amigosReais Amigos Reais', const Color(0xFF51B36A)),
                    if (verif > 0) _badge('📍 $verif Verificados por GPS', const Color(0xFF51B36A)),
                    _badge(emComum > 0 ? '🤝 $emComum Amigos Reais em comum' : 'Nenhum Amigo Real em comum', const Color(0xFF4A8FD8)),
                    if (naAgenda > 0) _badge('📅 $naAgenda ${naAgenda == 1 ? 'Evento na Agenda' : 'Eventos na Agenda'}', const Color(0xFF4A8FD8)),
                    if (intimos > 0) _badge('🔥 $intimos Amigos Íntimos', const Color(0xFFE0457B)),
                    if ((n['convidados'] ?? 0) is num && (n['convidados'] as num) > 0) _badge('✉️ ${n['convidados']} Convidados', const Color(0xFF4A8FD8)),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                    _badge('${casal ? 'Ele/Ela 1: ' : ''}${p!['idade_1'] ?? ''} Anos', corSexo(p!['sexo_1'])),
                    if (casal) _badge('${p!['idade_2'] ?? ''} Anos', corSexo(p!['sexo_2'])),
                  ]),
                  if (medalhas.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [for (final m in medalhas) _badge(m, ouro)])),
                  if (tipoT.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Vocês são: $tipoT${r['intimo'] == true ? ' · 🔥 Íntimo' : ''}', style: const TextStyle(color: ouro))),
                  if (meu) ...[
                    const SizedBox(height: 12),
                    GridView.count(
                      crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.05,
                      children: [
                        _acao('✏️', 'Editar perfil', () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const EditarPerfil())); carregar(); }),
                        _acao('📸', 'Meu fotolog', () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaFotolog())); carregar(); }),
                      ],
                    ),
                  ],
                  if (!meu) ...[
                    const SizedBox(height: 12),
                    GridView.count(
                      crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.05,
                      children: [
                        _acao(n['sigo'] == true ? '✓' : '➕', n['sigo'] == true ? 'Seguindo' : 'Seguir', () => rpc('alternar_seguir', {'p_membro': widget.id}), on: n['sigo'] == true),
                        _acao(r['retribuida'] == true ? '💞' : '💘', r['retribuida'] == true ? 'Retribuída' : r['paquerei'] == true ? 'Paquerado' : 'Paquerar', () => rpc('paquerar', {'p_id': widget.id}), on: r['paquerei'] == true),
                        _acao('⭐', r['favorito'] == true ? 'Favorito' : 'Favoritar', () => rpc('favoritar', {'p_id': widget.id}), on: r['favorito'] == true),
                        _acao(am == 'amigos' ? '🤝' : '👥', am == 'amigos' ? (r['tipo'] == 'real' ? 'Real' : r['tipo'] == 'virtual' ? 'Virtual' : 'Conflito') : am == 'enviada' ? 'Pedido enviado' : am == 'recebida' ? 'Aceitar amigo' : 'Add Amigo', () {
                          if (am == 'nenhuma') { pedirAmizade(); }
                          else if (am == 'enviada') { rpc('remover_amizade', {'p_id': widget.id}, 'Pedido cancelado'); }
                          else if (am == 'recebida') { _decidirAmizade(); }
                          else { _menuAmigo(); }
                        }, on: am == 'amigos'),
                        _acao('💬', 'Chat', () => Navigator.push(context, MaterialPageRoute(builder: (_) => Conversa(outro: widget.id, apelido: nome)))),
                        _acao('✉️', 'Recado', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaRecados(perfil: widget.id)))),
                        _acao('📷', 'Fotolog', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaFotolog(id: widget.id)))),
                        _acao('⋯', 'mais…', _mais),
                      ],
                    ),
                  ],
                ]),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.9,
          children: [
            _cont('🤝', '${r['amigos'] ?? 0}', 'Amigos', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaAmigos(perfil: widget.id)))),
            _cont('👥', '${n['seguidores'] ?? 0}', 'Seguidores', meu ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaSeguidores())) : null),
            _cont('💬', '${r['depoimentos'] ?? 0}', 'Depoimentos', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaDepoimentos(perfil: widget.id)))),
            _cont('➡️', '${n['seguindo'] ?? 0}', 'Seguindo', meu ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaSeguidores())) : null),
            _cont('📝', '${n['publicacoes'] ?? 0}', 'Publicações'),
            _cont('📷', '${fotos.length}', 'Fotos'),
          ],
        ),
        _titulo('Informações do perfil'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: Column(children: [
            if (p!['numero'] != null) Text('Nº ${p!['numero']} 👑', style: const TextStyle(color: ouro, fontSize: 18, fontWeight: FontWeight.w700)),
            if (criado != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Entrou na comunidade em ${criado.day.toString().padLeft(2, '0')}/${criado.month.toString().padLeft(2, '0')}/${criado.year}', style: const TextStyle(color: suave, fontSize: 13))),
            if (n['padrinho_apelido'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: GestureDetector(onTap: () { if (n['padrinho'] != null) Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${n['padrinho']}'))); }, child: Text('Padrinho: ${n['padrinho_apelido']}', style: const TextStyle(color: ouro, fontSize: 13)))),
          ]),
        ),
        if ((p!['bio'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)), child: Text('${p!['bio']}')),
        ],
        if (p!['procura'] is List && (p!['procura'] as List).isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)), child: Text('Procura: ${(p!['procura'] as List).join(', ')}', style: const TextStyle(color: suave))),
        ],
        if (meu) ...[
          _titulo('Quem pode me mandar mensagem'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: Wrap(spacing: 8, children: [
              for (final o in [[false, 'Qualquer membro'], [true, 'Só quem eu sigo']])
                ChoiceChip(
                  label: Text('${o[1]}'), selected: soQuemSigo == o[0], selectedColor: const Color(0x33D6B26E),
                  onSelected: (_) async {
                    final v = o[0] as bool;
                    try { await sb.from('perfis').update({'msg_so_quem_sigo': v}).eq('id', eu); setState(() => soQuemSigo = v); if (mounted) aviso(context, 'Salvo ✓'); } catch (_) { if (mounted) aviso(context, 'Não foi possível salvar.'); }
                  },
                ),
            ]),
          ),
          if (visitas.isNotEmpty) ...[
            _titulo('Últimas visitas ao meu perfil (só você vê)'),
            Container(
              decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
              child: Column(children: [
                for (final v in visitas)
                  ListTile(
                    dense: true,
                    leading: Avatar(caminho: v['foto_perfil'] as String?, apelido: '${v['apelido'] ?? ''}', tam: 36),
                    title: Text('${v['apelido'] ?? ''}${v['uf'] != null ? ' . ${v['uf']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(_quando(v['visto_em'] as String?), style: const TextStyle(color: suave, fontSize: 12)),
                    onTap: () { if (v['membro'] != null) Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${v['membro']}'))); },
                  ),
              ]),
            ),
          ],
        ],
        ..._detalhes(casal),
        if (!meu) AlbunsDe(dono: widget.id),
        _titulo('Fotolog (${fotos.length} fotos)'),
        if (meu) Padding(padding: const EdgeInsets.only(bottom: 8), child: OutlinedButton.icon(
          onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaMeusAlbuns())); carregar(); carregarNotif(); },
          icon: const Text('🔒'), label: const Text('Álbuns privados: criar, mover fotos e pedidos'),
        )),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: fotos.isEmpty
              ? const Padding(padding: EdgeInsets.all(8), child: Text('Ainda sem fotos.', style: TextStyle(color: suave)))
              : GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
                  itemCount: fotos.length > 9 ? 9 : fotos.length,
                  itemBuilder: (c, i) => ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoProtegida(caminho: '${fotos[i]['caminho']}', aoAbrir: () => abrirGaleria(context, [for (final f in fotos) ItemGaleria('${f['caminho']}', dono: widget.id)], i))),
                ),
        ),
        if (fotos.length > 9) TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaFotolog(id: widget.id))), child: const Text('Ver todas as fotos', style: TextStyle(color: ouro))),
        if (!meu) _Certificado(alvo: widget.id),
        _titulo('Recados'),
        _MuralInline(perfil: widget.id),
        _titulo('Publicações'),
        _PubsDe(autor: widget.id),
        Padding(padding: const EdgeInsets.only(top: 12), child: Center(child: TextButton(onPressed: () => launchUrl(Uri.parse('https://comunidadeliberal.com.br/regras.html'), mode: LaunchMode.externalApplication), child: const Text('Regras e privacidade', style: TextStyle(color: suave))))),
      ]),
    );
  }

  Future<void> _decidirAmizade() async {
    await showModalBottomSheet<void>(
      context: context, backgroundColor: cartao,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: const Text('Aceitar (conheço pessoalmente)'), onTap: () { Navigator.pop(c); rpc('responder_amizade', {'p_id': widget.id, 'p_aceitar': true, 'p_real': true}, 'Agora vocês são amigos ✓'); }),
        ListTile(title: const Text('Aceitar (só virtual)'), onTap: () { Navigator.pop(c); rpc('responder_amizade', {'p_id': widget.id, 'p_aceitar': true, 'p_real': false}, 'Agora vocês são amigos ✓'); }),
        ListTile(title: const Text('Recusar'), onTap: () { Navigator.pop(c); rpc('responder_amizade', {'p_id': widget.id, 'p_aceitar': false, 'p_real': false}); }),
      ])),
    );
  }

  Future<void> _menuAmigo() async {
    await showModalBottomSheet<void>(
      context: context, backgroundColor: cartao,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(r['eu_disse_real'] == true ? 'Mudar para Virtual' : 'Mudar para Real'), onTap: () { Navigator.pop(c); rpc('mudar_amizade', {'p_id': widget.id, 'p_real': r['eu_disse_real'] != true}, r['eu_disse_real'] == true ? 'Você marcou como Virtual' : 'Você marcou como Real'); }),
        ListTile(title: Text(r['intimo'] == true ? 'Tirar de íntimo' : '🔥 Marcar como íntimo'), onTap: () { Navigator.pop(c); rpc('marcar_intimo', {'p_id': widget.id, 'p_sim': r['intimo'] != true}); }),
        if (r['tipo'] == 'real') ListTile(title: const Text('⭐ Avaliar (medalhas)'), onTap: () async { Navigator.pop(c); await avaliarPerfil(context, widget.id); carregar(); }),
        ListTile(title: const Text('Desfazer amizade'), onTap: () { Navigator.pop(c); rpc('remover_amizade', {'p_id': widget.id}, 'Amizade desfeita'); }),
      ])),
    );
  }

  Future<void> _mais() async {
    final nome = '${p!['apelido']}';
    await showModalBottomSheet<void>(
      context: context, backgroundColor: cartao,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (r['posso_depoimento'] == true) ListTile(leading: const Text('📝'), title: const Text('Escrever depoimento'), onTap: () async {
          Navigator.pop(c);
          final t = await _pedirTexto(context, 'Depoimento para $nome', 'Conte como é a amizade de vocês');
          if (t == null || t.length < 5) return;
          try { final m = await sb.rpc('postar_depoimento', params: {'p_para': widget.id, 'p_texto': t}); if (mounted) aviso(context, '$m'); } catch (e) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
        }),
        ListTile(leading: const Text('🗒'), title: const Text('Anotação'), onTap: () async {
          Navigator.pop(c);
          final t = await _pedirTexto(context, 'Anotação sobre $nome', 'Só você vê', inicial: '${r['anotacao'] ?? ''}', ok: 'Salvar');
          if (t != null) rpc('salvar_anotacao', {'p_id': widget.id, 'p_texto': t}, 'Anotação salva ✓');
        }),
        ListTile(leading: const Text('🚫'), title: const Text('Bloquear'), onTap: () { Navigator.pop(c); bloquear(); }),
        ListTile(leading: const Text('⚠️'), title: const Text('Denunciar'), onTap: () { Navigator.pop(c); denunciar(); }),
      ])),
    );
  }

  Widget _num(String v, String t) => Column(children: [Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ouro)), Text(t, style: const TextStyle(color: suave, fontSize: 12))]);
}


// ---------------------------------------------------------------- blocos do perfil
class _Certificado extends StatefulWidget {
  final String alvo;
  const _Certificado({required this.alvo});
  @override
  State<_Certificado> createState() => _CertificadoState();
}

class _CertificadoState extends State<_Certificado> {
  Map<String, dynamic>? c;
  bool busy = false;
  @override
  void initState() { super.initState(); carregar(); }
  Future<void> carregar() async {
    try {
      final r = await sb.rpc('certificacao_info', params: {'p_alvo': widget.alvo});
      if (r is List && r.isNotEmpty) c = Map<String, dynamic>.from(r.first as Map);
    } catch (_) {}
    if (mounted) setState(() {});
  }
  @override
  Widget build(BuildContext context) {
    final d = c;
    if (d == null) return const SizedBox.shrink();
    final total = (d['total'] ?? 0) as int;
    final posso = d['posso'] == true;
    if (total == 0 && !posso) return const SizedBox.shrink();
    final quem = (d['quem'] is List) ? List<String>.from((d['quem'] as List).map((e) => '$e')) : <String>[];
    final eu = d['eu_certifiquei'] == true;
    return Container(
      width: double.infinity, margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(total > 0 ? '✅ Certificado por $total membro${total == 1 ? '' : 's'}' : 'Ainda sem certificados', style: const TextStyle(color: ouro, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(quem.isNotEmpty ? 'Por: ${quem.join(', ')}${total > quem.length ? ' e outros' : ''}' : 'Só amigos podem certificar um perfil.', style: const TextStyle(color: suave, fontSize: 13)),
        if (posso) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton(
          onPressed: busy ? null : () async {
            setState(() => busy = true);
            try { await sb.rpc(eu ? 'remover_certificacao' : 'certificar_perfil', params: {'p_alvo': widget.alvo}); } catch (e) { if (mounted) aviso(context, 'Não foi possível concluir.'); }
            busy = false;
            carregar();
          },
          child: Text(eu ? 'Remover meu certificado' : '✅ Certificar este perfil (conheço, é real)'),
        )),
      ]),
    );
  }
}

class _MuralInline extends StatefulWidget {
  final String perfil;
  const _MuralInline({required this.perfil});
  @override
  State<_MuralInline> createState() => _MuralInlineState();
}

class _MuralInlineState extends State<_MuralInline> {
  List<Map<String, dynamic>> itens = [];
  final tx = TextEditingController();
  bool enviando = false;
  final eu = sb.auth.currentUser!.id;
  @override
  void initState() { super.initState(); carregar(); }
  Future<void> carregar() async {
    try { itens = await _lista('recados_do_perfil', {'p_perfil': widget.perfil, 'p_antes': null}); } catch (_) {}
    if (mounted) setState(() {});
  }
  Future<void> enviar() async {
    final t = tx.text.trim();
    if (t.isEmpty) { aviso(context, 'Escreva o recado.'); return; }
    setState(() => enviando = true);
    try { await sb.from('recados').insert({'perfil': widget.perfil, 'autor': eu, 'texto': t}); tx.clear(); if (mounted) aviso(context, 'Recado enviado ✓'); }
    catch (e) { if (mounted) aviso(context, '$e'.contains('Limite') ? 'Limite de recados atingido.' : 'Não foi possível enviar o recado.'); }
    if (mounted) setState(() => enviando = false);
    carregar();
  }
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(controller: tx, maxLength: 500, minLines: 2, maxLines: 4, decoration: const InputDecoration(hintText: 'Deixe um recado no mural…')),
        Align(alignment: Alignment.centerRight, child: ElevatedButton(onPressed: enviando ? null : enviar, child: const Text('Enviar'))),
        if (itens.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Nenhum recado ainda.', style: TextStyle(color: suave))),
        for (final r in itens.take(10))
          Container(
            width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${r['apelido'] ?? ''}', style: const TextStyle(color: ouro, fontWeight: FontWeight.w700))),
                Text(tempo(r['criado_em'] as String?), style: const TextStyle(color: suave, fontSize: 12)),
                if (r['posso_apagar'] == true) IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 18, color: suave), onPressed: () async { try { await sb.from('recados').delete().eq('id', r['id']); } catch (_) {} carregar(); }),
              ]),
              Text('${r['texto'] ?? ''}'),
            ]),
          ),
        if (itens.length > 10) TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaRecados(perfil: widget.perfil))), child: const Text('Ver todos os recados', style: TextStyle(color: ouro))),
      ]);
}

class _PubsDe extends StatefulWidget {
  final String autor;
  const _PubsDe({required this.autor});
  @override
  State<_PubsDe> createState() => _PubsDeState();
}

class _PubsDeState extends State<_PubsDe> {
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;
  @override
  void initState() { super.initState(); carregar(); }
  Future<void> carregar() async {
    try {
      final r = await sb.rpc('feed', params: {'p_modo': 'autor', 'p_autor': widget.autor, 'p_antes': null, 'p_limite': 10});
      itens = (r as List).cast<Map<String, dynamic>>();
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }
  @override
  Widget build(BuildContext context) {
    if (carregando) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: ouro)));
    if (itens.isEmpty) return const Padding(padding: EdgeInsets.all(8), child: Text('Nenhuma publicação ainda.', style: TextStyle(color: suave)));
    return Column(children: [for (final p in itens) Cartao(key: ValueKey(p['id']), p: p, aoMudar: carregar)]);
  }
}
