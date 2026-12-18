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
import 'radar.dart' show posicaoSilenciosa;
import 'rosto.dart' show TelaFotosRosto;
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
  final Widget Function(String aba)? vazioWidget;
  const _ListaAbas({this.vazioWidget, required this.titulo, required this.abas, required this.carregar, required this.item, this.vazio = 'Ninguém por aqui.', this.abaInicial, this.aviso, this.filtros = false, this.carregarF, this.contagens, this.topo});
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
                      if (itens.isEmpty) (widget.vazioWidget != null && !falhou ? widget.vazioWidget!(aba) : Padding(padding: const EdgeInsets.all(28), child: Center(child: Text(falhou ? 'Não foi possível carregar.' : widget.vazio, style: const TextStyle(color: suave))))),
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


// ---------------------------------------------------------------- Amigos (tela principal, no layout da comunidade)
class _AmigosHome extends StatefulWidget {
  const _AmigosHome();
  @override
  State<_AmigosHome> createState() => _AmigosHomeState();
}

class _AmigosHomeState extends State<_AmigosHome> {
  String tipo = '', uf = '';
  List<Map<String, dynamic>> itens = [];
  int pedidos = 0, mostrar = 6, paraCertificar = 0;
  Map<String, dynamic> lib = {};
  List<Map<String, dynamic>> todos = [];
  bool carregando = true, falhou = false;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() { carregando = true; falhou = false; });
    try {
      itens = await _lista('lista_amigos', {'p_dono': null, 'p_filtro': 'todos', 'p_tipo': tipo.isEmpty ? null : tipo, 'p_uf': uf.isEmpty ? null : uf});
    } catch (_) { itens = []; falhou = true; }
    try { pedidos = (await _lista('lista_amigos', {'p_dono': null, 'p_filtro': 'pedidos', 'p_tipo': null, 'p_uf': null})).length; } catch (_) {}
    try { todos = (tipo.isEmpty && uf.isEmpty) ? itens : await _lista('lista_amigos', {'p_dono': null, 'p_filtro': 'todos', 'p_tipo': null, 'p_uf': null}); } catch (_) {}
    try { paraCertificar = (await _lista('amigos_para_certificar')).length; } catch (_) {}
    try { final l = await _lista('minha_liberacao'); lib = l.isNotEmpty ? l.first : {}; } catch (_) {}
    mostrar = 6;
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
    final ta = '${p['tipo_amizade']}';
    final verificado = ta == 'real' && p['gps'] == true;
    final am = p['intimo'] == true ? 'Amigo Íntimo' : verificado ? '✓ Amigo Real Verificado' : {'real': 'Amigo Real', 'virtual': 'Amigo Virtual', 'conflito': 'Conflito de amizade'}[ta] ?? '';
    final cor = p['intimo'] == true ? const Color(0xFFE0457B) : verificado ? const Color(0xFF51B36A) : ta == 'conflito' ? const Color(0xFFFF8787) : texto;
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
            if ('${p['cidade'] ?? ''}'.isNotEmpty) Row(children: [const Icon(Icons.location_on, size: 13, color: suave), const SizedBox(width: 2), Flexible(child: Text('${p['cidade']}${p['uf'] != null ? ' . ${p['uf']}' : ''}', style: const TextStyle(color: suave, fontSize: 12.5)))]),
            if (am.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 1), child: Text(am, style: TextStyle(color: cor, fontSize: 13.5))),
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
            if (lib['liberado'] == false) Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 8), padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0x33E0457B), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE0457B))),
              child: Text('Perfil em certificação: ${lib['certificadores'] ?? 0} de ${lib['minimo'] ?? 5} certificadores. Até completar, você não cria eventos, círculos nem tópicos. Peça a amigos que certifiquem você.', style: const TextStyle(fontSize: 13)),
            ),
            _atalho('🎉', 'Convidar Amigos para o CL', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaConvites()))),
            _atalho('➕', 'Pedidos de Amizade ($pedidos)', () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const _PedidosAmizade())); carregar(); }),
            _atalho('👑', 'Amigos para Certificar ($paraCertificar)', () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaCertificar())); carregar(); }),
            _atalho('✅', 'Amigos para Avaliar', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaAvaliar()))),
            _atalho('📍', 'Verificar Amizade por GPS', () => showDialog<void>(context: context, builder: (d) => AlertDialog(
              backgroundColor: cartao,
              title: const Text('Amizade por GPS'),
              content: const Text('Quando estiverem no mesmo local (até 50 metros), abra o perfil da pessoa, toque em "mais…" e escolha "Pedir amizade por GPS". Se ela aceitar, também no mesmo local, vocês viram Amigos Reais já certificados. Se não aceitar, o pedido some e só dá para tentar de novo por número, nome ou GPS.', style: TextStyle(color: suave)),
              actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Entendi'))],
            ))),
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
            else ...[
              for (final p in itens.take(mostrar)) _linha(p),
              if (itens.length > mostrar) TextButton(onPressed: () => setState(() => mostrar += 20), child: const Text('mostrar mais amigos...', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
              Container(
                margin: const EdgeInsets.fromLTRB(10, 8, 10, 0), padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Estatísticas da sua lista de amigos:', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(child: Text('${todos.length} Amigos\n${todos.where((e) => e['tipo_amizade'] == 'conflito').length} Conflitos', style: const TextStyle(color: suave, height: 1.5))),
                    Expanded(child: Text('${todos.where((e) => e['tipo_amizade'] == 'real').length} Amigos Reais\n${todos.where((e) => e['tipo_amizade'] == 'virtual').length} Amigos Virtuais', style: const TextStyle(color: suave, height: 1.5))),
                  ]),
                  const SizedBox(height: 10),
                  const Text('Adicionar um perfil como Amigo Real sem conhecê-lo pessoalmente configura fraude e você poderá ser excluído da comunidade.', style: TextStyle(color: suave, fontSize: 11.5)),
                ]),
              ),
            ],
          ]),
        ),
      );
}

/// Amigos que ainda não foram certificados por mim.
class TelaCertificar extends StatelessWidget {
  const TelaCertificar({super.key});
  @override
  Widget build(BuildContext context) => _ListaAbas(
        titulo: 'Amigos para Certificar',
        abas: const [['x', 'Amigos']],
        aviso: 'Certifique só quem você conhece pessoalmente e sabe que é real. Isso protege a comunidade de perfis falsos.',
        vazio: 'Nenhum amigo esperando certificado.',
        carregar: (_) => _lista('amigos_para_certificar'),
        item: (c, aba, p, rec) => _Pessoa(p: p, sub: '${p['cidade'] ?? ''}', botoes: [
          _bt('✅ Certificar (conheço, é real)', () async {
            try { await sb.rpc('certificar_perfil', params: {'p_alvo': p['membro']}); if (c.mounted) aviso(c, 'Perfil certificado ✓'); } catch (_) { if (c.mounted) aviso(c, 'Não foi possível certificar.'); }
            rec();
          }, ouroBt: true),
        ]),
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
        titulo: 'MINHAS PAQUERAS',
        abas: const [['todas', 'Todas', 'n_todas'], ['retribuidas', 'Retribuídas', 'n_retribuidas'], ['favoritos', '⭐ Favoritos', 'n_favoritos']],
        vazio: 'Nenhuma Paquera',
        vazioWidget: (aba) => Padding(padding: const EdgeInsets.fromLTRB(24, 40, 24, 30), child: Column(children: [
          Stack(alignment: Alignment.center, children: const [SizedBox(width: 110, height: 80), Positioned(left: 8, top: 14, child: Icon(Icons.favorite_border, size: 64, color: linha)), Positioned(right: 8, top: 0, child: Icon(Icons.favorite_border, size: 52, color: linha))]),
          const SizedBox(height: 14),
          Text(aba == 'favoritos' ? 'Nenhum Favorito' : aba == 'retribuidas' ? 'Nenhuma Paquera Retribuída' : 'Nenhuma Paquera', style: const TextStyle(color: suave, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Text(aba == 'favoritos' ? 'Toque em Favoritar no perfil de quem você quer ter à mão. Só você vê.' : 'Procure perfis que te interessem e clique em PAQUERAR.\nSe a sua paquera for retribuída, pode deixar que a gente te avisa!', textAlign: TextAlign.center, style: const TextStyle(color: suave, fontSize: 13, height: 1.4)),
          if (aba != 'favoritos') const Padding(padding: EdgeInsets.only(top: 14), child: Text('Divirta-se!', style: TextStyle(color: suave, fontSize: 13))),
        ])),
        contagens: () async {
          final out = <String, dynamic>{};
          for (final m in const ['todas', 'retribuidas']) { try { out['n_$m'] = (await _lista('minhas_paqueras', {'p_modo': m})).length; } catch (_) {} }
          try { out['n_favoritos'] = (await _lista('meus_favoritos')).length; } catch (_) {}
          return out;
        },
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
        titulo: 'MINHAS ANOTAÇÕES',
        abas: const [['x', 'Anotações']],
        vazio: 'Você ainda não fez anotações.',
        contagens: () async {
          try { return {'n': (await _lista('minhas_anotacoes')).length}; } catch (_) { return <String, dynamic>{}; }
        },
        topo: (ctx, n) {
          final q = (n['n'] as int?) ?? 0;
          return Container(
            width: double.infinity, margin: const EdgeInsets.fromLTRB(10, 10, 10, 4), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)),
            child: Text('VOCÊ FEZ $q ${q == 1 ? 'ANOTAÇÃO' : 'ANOTAÇÕES'}', style: const TextStyle(color: suave, fontSize: 13)),
          );
        },
        vazioWidget: (_) => Padding(padding: const EdgeInsets.fromLTRB(18, 24, 18, 20), child: Column(children: const [
          Text('Você pode fazer anotações sobre perfis da Comunidade.', textAlign: TextAlign.center, style: TextStyle(color: suave, height: 1.4)),
          SizedBox(height: 14),
          Text('Acesse o perfil que deseja fazer uma anotação e clique no botão ANOTAÇÃO.', textAlign: TextAlign.center, style: TextStyle(color: suave, height: 1.4)),
          SizedBox(height: 14),
          Text('Você pode usar suas anotações para guardar dados e informações sobre um perfil, para que você se lembre depois.', textAlign: TextAlign.center, style: TextStyle(color: suave, height: 1.4)),
          SizedBox(height: 14),
          Text('Todas as suas anotações são privadas e só você tem acesso a elas.', textAlign: TextAlign.center, style: TextStyle(color: suave, height: 1.4)),
          SizedBox(height: 14),
          Text('As anotações feitas por você estarão nessa página, sempre que quiser consultá-las.', textAlign: TextAlign.center, style: TextStyle(color: suave, height: 1.4)),
        ])),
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
/// Cartão do membro no topo das telas (avatar, ♂♀ nome, cidade . UF, pílulas Ele/Ela com idade e orientação).
Widget cartaoMembroTopo(Map<String, dynamic>? p) {
  if (p == null) return const SizedBox();
  final casal = p['tipo'] == 'casal';
  final d = (p['detalhes'] is Map) ? Map<String, dynamic>.from(p['detalhes'] as Map) : <String, dynamic>{};
  Map<String, dynamic> pessoa(int n) => (d['p$n'] is Map) ? Map<String, dynamic>.from(d['p$n'] as Map) : <String, dynamic>{};
  Widget pil(int n) {
    final sx = p[n == 1 ? 'sexo_1' : 'sexo_2'] as String?;
    final cor = sx == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B);
    final nome = '${pessoa(n)['nome'] ?? ''}'.isNotEmpty ? '${pessoa(n)['nome']}' : (sx == 'M' ? 'Ele' : 'Ela');
    final o = '${pessoa(n)['orientacao'] ?? ''}'.replaceAll('Heterossexual', 'Hetero');
    final idade = p['idade_$n'];
    return Container(
      margin: const EdgeInsets.only(top: 6), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: cor.withOpacity(.14), borderRadius: BorderRadius.circular(18)),
      child: Text('${sx == 'M' ? '😈' : '🍑'} $nome${idade != null ? ' . $idade Anos' : ''}${o.isNotEmpty ? ' ($o)' : ''}', style: TextStyle(color: cor, fontSize: 13.5, fontWeight: FontWeight.w600)),
    );
  }
  return Container(
    padding: const EdgeInsets.all(12), margin: const EdgeInsets.fromLTRB(10, 10, 10, 8),
    decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}', tam: 54, emoji: casal ? '💑' : p['tipo'] == 'solteira' ? '👩' : '👨'),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final sx in [p['sexo_1'], if (casal) p['sexo_2']]) if (sx != null) Text('${sx == 'M' ? '♂' : '♀'} ', style: TextStyle(color: sx == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w700, fontSize: 17)),
          Text('${p['apelido']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ]),
        Text('${p['cidade'] ?? ''} . ${p['uf'] ?? ''}', style: const TextStyle(color: suave, fontSize: 12.5)),
        pil(1),
        if (casal) pil(2),
      ])),
    ]),
  );
}

class TelaDepoimentos extends StatelessWidget {
  final String? perfil;
  const TelaDepoimentos({super.key, this.perfil});
  @override
  Widget build(BuildContext context) {
    final eu = perfil ?? sb.auth.currentUser!.id;
    final outro = perfil != null && perfil != sb.auth.currentUser!.id;
    return _ListaAbas(
      titulo: 'DEPOIMENTOS',
      abas: outro ? const [['recebidos', 'Recebidos', 'n_recebidos']] : const [['recebidos', 'Recebidos', 'n_recebidos'], ['enviados', 'Enviados', 'n_enviados']],
      vazio: 'Nenhum Depoimento',
      vazioWidget: (_) => Padding(padding: const EdgeInsets.symmetric(vertical: 44), child: Column(children: const [
        Icon(Icons.description_outlined, size: 84, color: linha),
        SizedBox(height: 14),
        Text('Nenhum Depoimento', style: TextStyle(color: suave, fontSize: 16, fontWeight: FontWeight.w700)),
      ])),
      contagens: () async {
        final out = <String, dynamic>{};
        try { final q = await sb.from('perfis_publicos').select('apelido, tipo, sexo_1, sexo_2, idade_1, idade_2, cidade, uf, foto_perfil, detalhes').eq('id', eu).maybeSingle(); if (q != null) out['perfil'] = Map<String, dynamic>.from(q); } catch (_) {}
        for (final m in [if (!outro) ...['recebidos', 'enviados'] else 'recebidos']) {
          try { out['n_$m'] = (await _lista('depoimentos_de', {'p_id': eu, 'p_modo': m})).length; } catch (_) {}
        }
        return out;
      },
      topo: (ctx, n) => Column(children: [
        cartaoMembroTopo(n['perfil'] as Map<String, dynamic>?),
        Container(
          width: double.infinity, margin: const EdgeInsets.fromLTRB(10, 0, 10, 6), padding: const EdgeInsets.all(10), alignment: Alignment.center,
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)),
          child: Text('DEPOIMENTOS DE ${'${(n['perfil'] as Map?)?['apelido'] ?? ''}'.toUpperCase()}', style: const TextStyle(color: suave, fontSize: 12.5)),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(14, 2, 14, 6), child: Text('Depoimentos só são trocados entre Amigos Reais. Os recebidos só aparecem no seu perfil depois que você aceita.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 12))),
      ]),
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
  List<Map<String, dynamic>> itens = [], enviados = [];
  bool verEnviados = false;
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
    if (widget.perfil == null) {
      try {
        final e = List<Map<String, dynamic>>.from(await sb.from('recados').select('id, perfil, texto, criado_em').eq('autor', eu).order('criado_em', ascending: false).limit(50));
        final ids = {for (final x in e) '${x['perfil']}'}.toList();
        final nomes = <String, Map<String, dynamic>>{};
        if (ids.isNotEmpty) { for (final q in await sb.from('perfis_publicos').select('id, apelido, uf, tipo, sexo_1, sexo_2, foto_perfil').inFilter('id', ids)) { nomes['${q['id']}'] = Map<String, dynamic>.from(q); } }
        enviados = [for (final x in e) {...x, ...?nomes['${x['perfil']}'], 'id': x['id'], 'dest': x['perfil']}];
      } catch (_) {}
    }
    if (mounted) setState(() => carregando = false);
  }

  Future<void> escrever([String? para]) async {
    final t = await _pedirTexto(context, 'Deixar recado', 'Escreva o recado', inicial: para == null ? '' : '');
    if (t == null || t.length < 2) return;
    try { await sb.from('recados').insert({'perfil': para ?? alvo, 'autor': eu, 'texto': t}); if (mounted) aviso(context, 'Recado enviado ✓'); } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
    carregar();
  }

  String _dh(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '';
    String z(int n) => n.toString().padLeft(2, '0');
    return '${z(d.day)}/${z(d.month)}/${d.year} - ${z(d.hour)}:${z(d.minute)}h';
  }

  Widget _quem(Map<String, dynamic> r) {
    final sx = <dynamic>[r['sexo_1'], if (r['tipo'] == 'casal') r['sexo_2']];
    final nome = '${r['apelido'] ?? ''}${r['uf'] != null ? ' . ${r['uf']}' : ''}';
    return Text.rich(TextSpan(children: [
      for (final x in sx) if (x != null) TextSpan(text: '${x == 'M' ? '♂' : '♀'}', style: TextStyle(color: x == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B))),
      TextSpan(text: ' $nome'),
    ]), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5));
  }

  Widget _cartaoRecado(Map<String, dynamic> r, {required bool recebido}) {
    final outro = '${recebido ? r['autor'] : r['dest']}';
    final auto = r['automatico'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: outro))), child: Avatar(caminho: r['foto_perfil'] as String?, apelido: '${r['apelido'] ?? ''}', tam: 48)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _quem(r),
          const SizedBox(height: 4),
          Text('${r['texto'] ?? ''}', style: const TextStyle(fontSize: 14.5, height: 1.3)),
          if (auto) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Este é um recado automático. Não é necessário respondê-lo.', style: TextStyle(color: suave, fontSize: 12))),
          const SizedBox(height: 6),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('${_dh(r['criado_em'] as String?)} . ', style: const TextStyle(color: suave, fontSize: 12)),
            if (recebido && !auto) ...[
              InkWell(onTap: () => escrever(outro), child: const Text('Responder', style: TextStyle(color: Color(0xFF4A8FD8), fontSize: 12.5))),
              const Text(' . ', style: TextStyle(color: suave, fontSize: 12)),
            ],
            if (recebido ? r['posso_apagar'] != false : true)
              InkWell(onTap: () async { try { await sb.from('recados').delete().eq('id', r['id']); } catch (_) {} carregar(); }, child: const Text('Excluir', style: TextStyle(color: erro, fontSize: 12.5))),
          ]),
        ])),
      ]),
    );
  }

  Widget _atalho(IconData ic, String t, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
          child: Row(children: [Icon(ic, color: const Color(0xFF4A8FD8)), const SizedBox(width: 14), Expanded(child: Text(t, style: const TextStyle(fontSize: 15)))]),
        ),
      );

  Widget _aba(String t, IconData ic, bool on, VoidCallback f) => Expanded(
        child: InkWell(
          onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(color: on ? cartao : cartao2, border: Border(bottom: BorderSide(color: on ? ouro : linha, width: 2))),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(ic, size: 16, color: on ? ouro : suave), const SizedBox(width: 6), Text(t, style: TextStyle(color: on ? ouro : suave, fontWeight: FontWeight.w600))]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (widget.perfil == null) {
      final pend = notif.value['depoimentos'] ?? 0;
      final lista = verEnviados ? enviados : itens;
      return Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Meus Recados')),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(padding: const EdgeInsets.fromLTRB(10, 10, 10, 30), children: [
                _atalho(Icons.rate_review_outlined, 'Depoimentos Pendentes ($pend)', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaDepoimentos()))),
                _atalho(Icons.sticky_note_2_outlined, 'Minhas Anotações', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaAnotacoes()))),
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
                  child: Row(children: [
                    const Icon(Icons.mail_outline, color: suave),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Meus Recados', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                    Text('Recebidos: ${itens.length} de 200', style: const TextStyle(color: suave, fontSize: 11.5)),
                  ]),
                ),
                Row(children: [_aba('Recebidos', Icons.arrow_downward, !verEnviados, () => setState(() => verEnviados = false)), _aba('Enviados', Icons.arrow_upward, verEnviados, () => setState(() => verEnviados = true))]),
                const SizedBox(height: 10),
                if (lista.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(verEnviados ? 'Você ainda não enviou recados.' : 'Ninguém deixou recado ainda.', style: const TextStyle(color: suave)))),
                for (final r in lista) _cartaoRecado(r, recebido: !verEnviados),
              ]),
      );
    }
    return Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Recados')),
        floatingActionButton: FloatingActionButton.extended(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), icon: const Icon(Icons.edit), label: const Text('Deixar recado'), onPressed: () => escrever()),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : itens.isEmpty
                ? const Center(child: Text('Seja o primeiro a deixar um recado!', style: TextStyle(color: suave)))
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
  bool pagante = false, gpsPend = false;
  Map<String, dynamic> dist = {}, rostoInfo = {};
  Map<String, dynamic> sig = {};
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
    try { fotos = await _lista('fotolog_de2', {'p_id': widget.id}); } catch (_) { try { fotos = await _lista('fotolog_de', {'p_id': widget.id}); } catch (_) {} }
    if (widget.id != eu) { try { final l = await _lista('distancia_membro', {'p_id': widget.id}); dist = l.isNotEmpty ? l.first : {}; } catch (_) {} }
    try { final l = await _lista('fotos_rosto_info', {'p_dono': widget.id}); rostoInfo = l.isNotEmpty ? l.first : {}; } catch (_) {}
    try { final g = await sb.rpc('amizade_gps_pendente', params: {'p_id': widget.id}); gpsPend = g == true; } catch (_) {}
    try { final l = await _lista('signo_aniversario', {'p_id': widget.id}); sig = l.isNotEmpty ? l.first : {}; } catch (_) {}
    if (widget.id == eu) {
      try { final a = await sb.rpc('minha_assinatura'); final l = (a is List && a.isNotEmpty) ? a.first : a; pagante = l is Map && l['ativa'] == true && l['isento'] != true && l['admin'] != true; } catch (_) {}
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

  Future<void> _infoIntimos() => showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          backgroundColor: cartao,
          title: const Text('Amigos Íntimos', textAlign: TextAlign.center),
          content: SingleChildScrollView(child: Text(
            'AMIGO SOCIAL é aquele que você conhece pessoalmente, mas não se relacionou intimamente.\n\nAMIGO ÍNTIMO é aquele que você já se relacionou intimamente.\n\n${p!['apelido']} marcou ${r['intimos_marcou'] ?? 0} Amigos Íntimos.\n\n${r['intimos_marcaram'] ?? 0} Amigos marcaram ${p!['apelido']} como Íntimo. (não é possível saber quem são)\n\n${p!['apelido']} tem ${r['intimos_mutuos'] ?? 0} Amigos Íntimos retribuídos. (não é possível saber quem são)',
            textAlign: TextAlign.center, style: const TextStyle(color: suave, height: 1.4))),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))],
        ),
      );

  Future<void> _infoAvaliacao() => showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          backgroundColor: cartao,
          title: const Text('Avaliação de Perfis', textAlign: TextAlign.center),
          content: const SingleChildScrollView(child: Text(
            'Você pode avaliar seus Amigos Reais apontando as características que melhor os descrevem, na sua opinião. Com base nessas avaliações, as características mais apontadas pelos Amigos Reais de cada um serão exibidas nos perfis.\n\nVocê só pode avaliar Amigos Reais. Da mesma forma, apenas seus Amigos Reais poderão avaliá-lo.',
            textAlign: TextAlign.center, style: TextStyle(color: suave, height: 1.4))),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))],
        ),
      );

  Future<void> _anotar() async {
    final t = await _pedirTexto(context, 'Anotação sobre ${p!['apelido']}', 'Só você vê', inicial: '${r['anotacao'] ?? ''}', ok: 'Salvar');
    if (t != null) rpc('salvar_anotacao', {'p_id': widget.id, 'p_texto': t}, 'Anotação salva ✓');
  }

  Future<void> _gps(bool pedir) async {
    aviso(context, 'Pegando sua localização…');
    final pos = await posicaoSilenciosa();
    if (pos == null) { if (mounted) aviso(context, 'Ative o GPS e a permissão de localização para usar esta função.'); return; }
    try {
      final m = await sb.rpc(pedir ? 'amizade_gps_pedir' : 'amizade_gps_aceitar', params: {'p_id': widget.id, 'p_lat': pos.latitude, 'p_lng': pos.longitude});
      if (mounted) aviso(context, '$m'.isEmpty || m == null ? (pedir ? 'Pedido por GPS enviado ✓' : 'Amizade por GPS confirmada ✓') : '$m');
    } catch (_) { if (mounted) aviso(context, pedir ? 'Não foi possível pedir por GPS.' : 'Não deu certo: vocês precisam estar a até 50 metros um do outro.'); }
    carregar();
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

  String _haMin(dynamic m) {
    final n = (m is num) ? m.toInt() : 0;
    if (n < 60) return 'há ${n < 1 ? 1 : n} min';
    if (n < 1440) return 'há ${n ~/ 60} ${n ~/ 60 == 1 ? 'hora' : 'horas'}';
    return 'há ${n ~/ 1440} ${n ~/ 1440 == 1 ? 'dia' : 'dias'}';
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
    Widget cx(List<Widget> filhos) => Container(
          width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: Column(children: filhos),
        );
    Widget tit(String t) => Padding(padding: const EdgeInsets.only(top: 8, bottom: 6), child: Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)));
    Widget lin(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 2.5), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(k, textAlign: TextAlign.right, style: const TextStyle(color: suave, fontSize: 13.5, fontWeight: FontWeight.w700))),
          const SizedBox(width: 14),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 14))),
        ]));
    Widget bloco(String t, String v, {Color? cor}) => Padding(padding: const EdgeInsets.only(top: 14), child: Column(children: [
          Text(t, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 3),
          Text(v, textAlign: TextAlign.center, style: TextStyle(color: cor ?? texto, fontSize: 14, height: 1.35)),
        ]));
    final out = <Widget>[];
    final corpo = <Widget>[];
    for (final c in camposGeral) { final v = d[c[0]]; if (v != null && '$v'.isNotEmpty) corpo.add(lin('${c[1]}', '$v')); }
    for (final n in [1, 2]) {
      final pi = d['p$n'];
      if (pi is! Map || pi.isEmpty || (n == 2 && !casal)) continue;
      final sx = n == 1 ? p!['sexo_1'] : p!['sexo_2'];
      final linhas = <Widget>[];
      final idade = p!['idade_$n'];
      if (idade != null) linhas.add(lin('Idade', '$idade Anos'));
      if (sig['signo_$n'] != null) linhas.add(lin('Signo', '${sig['signo_$n']}'));
      if (sig['mes_$n'] != null) linhas.add(lin('Aniversário', '${sig['mes_$n']}'));
      for (final c in camposPessoa) { final v = pi[c[0]]; if (v != null && '$v'.isNotEmpty) linhas.add(lin('${c[1]}', c[0] == 'altura' ? '$v cm' : c[0] == 'peso' ? '$v kg' : '$v')); }
      if (linhas.isEmpty) continue;
      final nome = '${pi['nome'] ?? ''}'.trim();
      corpo.add(tit(nome.isNotEmpty ? nome : (casal ? (sx == 'M' ? 'Ele' : 'Ela') : 'Sobre mim')));
      corpo.addAll(linhas);
    }
    if (corpo.isNotEmpty) out.add(cx(corpo));
    final inter = d['interesse'];
    final pr = d['praticas'];
    final extra = <Widget>[];
    if (inter is List && inter.isNotEmpty) extra.add(bloco('Interesse em:', inter.join(', ')));
    final fet = d['fetiches'];
    if (fet is List && fet.isNotEmpty) extra.add(bloco('Fetiches:', fet.join(', ')));
    if (pr is Map && pr.isNotEmpty) {
      String grupo(String nivel) => [for (final e in pr.entries) if ('${e.value}' == nivel) '${e.key}'].join(', ');
      final sempre = grupo('sempre'), vezes = grupo('vezes'), nao = grupo('nao');
      extra.add(bloco('Curte Sempre:', sempre.isEmpty ? 'Não Informado' : sempre, cor: sempre.isEmpty ? erro : null));
      extra.add(bloco('Curte as Vezes:', vezes.isEmpty ? 'Não Informado' : vezes, cor: vezes.isEmpty ? erro : null));
      extra.add(bloco('Não Curte:', nao.isEmpty ? 'Não Informado' : nao, cor: nao.isEmpty ? erro : null));
    }
    if (extra.isNotEmpty) out.add(Container(width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)), child: Column(children: extra)));
    return out;
  }

  Widget _faixa(String t, Color c) => Container(
        width: double.infinity, margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
        child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
      );

  String _emailMascarado() {
    final e = sb.auth.currentUser?.email ?? '';
    final i = e.indexOf('@');
    if (i < 1) return e;
    final dom = e.substring(i + 1), pt = dom.lastIndexOf('.');
    String m(String x, int k) => x.length <= k ? x : x.substring(0, k) + '___';
    return '${m(e.substring(0, i), 3)}@${m(dom.substring(0, pt < 0 ? dom.length : pt), 1)}${pt < 0 ? '' : dom.substring(pt)}';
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
    final intimosMarcou = (r['intimos_marcou'] ?? 0) as num, intimosMarcaram = (r['intimos_marcaram'] ?? 0) as num;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(nome), actions: [
        if (!meu) PopupMenuButton<String>(
          color: cartao,
          onSelected: (v) => v == 'd' ? denunciar() : bloquear(),
          itemBuilder: (_) => const [PopupMenuItem(value: 'd', child: Text('Denunciar perfil')), PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))],
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(10, 10, 10, 30), children: [
        if (p!['procura'] is List && (p!['procura'] as List).isNotEmpty) _faixa('Procura ${(p!['procura'] as List).join(', ')}.', const Color(0xFF8E3AAE)),
        if (p!['detalhes'] is Map && (p!['detalhes'] as Map)['sai_sozinho_1'] == true) _faixa('${p!['sexo_1'] == 'F' ? 'Ela é liberada' : 'Ele é liberado'} para sair ${p!['sexo_1'] == 'F' ? 'sozinha' : 'sozinho'}.', const Color(0xFF2F94D8)),
        if (casal && p!['detalhes'] is Map && (p!['detalhes'] as Map)['sai_sozinho_2'] == true) _faixa('${p!['sexo_2'] == 'M' ? 'Ele é liberado' : 'Ela é liberada'} para sair ${p!['sexo_2'] == 'M' ? 'sozinho' : 'sozinha'}.', const Color(0xFFD63AB4)),
        Container(
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            SizedBox(
              height: 160,
              width: double.infinity,
              child: capaUrl != null
                  ? reinv(Image.network(capaUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2)))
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
                Text('${_visto(p!['ultimo_acesso'] as String?)}${dist['km'] != null ? ' | ${dist['km']} km (${_haMin(dist['ha_minutos'])})' : ''}', style: TextStyle(color: online ? const Color(0xFF51B36A) : suave, fontSize: 13, fontWeight: FontWeight.w600)),
                Text(dist['cidade'] != null ? 'Próximo de ${dist['cidade']} . ${dist['uf'] ?? p!['uf'] ?? ''}' : '${p!['cidade'] ?? ''} . ${p!['uf'] ?? ''}', style: const TextStyle(color: suave)),
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(children: [
                  Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                    if (aFimDe != null) _badge('🔥 A FIM DE ${aFimDe!.toUpperCase()} HOJE!', const Color(0xFFE0457B)),
                    if (p!['verificado'] == true) _badge('🔞 Maioridade Verificada', const Color(0xFFF3ECE0)),
                    _badge('👑 ${anos >= 1 ? '$anos ${anos == 1 ? 'Ano' : 'Anos'}' : 'Novo'} na comunidade', ouro),
                    if (amigosReais > 0) _badge('✓ $amigosReais Amigos Reais', const Color(0xFF51B36A)),
                    if (verif > 0) _badge('✓ $verif Amigos Reais Verificados por GPS', const Color(0xFF51B36A)),
                    _badge(emComum > 0 ? '🤝 $emComum Amigos Reais em comum' : 'Nenhum Amigo Real em comum', const Color(0xFF4A8FD8)),
                    if (((rostoInfo['total'] ?? 0) as num) > 0) GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaFotosRosto(id: meu ? null : widget.id))), child: _badge('🔒 ${rostoInfo['total']} Fotos de Rosto', const Color(0xFF4A8FD8))),
                    for (final k in ['marido', 'esposa', 'casal']) if (fotos.where((f) => f['pessoa'] == k).isNotEmpty)
                      GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaFotolog(id: widget.id, abaInicial: k))), child: _badge('${k == 'marido' ? '♂' : k == 'esposa' ? '♀' : '♂♀'} ${fotos.where((f) => f['pessoa'] == k).length} Imagens ${k == 'esposa' ? 'da' : 'do'} ${k == 'marido' ? 'Marido' : k == 'esposa' ? 'Esposa' : 'Casal'}', const Color(0xFF4A8FD8))),
                    if (naAgenda > 0) _badge('📅 $naAgenda ${naAgenda == 1 ? 'Evento na Agenda' : 'Eventos na Agenda'}', const Color(0xFF4A8FD8)),
                    if (intimos > 0 || intimosMarcou > 0 || intimosMarcaram > 0) GestureDetector(onTap: _infoIntimos, child: _badge('🔥 $intimos Amigos Íntimos  ?', const Color(0xFFE0457B))),
                    if ((n['convidados'] ?? 0) is num && (n['convidados'] as num) > 0) _badge('✉️ ${n['convidados']} Convidados', const Color(0xFF4A8FD8)),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                    _badge('${casal ? 'Ele/Ela 1: ' : ''}${p!['idade_1'] ?? ''} Anos', corSexo(p!['sexo_1'])),
                    if (casal) _badge('${p!['idade_2'] ?? ''} Anos', corSexo(p!['sexo_2'])),
                  ]),
                  if (medalhas.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [for (final m in medalhas) _badge(m, ouro), GestureDetector(onTap: _infoAvaliacao, child: _badge('?', suave))])),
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
                        _acao(am == 'amigos' ? '🤝' : '👥', am == 'amigos' ? (r['tipo'] == 'real' ? 'Real' : r['tipo'] == 'virtual' ? 'Virtual' : 'Conflito') : am == 'enviada' ? 'Pedido enviado' : am == 'recebida' ? 'Aceitar amigo' : 'Add Amigo', () {
                          if (am == 'nenhuma') { pedirAmizade(); }
                          else if (am == 'enviada') { rpc('remover_amizade', {'p_id': widget.id}, 'Pedido cancelado'); }
                          else if (am == 'recebida') { _decidirAmizade(); }
                          else { _menuAmigo(); }
                        }, on: am == 'amigos'),
                        _acao(n['sigo'] == true ? '✓' : '➕', n['sigo'] == true ? 'Seguindo' : 'Seguir', () => rpc('alternar_seguir', {'p_membro': widget.id}), on: n['sigo'] == true),
                        _acao(r['retribuida'] == true ? '💞' : '💘', r['retribuida'] == true ? 'Retribuída' : r['paquerei'] == true ? 'Paquerado' : 'Paquerar', () => rpc('paquerar', {'p_id': widget.id}), on: r['paquerei'] == true),
                        _acao('⭐', r['favorito'] == true ? 'Favorito' : 'Favoritar', () => rpc('favoritar', {'p_id': widget.id}), on: r['favorito'] == true),
                        _acao('💬', 'Chat', () => Navigator.push(context, MaterialPageRoute(builder: (_) => Conversa(outro: widget.id, apelido: nome)))),
                        _acao('👉', 'Cutucar', () async {
                          try { final m = await sb.rpc('cutucar', params: {'p_para': widget.id}); if (mounted) aviso(context, m is String && m.isNotEmpty ? m : 'Cutucada enviada 👉'); }
                          catch (e) { if (mounted) aviso(context, e.toString().contains('Limite') ? 'Limite de 30 cutucadas por dia.' : 'Não foi possível cutucar agora.'); }
                        }),
                        _acao('📷', 'Fotolog', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaFotolog(id: widget.id)))),
                        _acao('✏️', 'Anotação', _anotar),
                        _acao('⋯', 'mais…', _mais),
                      ],
                    ),
                  ],
                ]),
              ),
            ),
          ]),
        ),
        if (meu) Padding(padding: const EdgeInsets.only(top: 14, bottom: 4), child: Column(children: [
          const Text('Email de cadastro:', style: TextStyle(color: suave)),
          Text(_emailMascarado(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaSeguranca())), child: const Text('para alterar seu email, clique aqui', style: TextStyle(color: suave, fontSize: 12.5, decoration: TextDecoration.underline))),
          const SizedBox(height: 4),
          const Text('SEU EMAIL É PRIVADO! APENAS VOCÊ PODE VER!', style: TextStyle(color: erro, fontSize: 10.5, fontWeight: FontWeight.w700)),
        ])),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 3.2,
          children: [
            _cont('✉️', '', 'Recados', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaRecados(perfil: meu ? null : widget.id)))),
            _cont('🤝', '${r['amigos'] ?? 0}', 'Amigos', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaAmigos(perfil: widget.id)))),
            _cont('👥', '${n['seguidores'] ?? 0}', 'Seguidores', meu ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaSeguidores())) : null),
            _cont('💬', '${r['depoimentos'] ?? 0}', 'Depoimentos', () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaDepoimentos(perfil: widget.id)))),
            _cont('➡️', '${n['seguindo'] ?? 0}', 'Seguindo', meu ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaSeguidores())) : null),
            _cont('📝', '${n['publicacoes'] ?? 0}', 'Publicações'),
          ],
        ),
        _titulo('Informações do perfil'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: Column(children: [
            if (p!['numero'] != null) Container(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6), decoration: BoxDecoration(color: const Color(0x26D6B26E), borderRadius: BorderRadius.circular(8)), child: Text('${(meu && pagante) || p!['pagante'] == true ? '👑  ' : ''}CL ${p!['numero']}', style: const TextStyle(color: ouro, fontSize: 20, fontWeight: FontWeight.w700))),
            if (criado != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Adesão: ${criado.day.toString().padLeft(2, '0')}/${criado.month.toString().padLeft(2, '0')}/${criado.year}', style: const TextStyle(color: suave, fontSize: 13))),
            if (n['padrinho_apelido'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: GestureDetector(onTap: () { if (n['padrinho'] != null) Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${n['padrinho']}'))); }, child: Text('Padrinho: ${n['padrinho_apelido']}', style: const TextStyle(color: ouro, fontSize: 13)))),
          ]),
        ),
        if ((p!['bio'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)), child: Column(children: [const Text('Proposta:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)), const SizedBox(height: 4), Text('${p!['bio']}', textAlign: TextAlign.center)])),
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
        Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: Text('FOTOLOG (${fotos.length} fotos)', textAlign: TextAlign.center, style: const TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: 15))),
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
    if (gpsPend) {
      await showModalBottomSheet<void>(
        context: context, backgroundColor: cartao,
        builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(14), child: Text('Pedido de amizade por GPS. Aceite só se a pessoa estiver aí com você, no mesmo local.', style: TextStyle(color: suave))),
          ListTile(title: const Text('📍 Aceitar por GPS (estamos juntos)'), onTap: () { Navigator.pop(c); _gps(false); }),
          ListTile(title: const Text('Recusar'), onTap: () { Navigator.pop(c); rpc('responder_amizade', {'p_id': widget.id, 'p_aceitar': false, 'p_real': false}); }),
        ])),
      );
      return;
    }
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
    final am0 = '${r['amizade'] ?? 'nenhuma'}';
    Widget op(String t, VoidCallback f, {Color? cor}) => InkWell(
          onTap: f,
          child: Container(
            width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 15),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: linha))),
            child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 16.5, color: cor ?? const Color(0xFF4A8FD8), fontWeight: FontWeight.w500)),
          ),
        );
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: cartao,
        insetPadding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 16), child: Text(nome, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          if (r['posso_depoimento'] == true) op('Escrever depoimento', () async {
            Navigator.pop(c);
            final t = await _pedirTexto(context, 'Depoimento para $nome', 'Conte como é a amizade de vocês');
            if (t == null || t.length < 5) return;
            try { final m = await sb.rpc('postar_depoimento', params: {'p_para': widget.id, 'p_texto': t}); if (mounted) aviso(context, '$m'); } catch (e) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
          }),
          if (am0 == 'nenhuma') op('Pedir amizade por GPS', () { Navigator.pop(c); _gps(true); }),
          op('Bloquear', () { Navigator.pop(c); bloquear(); }),
          op('Denunciar', () { Navigator.pop(c); denunciar(); }),
          op('Cancelar', () => Navigator.pop(c), cor: const Color(0xFF2F94D8)),
        ]),
      ),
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
