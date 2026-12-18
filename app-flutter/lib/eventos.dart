// Eventos nativos: agenda, minha agenda, anteriores, criados por mim; detalhe com "Eu vou", conversa e confirmados.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'lugares.dart' show TelaLugares;
import 'eventos_form.dart';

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
  final String abaInicial;
  const Eventos({super.key, this.abaInicial = 'proximos'});
  @override
  State<Eventos> createState() => _EventosState();
}

const _ufs = ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'];
const _mesesCurtos = ['JAN','FEV','MAR','ABR','MAI','JUN','JUL','AGO','SET','OUT','NOV','DEZ'];
const _diasLongos = ['domingo','segunda-feira','terça-feira','quarta-feira','quinta-feira','sexta-feira','sábado'];
const _diasCurtos = ['DOM','SEG','TER','QUA','QUI','SEX','SÁB'];

class _EventosState extends State<Eventos> {
  late String aba = widget.abaInicial;
  String uf = '';
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;
  String? erro;

  @override
  void initState() {
    super.initState();
    sb.from('perfis').select('uf').eq('id', sb.auth.currentUser!.id).maybeSingle().then((r) { if (mounted) { uf = '${r?['uf'] ?? ''}'; carregar(); } }, onError: (_) => carregar());
  }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = null; });
    try { itens = await _rows('lista_eventos', {'p_modo': aba, 'p_uf': (uf.isEmpty || aba == 'agenda' || aba == 'meus') ? null : uf}); }
    catch (_) { erro = 'Não foi possível carregar os eventos.'; }
    if (mounted) setState(() => carregando = false);
  }

  String _hora(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}h';
  bool _mesmoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  String _rotulo(DateTime d) {
    final h = DateTime.now();
    if (_mesmoDia(d, h)) return 'HOJE';
    if (_mesmoDia(d, h.add(const Duration(days: 1)))) return 'AMANHÃ';
    return _diasCurtos[d.weekday % 7];
  }

  String _quandoTxt(Map<String, dynamic> e) {
    final d = DateTime.tryParse('${e['inicio']}')?.toLocal();
    if (d == null) return '';
    if (e['tipo'] == 'viagem') {
      final v = DateTime.tryParse('${e['fim']}')?.toLocal();
      String f(DateTime x) => '${x.day.toString().padLeft(2, '0')}/${x.month.toString().padLeft(2, '0')}/${x.year}';
      return 'Ida ${f(d)}${v != null ? ' · volta ${f(v)}' : ''}';
    }
    final dia = _diasLongos[d.weekday % 7];
    return '${_mesmoDia(d, DateTime.now()) ? 'Hoje, $dia' : dia[0].toUpperCase() + dia.substring(1)}, a partir das ${_hora(d)}';
  }

  Widget _selo(String t, {Color cor = const Color(0xFF868E96), bool leve = false}) => Container(
        padding: EdgeInsets.symmetric(horizontal: leve ? 2 : 8, vertical: 3),
        decoration: BoxDecoration(color: leve ? null : cor, borderRadius: BorderRadius.circular(5)),
        child: Text(t, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: leve ? suave : Colors.white)),
      );

  Widget _card(Map<String, dynamic> e, {bool destaque = false}) {
    final capa = _capa(e['capa']);
    final d = DateTime.tryParse('${e['inicio']}')?.toLocal();
    final tipo = '${e['tipo']}';
    final ic = tipo == 'viagem' ? '✈️ ' : tipo == 'agenda' ? '📍 ' : '';
    final onde = [e['endereco'], (e['cidade'] != null && '${e['cidade']}'.isNotEmpty) ? '${e['cidade']}${e['uf'] != null ? ' - ${e['uf']}' : ''}' : null].where((x) => x != null && '$x'.isNotEmpty).join(' · ');
    final conf = (e['confirmados'] as num?)?.toInt() ?? 0, msg = (e['mensagens'] as num?)?.toInt() ?? 0;
    final futuro = (DateTime.tryParse('${e['fim'] ?? ''}')?.toLocal() ?? (d ?? DateTime.now()).add(const Duration(hours: 8))).isAfter(DateTime.now());
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaEvento(id: (e['id'] as num).toInt()))); carregar(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(color: destaque ? const Color(0xFF211B10) : cartao, border: destaque ? const Border(top: BorderSide(color: ouro, width: 3)) : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (destaque) const Padding(padding: EdgeInsets.fromLTRB(14, 10, 14, 0), child: Text('DESTAQUE DA SEMANA!', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: ouro))),
          if (capa != null) ConstrainedBox(constraints: const BoxConstraints(maxHeight: 220), child: SizedBox(width: double.infinity, child: reinv(Image.network(capa, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())))),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (d != null)
                SizedBox(width: 52, child: Column(children: [
                  Text(_rotulo(d), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: ouro)),
                  Text('${d.day}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  Text(_mesesCurtos[d.month - 1], style: const TextStyle(fontSize: 11, color: suave)),
                ])),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_quandoTxt(e), style: const TextStyle(color: ouro, fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('$ic${e['titulo']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                if (e['chamada'] != null && '${e['chamada']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${e['chamada']}', style: const TextStyle(color: suave, fontSize: 13))),
                if (e['local'] != null && '${e['local']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${e['local']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                if (onde.isNotEmpty) Text(onde, style: const TextStyle(color: suave, fontSize: 12.5)),
                const SizedBox(height: 8),
                Wrap(spacing: 5, runSpacing: 5, children: [
                  if (e['meu_status'] == 'confirmado') _selo('♥ Eu Vou', cor: const Color(0xFFC77700)),
                  if (e['meu_status'] == 'pendente') _selo('⏳ Pendente', cor: const Color(0xFFF08C00)),
                  if (e['lista'] == 'fechada') _selo('Lista Confiável', cor: const Color(0xFF2F9E44)),
                  if (e['lista'] == 'secreta') _selo('🔒 Secreto', cor: const Color(0xFF495057)),
                  _selo('$conf ${conf == 1 ? 'Confirmado' : 'Confirmados'}'),
                  _selo('💬 $msg ${msg == 1 ? 'Mensagem' : 'Mensagens'}', leve: true),
                ]),
                if (e['meu_status'] == null && futuro && tipo == 'evento' && e['lista'] != 'secreta')
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(shape: const StadiumBorder(), side: const BorderSide(color: ouro), foregroundColor: ouro, visualDensity: VisualDensity.compact),
                      onPressed: () async {
                        try {
                          final r = await sb.rpc('participar_evento', params: {'p_evento': (e['id'] as num).toInt()});
                          if (mounted) aviso(context, r == 'pendente' ? 'Pedido enviado! O organizador vai aprovar.' : 'Presença confirmada ✓ Está na sua agenda.');
                        } catch (_) { if (mounted) aviso(context, 'Não foi possível confirmar agora.'); }
                        carregar();
                      },
                      child: Text(e['lista'] == 'fechada' ? '♥ Pedir para ir' : '♥ Eu vou'),
                    ),
                  ),
              ])),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _atalho(String t, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 1), padding: const EdgeInsets.all(14), color: cartao, child: Text(t, style: const TextStyle(fontWeight: FontWeight.w500))),
      );

  @override
  Widget build(BuildContext context) {
    const abas = [('proximos', 'Próximos'), ('agenda', 'Agenda'), ('meus', 'Criados'), ('anteriores', 'Anteriores')];
    final titulo = aba == 'agenda' ? '📅 Minha Agenda' : aba == 'meus' ? '✏️ Criados por mim' : '📅 Agenda';
    final temDestaque = aba == 'proximos' && itens.isNotEmpty && itens.first['destaque'] == true;
    final resto = temDestaque ? itens.sublist(1) : itens;
    final vazio = aba == 'agenda' ? 'Sua agenda está vazia. Confirme presença em um evento.' : aba == 'meus' ? 'Você ainda não criou nenhum evento.' : aba == 'anteriores' ? 'Nenhum evento anterior.' : 'Nenhum evento marcado${uf.isNotEmpty ? ' neste estado' : ''}.';
    return RefreshIndicator(
      color: ouro,
      onRefresh: carregar,
      child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        _atalho('📅 Minha Agenda', () { aba = 'agenda'; carregar(); }),
        _atalho('➕ Criar evento, agenda ou viagem', () async { final id = await criarEvento(context); if (id != null) carregar(); }),
        _atalho('📍 Lugares para Avaliar', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaLugares()))),
        Container(
          margin: const EdgeInsets.only(top: 8, bottom: 1),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          color: cartao,
          child: Row(children: [
            Expanded(child: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            if (aba != 'agenda' && aba != 'meus')
              DropdownButton<String>(
                value: uf, underline: const SizedBox(), dropdownColor: cartao, style: const TextStyle(color: ouro, fontWeight: FontWeight.w600),
                items: [const DropdownMenuItem(value: '', child: Text('Todos os estados')), for (final u in _ufs) DropdownMenuItem(value: u, child: Text(u))],
                onChanged: (v) { uf = v ?? ''; carregar(); },
              ),
          ]),
        ),
        Container(
          color: cartao,
          child: Row(children: [
            for (final a in abas)
              Expanded(child: InkWell(
                onTap: () { aba = a.$1; carregar(); },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == a.$1 ? ouro : Colors.transparent, width: 2))),
                  child: Text(a.$2, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: aba == a.$1 ? ouro : suave)),
                ),
              )),
          ]),
        ),
        const SizedBox(height: 8),
        if (carregando) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: ouro)))
        else if (erro != null) Padding(padding: const EdgeInsets.all(30), child: Text(erro!, textAlign: TextAlign.center, style: const TextStyle(color: suave)))
        else ...[
          if (temDestaque) _card(itens.first, destaque: true),
          if (aba == 'proximos' && resto.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(14, 4, 14, 8), child: Text('Próximos eventos', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: ouro))),
          for (final e in resto) _card(e),
          if (itens.isEmpty) Container(margin: const EdgeInsets.symmetric(vertical: 10), padding: const EdgeInsets.all(18), color: cartao, child: Text(vazio, textAlign: TextAlign.center, style: const TextStyle(color: suave))),
        ],
        Container(
          margin: const EdgeInsets.fromLTRB(0, 10, 0, 0), padding: const EdgeInsets.all(14), color: cartao,
          child: const Text('ATENÇÃO! As informações dos eventos são de responsabilidade dos organizadores. Se tiver problema com algum evento, denuncie à administração com todos os detalhes.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 12.5, height: 1.5)),
        ),
      ]),
    );
  }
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
      appBar: AppBar(backgroundColor: cartao, title: Text(d?['titulo'] ?? 'Evento'), actions: [
        if (d != null && d['criador'] == eu) TextButton(onPressed: () async { final r = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => TelaFormEvento(tipo: '${d['tipo'] ?? 'evento'}', ev: d))); if (r != null) carregar(); }, child: const Text('✏️ Editar', style: TextStyle(color: ouro))),
      ]),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : d == null
              ? const Center(child: Text('Evento não encontrado ou sem acesso.', style: TextStyle(color: suave)))
              : Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.all(12), children: [
                      if (capa != null) ClipRRect(borderRadius: BorderRadius.circular(12), child: reinv(Image.network(capa, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()))),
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

/// Minha Agenda no estilo do CRS: eventos que eu cadastrei + os que marquei "Eu vou", em Próximos/Anteriores,
/// e o quadro "Presença em Eventos".
class TelaMinhaAgenda extends StatefulWidget {
  final String? id; // null = a minha
  const TelaMinhaAgenda({super.key, this.id});
  @override
  State<TelaMinhaAgenda> createState() => _TelaMinhaAgendaState();
}

class _TelaMinhaAgendaState extends State<TelaMinhaAgenda> {
  late final String alvo = widget.id ?? sb.auth.currentUser!.id;
  bool get meu => widget.id == null;
  String apelido = '';
  bool proximos = true;
  bool carregando = true;
  String? erro;
  List<Map<String, dynamic>> todos = [];
  Set<int> criados = {};
  int mostrar = 5;
  int? compareceu, faltou;

  @override
  void initState() { super.initState(); carregar(); }

  Future<List<Map<String, dynamic>>> _modo(String m) async {
    try { return await _rows('lista_eventos', {'p_modo': m, 'p_uf': null}); } catch (_) { return []; }
  }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = null; });
    try {
      final q = await sb.from('perfis_publicos').select('apelido').eq('id', alvo).maybeSingle();
      apelido = '${q?['apelido'] ?? ''}';
    } catch (_) {}
    try {
      final mapa = <int, Map<String, dynamic>>{};
      if (meu) {
        final ag = await _modo('agenda');
        final me = await _modo('meus');
        final an = await _modo('anteriores');
        criados = {for (final e in me) (e['id'] as num).toInt()};
        for (final e in [...ag, ...me, ...an.where((e) => e['meu_status'] != null)]) { mapa[(e['id'] as num).toInt()] = e; }
      } else {
        final r = await _rows('agenda_de', {'p_id': alvo});
        for (final e in r) { mapa[(e['id'] as num).toInt()] = e; }
      }
      todos = mapa.values.toList();
    } catch (_) { erro = 'Não foi possível carregar a agenda.'; }
    try {
      final r = await _rows('presenca_eventos', {'p_id': alvo});
      if (r.isNotEmpty) { compareceu = ((r.first['compareceu'] ?? 0) as num).toInt(); faltou = ((r.first['faltou'] ?? 0) as num).toInt(); }
    } catch (_) { compareceu = null; faltou = null; }
    if (mounted) setState(() => carregando = false);
  }

  DateTime _ini(Map<String, dynamic> e) => DateTime.tryParse('${e['inicio']}')?.toLocal() ?? DateTime.now();
  DateTime _fim(Map<String, dynamic> e) => DateTime.tryParse('${e['fim'] ?? ''}')?.toLocal() ?? _ini(e).add(const Duration(hours: 8));

  List<Map<String, dynamic>> get lista {
    final agora = DateTime.now();
    final l = todos.where((e) => proximos ? _fim(e).isAfter(agora) : !_fim(e).isAfter(agora)).toList();
    l.sort((a, b) => proximos ? _ini(a).compareTo(_ini(b)) : _ini(b).compareTo(_ini(a)));
    return l;
  }

  Widget _item(Map<String, dynamic> e) {
    final d = _ini(e);
    final conf = (e['confirmados'] as num?)?.toInt() ?? 0, msg = (e['mensagens'] as num?)?.toInt() ?? 0;
    final id = (e['id'] as num).toInt();
    final onde = [e['local'], e['endereco']].where((x) => x != null && '$x'.isNotEmpty).join(' - ');
    final ic = '${e['tipo']}' == 'viagem' ? '✈️ ' : '';
    String z(int n) => n.toString().padLeft(2, '0');
    final dia = _diasLongos[d.weekday % 7];
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaEvento(id: id))); carregar(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 50, child: Column(children: [
            Text(_diasCurtos[d.weekday % 7], style: const TextStyle(color: suave, fontSize: 12, letterSpacing: 1)),
            Text('${d.day}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w400)),
            Text(_mesesCurtos[d.month - 1], style: const TextStyle(color: suave, fontSize: 12, letterSpacing: 1)),
          ])),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$ic${'${e['titulo']}'.toUpperCase()}', style: const TextStyle(color: Color(0xFFC77700), fontSize: 18, fontWeight: FontWeight.w500)),
            Text('${dia[0].toUpperCase()}${dia.substring(1, dia.length > 6 ? dia.indexOf('-') > 0 ? dia.indexOf('-') : dia.length : dia.length)} ${z(d.day)}/${z(d.month)}', style: const TextStyle(color: suave, fontSize: 12)),
            if (onde.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(onde, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (e['meu_status'] == 'confirmado' || (meu && e['meu_status'] == null && criados.contains(id))) const Icon(Icons.favorite, color: Color(0xFFC77700), size: 18),
              if (e['meu_status'] == 'pendente') const Text('⏳', style: TextStyle(fontSize: 14)),
              Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: const Color(0xFF868E96), borderRadius: BorderRadius.circular(12)), child: Text('$conf ${conf == 1 ? 'Confirmado' : 'Confirmados'}', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600))),
              Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.chat_bubble_outline, size: 14, color: suave), const SizedBox(width: 4), Text('$msg ${msg == 1 ? 'Mensagem' : 'Mensagens'}', style: const TextStyle(color: suave, fontSize: 12))]),
              if (criados.contains(id)) const Text('✏️ Criado por mim', style: TextStyle(color: suave, fontSize: 11.5)),
            ]),
          ])),
        ]),
      ),
    );
  }

  Widget _presenca() {
    final c = compareceu, f = faltou;
    if (c == null || f == null) return const SizedBox();
    final tot = c + f;
    final pct = tot == 0 ? 0 : (c * 100 / tot).round();
    final cor = pct >= 80 ? const Color(0xFF2F9E44) : pct >= 50 ? const Color(0xFFF08C00) : const Color(0xFFC92A2A);
    return Container(
      margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.bar_chart, size: 18, color: suave), const SizedBox(width: 6), Expanded(child: Text('Presença de ${meu ? apelido : apelido} em Eventos:', style: const TextStyle(color: suave, fontSize: 13.5)))]),
        const SizedBox(height: 8),
        Container(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4), color: cor, child: Text('$pct%', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800))),
        const SizedBox(height: 10),
        Text('• Compareceu a $c ${c == 1 ? 'Evento' : 'Eventos'}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const Padding(padding: EdgeInsets.only(left: 8, bottom: 8), child: Text('é quando a pessoa atualiza o Radar no local durante o evento, ou quando faz check-in', style: TextStyle(color: suave, fontSize: 12))),
        Text('• Não Compareceu a $f ${f == 1 ? 'Evento' : 'Eventos'}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const Padding(padding: EdgeInsets.only(left: 8), child: Text('é quando o Radar identifica que a pessoa estava longe do local, durante o evento', style: TextStyle(color: suave, fontSize: 12))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = lista;
    Widget aba(String t, bool ativo, VoidCallback f) => Expanded(child: InkWell(
          onTap: f,
          child: Container(padding: const EdgeInsets.symmetric(vertical: 13), alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ativo ? ouro : Colors.transparent, width: 2.5))), child: Text(t, style: TextStyle(color: ativo ? texto : suave, fontWeight: ativo ? FontWeight.w700 : FontWeight.w500))),
        ));
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(meu ? 'MINHA AGENDA' : 'AGENDA', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
      body: RefreshIndicator(
        color: ouro, onRefresh: carregar,
        child: ListView(padding: const EdgeInsets.fromLTRB(10, 10, 10, 30), children: [
          if (meu) Padding(padding: const EdgeInsets.only(bottom: 10), child: FilledButton(
            onPressed: () async { final id = await criarEvento(context); if (id != null) carregar(); },
            child: const Text('Adicionar Nova Programação (clique aqui)'),
          )),
          Container(width: double.infinity, padding: const EdgeInsets.all(10), alignment: Alignment.center, decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)), child: Text('AGENDA DE ${apelido.toUpperCase()}', style: const TextStyle(color: suave, fontSize: 12.5))),
          Container(margin: const EdgeInsets.symmetric(vertical: 8), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)), child: Row(children: [
            aba('Anteriores', !proximos, () => setState(() { proximos = false; mostrar = 5; })),
            aba('Próximos', proximos, () => setState(() { proximos = true; mostrar = 5; })),
          ])),
          if (carregando) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: ouro)))
          else if (erro != null) Padding(padding: const EdgeInsets.all(30), child: Text(erro!, textAlign: TextAlign.center, style: const TextStyle(color: suave)))
          else ...[
            if (l.isEmpty) Padding(padding: const EdgeInsets.all(26), child: Text(proximos ? (meu ? 'Sua agenda está vazia. Confirme presença em um evento ou adicione uma programação.' : 'Nenhuma programação por enquanto.') : 'Nenhum evento anterior.', textAlign: TextAlign.center, style: const TextStyle(color: suave))),
            for (final e in l.take(mostrar)) _item(e),
            if (l.length > mostrar) InkWell(
              onTap: () => setState(() => mostrar += 10),
              child: Container(width: double.infinity, padding: const EdgeInsets.all(14), alignment: Alignment.center, decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)), child: const Text('mostrar mais agendamentos...', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
            ),
            _presenca(),
          ],
        ]),
      ),
    );
  }
}
