// Eventos nativos: agenda, minha agenda, anteriores, criados por mim; detalhe com "Eu vou", conversa e confirmados.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'package:geolocator/geolocator.dart';
import 'eventos_form.dart';
import 'social.dart' show PerfilMembro;
import 'radar.dart' show TelaLugar;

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
  String uf = '', meuUf = '';
  List<Map<String, dynamic>> itens = [];
  final Map<String, dynamic> dist = {};
  final rolagem = ScrollController();
  bool carregando = true, mostrarTopo = false;
  int? destaqueId;
  static const _minDestaque = 3;
  int limite = 10;
  String? erro;

  @override
  void initState() {
    super.initState();
    rolagem.addListener(() {
      final v = rolagem.hasClients && rolagem.offset > 380;
      if (v != mostrarTopo && mounted) setState(() => mostrarTopo = v);
    });
    sb.from('perfis').select('uf').eq('id', sb.auth.currentUser!.id).maybeSingle().then((r) { if (mounted) { meuUf = '${r?['uf'] ?? ''}'; uf = meuUf; carregar(); } }, onError: (_) => carregar());
  }

  @override
  void dispose() { rolagem.dispose(); super.dispose(); }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = null; limite = 10; });
    try { itens = await _rows('lista_eventos', {'p_modo': aba, 'p_uf': (uf.isEmpty || aba == 'agenda' || aba == 'meus') ? null : uf}); }
    catch (_) { erro = 'Não foi possível carregar os eventos.'; }
    if (aba == 'proximos') _ordenar();
    if (mounted) setState(() => carregando = false);
    _carregarDist();
  }

  /// Regras da lista: agrupa por dia e ordena pelos confirmados; destaque automático em 3 janelas (24 h, 72 h, 120 h).
  void _ordenar() {
    final agora = DateTime.now();
    DateTime ini(Map<String, dynamic> e) => DateTime.tryParse('${e['inicio']}')?.toLocal() ?? agora;
    int conf(Map<String, dynamic> e) => (e['confirmados'] as num?)?.toInt() ?? 0;
    int idDe(Map<String, dynamic> e) => (e['id'] as num?)?.toInt() ?? 0;
    destaqueId = null;
    for (final h in const [24, 72, 120]) {
      final lim = agora.add(Duration(hours: h));
      final cand = itens.where((e) => '${e['tipo']}' == 'evento' && e['lista'] != 'secreta' && ini(e).isAfter(agora.subtract(const Duration(hours: 2))) && ini(e).isBefore(lim) && conf(e) >= _minDestaque).toList();
      if (cand.isNotEmpty) {
        cand.sort((a, b) { final c = conf(b).compareTo(conf(a)); return c != 0 ? c : idDe(a).compareTo(idDe(b)); });
        destaqueId = idDe(cand.first);
        break;
      }
    }
    itens.sort((a, b) {
      final da = ini(a), db = ini(b);
      final dia = DateTime(da.year, da.month, da.day).compareTo(DateTime(db.year, db.month, db.day));
      if (dia != 0) return dia;
      final c = conf(b).compareTo(conf(a));
      return c != 0 ? c : idDe(a).compareTo(idDe(b));
    });
  }

  /// Distância até o lugar de cada evento (só se o GPS já estiver liberado; nunca pede permissão aqui).
  Future<void> _carregarDist() async {
    try {
      if (itens.isEmpty) return;
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever || perm == LocationPermission.unableToDetermine) return;
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final p = await Geolocator.getLastKnownPosition() ?? await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 6)));
      final ids = [for (final e in itens) e['id']];
      final ev = await sb.from('eventos').select('id, lugar').inFilter('id', ids);
      final lug = await sb.rpc('radar_lugares', params: {'p_lat': p.latitude, 'p_lng': p.longitude, 'p_modo': 'proximos', 'p_cidade': null, 'p_busca': null});
      final porLugar = {for (final l in (lug as List)) '${(l as Map)['id']}': l['distancia_km']};
      for (final r in (ev as List)) {
        final d = porLugar['${(r as Map)['lugar']}'];
        if (r['lugar'] != null && d != null) dist['${r['id']}'] = d;
      }
      if (mounted) setState(() {});
    } catch (_) {}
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
    return '${dia[0].toUpperCase()}${dia.substring(1)}, a partir das ${_hora(d)}';
  }

  Widget _selo(String t, Color cor) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
      );

  Widget _card(Map<String, dynamic> e, {bool destaque = false}) {
    final capa = _capa(e['capa']);
    final d = DateTime.tryParse('${e['inicio']}')?.toLocal();
    final tipo = '${e['tipo']}';
    final ic = tipo == 'viagem' ? '✈️ ' : tipo == 'agenda' ? '📍 ' : '';
    final cidadeUf = [if (e['cidade'] != null && '${e['cidade']}'.isNotEmpty) '${e['cidade']}', if (e['uf'] != null && '${e['uf']}'.isNotEmpty) '${e['uf']}'].join(' - ');
    final onde = [e['endereco'], cidadeUf, 'Brasil'].where((x) => x != null && '$x'.isNotEmpty).join(' - ');
    final conf = (e['confirmados'] as num?)?.toInt() ?? 0, msg = (e['mensagens'] as num?)?.toInt() ?? 0;
    final hoje = d != null && _mesmoDia(d, DateTime.now());
    final km = dist['${e['id']}'];
    final vou = e['meu_status'] == 'confirmado';
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaEvento(id: (e['id'] as num).toInt()))); carregar(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: destaque ? ouro : linha, width: destaque ? 1.5 : 1)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (capa != null) ClipRRect(borderRadius: BorderRadius.circular(6), child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 130), child: SizedBox(width: double.infinity, child: reinv(Image.network(capa, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()))))),
          if (destaque) const Padding(padding: EdgeInsets.only(top: 8), child: Text('DESTAQUE DO DIA!', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (d != null)
                SizedBox(width: 52, child: Column(children: [
                  Text(_rotulo(d), style: const TextStyle(fontSize: 11.5, color: suave)),
                  Text('${d.day}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w500)),
                  Text(_mesesCurtos[d.month - 1], style: const TextStyle(fontSize: 12, color: suave)),
                ])),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_quandoTxt(e), style: const TextStyle(color: suave, fontSize: 13)),
                const SizedBox(height: 2),
                Text('$ic${'${e['titulo']}'.toUpperCase()}', style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w500, color: Color(0xFFD9822B))),
                if (e['chamada'] != null && '${e['chamada']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${e['chamada']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 12.5))),
                if (e['local'] != null && '${e['local']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
                  Text('${e['local']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  if (km is num) Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.place_outlined, size: 15, color: suave), Text('${km < 10 ? km.toStringAsFixed(1).replaceAll('.', ',') : km.round()} km de distância', style: const TextStyle(color: Color(0xFF51B36A), fontSize: 12.5))]),
                ])),
                if (onde.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(onde, style: const TextStyle(color: suave, fontSize: 12.5))),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (vou) const Icon(Icons.favorite, color: Color(0xFFD9822B), size: 20),
                  if (e['meu_status'] == 'pendente') _selo('⏳ Pendente', const Color(0xFFF08C00)),
                  if (e['lista'] == 'fechada') _selo('Lista Confiável', const Color(0xFF2F9E44)),
                  if (e['lista'] == 'secreta') _selo('🔒 Secreto', const Color(0xFF495057)),
                  _selo('$conf ${conf == 1 ? 'Confirmado' : 'Confirmados'}', hoje ? const Color(0xFFD9822B) : const Color(0xFF7A7A7A)),
                  Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.chat_bubble_outline, size: 15, color: suave), const SizedBox(width: 4), Text('$msg ${msg == 1 ? 'Mensagem' : 'Mensagens'}', style: const TextStyle(color: suave, fontSize: 13))]),
                ]),
              ])),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _caixa(Widget f) => Container(width: double.infinity, margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)), child: f);

  @override
  Widget build(BuildContext context) {
    final base = itens;
    final dest = destaqueId == null ? null : itens.where((e) => (e['id'] as num?)?.toInt() == destaqueId).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    final temDestaque = dest != null;
    final resto = temDestaque ? [for (final e in base) if ((e['id'] as num?)?.toInt() != destaqueId) e] : base;
    final visiveis = resto.length > limite ? resto.sublist(0, limite) : resto;
    final rotuloUf = uf.isEmpty ? 'todos os estados' : uf == meuUf ? 'próximos de mim' : uf;
    final vazio = 'Nenhum evento marcado${uf.isNotEmpty ? ' neste estado' : ''}.';
    return Stack(children: [
      RefreshIndicator(
        color: ouro,
        onRefresh: carregar,
        child: ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(10, 8, 10, 30), children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
            child: Row(children: [
              const Icon(Icons.calendar_month_outlined, color: suave),
              const SizedBox(width: 10),
              Expanded(child: const Text('Agenda', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
              DropdownButton<String>(
                value: uf, underline: const SizedBox(), dropdownColor: cartao, style: const TextStyle(color: suave, fontWeight: FontWeight.w600),
                items: [DropdownMenuItem(value: '', child: const Text('todos os estados')), if (meuUf.isNotEmpty) DropdownMenuItem(value: meuUf, child: const Text('próximos de mim')), for (final u in _ufs) if (u != meuUf) DropdownMenuItem(value: u, child: Text(u))],
                onChanged: (v) { uf = v ?? ''; carregar(); },
              ),
            ]),
          ),
          const SizedBox(height: 10),
          if (carregando) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: ouro)))
          else if (erro != null) Padding(padding: const EdgeInsets.all(30), child: Text(erro!, textAlign: TextAlign.center, style: const TextStyle(color: suave)))
          else ...[
            if (dest != null) _card(dest, destaque: true),
            for (final e in visiveis) _card(e),
            if (base.isEmpty) _caixa(Text(vazio, textAlign: TextAlign.center, style: const TextStyle(color: suave))),
            if (resto.length > limite) InkWell(onTap: () => setState(() => limite += 10), child: Container(margin: const EdgeInsets.only(top: 2), padding: const EdgeInsets.all(14), alignment: Alignment.center, decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)), child: const Text('mostrar mais eventos...', style: TextStyle(fontWeight: FontWeight.w600)))),
          ],
          _caixa(const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, size: 20, color: suave),
            SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ATENÇÃO!', style: TextStyle(fontWeight: FontWeight.w800)),
              SizedBox(height: 4),
              Text('As informações sobre os eventos divulgados nessa página são de responsabilidade dos organizadores. Caso tenha problemas com algum evento divulgado aqui, denuncie para que possamos investigar o ocorrido. Para fazer uma denúncia, entre em contato com a Administração e forneça todas as informações pertinentes para apuração dos fatos.', style: TextStyle(color: suave, fontSize: 12.5, height: 1.4)),
            ])),
          ])),
          InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaRegrasEventos())), child: _caixa(const Text('Destaques de Eventos (clique aqui)', style: TextStyle(fontWeight: FontWeight.w700)))),
          InkWell(onTap: () async { final id = await criarEvento(context); if (id != null) carregar(); }, child: _caixa(const Text('Criar Evento (clique aqui)', style: TextStyle(fontWeight: FontWeight.w700)))),
        ]),
      ),
      if (mostrarTopo) Positioned(top: 0, left: 0, right: 0, child: Material(color: cartao, elevation: 4, child: InkWell(
        onTap: () => rolagem.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Row(children: [
          const Icon(Icons.calendar_month, color: Color(0xFFE5484D), size: 28),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('EVENTOS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            Text(rotuloUf, style: const TextStyle(color: suave, fontSize: 11.5)),
          ])),
          const Text('TOPO', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 12)),
          const Icon(Icons.keyboard_arrow_up, color: ouro),
        ])),
      ))),
    ]);
  }
}

/// "Ferramenta de Eventos": como a lista é ordenada e como o destaque é escolhido (regras da Comunidade).
class TelaRegrasEventos extends StatelessWidget {
  const TelaRegrasEventos({super.key});

  Widget _tit(String t) => Padding(padding: const EdgeInsets.only(top: 22, bottom: 4), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)));
  Widget _sub(String t) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 2), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)));
  Widget _p(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: const TextStyle(color: suave, fontSize: 14, height: 1.4)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('FERRAMENTA DE EVENTOS')),
        body: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 24), children: [
          _tit('ORDENAÇÃO GERAL DA LISTA'),
          _p('Existem duas formas de listar eventos:\n- próximos de mim (o seu estado)\n- todos os estados ou um estado específico'),
          _sub('Próximos de mim:'),
          _p('Traz os eventos do estado em que você mora, agrupados por dia, e dentro de cada dia ordena pela quantidade de confirmações.'),
          _sub('Todos os estados / estado específico:'),
          _p('Traz os eventos de todos os estados (ou só do estado escolhido na lista), agrupados por dia e ordenados pela quantidade de confirmações.'),
          const Divider(color: linha, height: 32),
          _tit('DESTAQUES'),
          _p('Os destaques são escolhidos em 3 níveis, sempre considerando o filtro que você está vendo (próximos de mim, todos os estados ou um estado).'),
          _sub('1) DESTAQUE DO DIA:'),
          _p('o sistema verifica se há algum evento nas próximas 24 horas com pelo menos 3 confirmações (o mínimo para destacar um evento). Se houver mais de um, destaca o que tem mais perfis confirmados. Em caso de empate, vence o evento criado primeiro. Se nenhum atender, passa para o próximo nível.'),
          _sub('2) DESTAQUE DA SEMANA (3 dias):'),
          _p('a mesma regra, olhando as próximas 72 horas. Se nenhum atender, passa para o próximo nível.'),
          _sub('3) DESTAQUE DA SEMANA (5 dias):'),
          _p('a mesma regra, olhando as próximas 120 horas. Se nenhum atender, nenhum destaque é exibido.'),
          _sub('Resumo:'),
          _p('o sistema procura um destaque nas próximas 24 horas; se não achar, nos próximos 3 dias; se não achar, nos próximos 5 dias. Se ainda assim não houver, a lista fica sem destaque.'),
          const Divider(color: linha, height: 32),
          _tit('DÚVIDA RECORRENTE'),
          _p('Como os destaques são escolhidos por intervalo de horas (e não de dias), eles podem variar conforme a hora em que você olha a lista e a hora em que o evento começa.'),
          _p('Exemplo: o evento A começa daqui a 3 dias, às 20h, e tem 5 confirmados; o evento B é no mesmo dia, às 22h, e tem 8 confirmados. Entre 20h01 e 21h59, o evento A já está a menos de 72 horas e aparece como destaque, enquanto o B ainda está um pouco além das 72 horas. A partir das 22h01, os dois estão dentro da janela, e o destaque passa a ser o B, que tem mais confirmados.'),
          const Divider(color: linha, height: 32),
          _tit('CONFIRMADOS x CONVERSA DO EVENTO'),
          _p('O número de perfis confirmados é o que aparece na lista e na página do evento, e é o único número usado para ordenar a lista e escolher os destaques. As mensagens da conversa do evento não entram em nenhuma ordenação ou estatística.'),
          const SizedBox(height: 12),
          const Text('FIM DAS REGRAS DE EXIBIÇÃO DE EVENTOS', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => Navigator.pop(context), style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 46)), child: const Text('OK')),
        ]),
      );
}

class TelaEvento extends StatefulWidget {
  final int id;
  const TelaEvento({super.key, required this.id});
  @override
  State<TelaEvento> createState() => _TelaEventoState();
}

class _TelaEventoState extends State<TelaEvento> {
  Map<String, dynamic>? e, lugar;
  List<Map<String, dynamic>> conf = [], pend = [];
  bool carregando = true, mostrarTopo = false, soPendentes = false;
  final ctrl = ScrollController();
  final eu = sb.auth.currentUser!.id;
  static const _dias = ['segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado', 'domingo'];
  static const _meses = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

  @override
  void initState() {
    super.initState();
    ctrl.addListener(() { final v = ctrl.hasClients && ctrl.offset > 330; if (v != mostrarTopo) setState(() => mostrarTopo = v); });
    carregar();
  }

  @override
  void dispose() { ctrl.dispose(); super.dispose(); }

  Future<List<Map<String, dynamic>>> _gente(String status) async {
    var l = <Map<String, dynamic>>[];
    try { l = await _rows('participantes_evento', {'p_evento': widget.id, 'p_status': status}); } catch (_) { return l; }
    if (l.isEmpty) return l;
    try {
      final ids = [for (final p in l) '${p['membro'] ?? p['id'] ?? p['perfil'] ?? ''}'].where((x) => x.isNotEmpty).toList();
      final nomes = [for (final p in l) '${p['apelido']}'];
      final q = sb.from('perfis_publicos').select('id, apelido, tipo, sexo_1, sexo_2, cidade, uf, foto_perfil, ultimo_acesso');
      final r = await (ids.length == l.length ? q.inFilter('id', ids) : q.inFilter('apelido', nomes));
      final por = {for (final x in (r as List)) ids.length == l.length ? '${x['id']}' : '${x['apelido']}': Map<String, dynamic>.from(x as Map)};
      for (var k = 0; k < l.length; k++) {
        final extra = por[ids.length == l.length ? ids[k] : '${l[k]['apelido']}'];
        if (extra != null) l[k] = {...l[k], ...extra};
      }
    } catch (_) {}
    return l;
  }

  Future<void> carregar() async {
    try {
      final r = await _rows('evento_detalhe', {'p_evento': widget.id});
      e = r.isNotEmpty ? r.first : null;
      if (e != null) {
        conf = await _gente('confirmado');
        pend = await _gente('pendente');
        try {
          var lid = e!['lugar'];
          if (lid == null) { final q = await sb.from('eventos').select('lugar').eq('id', widget.id).maybeSingle(); lid = q?['lugar']; }
          if (lid != null) { final q = await sb.from('lugares').select('id, nome, foto, endereco, cidade, uf').eq('id', lid).maybeSingle(); if (q != null) lugar = Map<String, dynamic>.from(q); }
        } catch (_) {}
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

  String _quandoLongo(DateTime d) {
    final h = DateTime.now();
    final hoje = d.year == h.year && d.month == h.month && d.day == h.day;
    final dia = _dias[d.weekday - 1];
    String z(int n) => n.toString().padLeft(2, '0');
    return '${hoje ? 'HOJE, $dia' : '${dia[0].toUpperCase()}${dia.substring(1)}'}, ${d.day} de ${_meses[d.month - 1]}, a partir das ${z(d.hour)}:${z(d.minute)}h';
  }

  Widget _glifos(Map<String, dynamic> p) {
    final tipo = '${p['tipo'] ?? ''}';
    final s1 = p['sexo_1'] ?? (tipo == 'solteira' ? 'F' : (tipo == 'casal' || tipo == 'solteiro') ? 'M' : null);
    final s2 = tipo == 'casal' ? (p['sexo_2'] ?? 'F') : null;
    Widget g(dynamic x) => Text(x == 'M' ? '♂' : '♀', style: TextStyle(color: x == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w800, fontSize: 16));
    return Row(mainAxisSize: MainAxisSize.min, children: [if (s1 != null) g(s1), if (s2 != null) g(s2)]);
  }

  Widget _pessoa(Map<String, dynamic> p, {required bool confirmado}) {
    final id = '${p['membro'] ?? p['id'] ?? p['perfil'] ?? ''}';
    final ult = DateTime.tryParse('${p['ultimo_acesso']}')?.toLocal();
    final online = ult != null && DateTime.now().difference(ult).inMinutes < 15;
    final uf = '${p['uf'] ?? ''}';
    return InkWell(
      onTap: id.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: id))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Row(children: [
          Stack(children: [
            Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}', tam: 46, emoji: p['tipo'] == 'casal' ? '💑' : p['tipo'] == 'solteira' ? '👩' : '👨'),
            if (online) Positioned(left: 0, bottom: 0, child: Container(width: 11, height: 11, decoration: BoxDecoration(color: const Color(0xFF2ECC71), shape: BoxShape.circle, border: Border.all(color: cartao, width: 2)))),
          ]),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [_glifos(p), const SizedBox(width: 5), Flexible(child: Text('${p['apelido']}${uf.isNotEmpty ? ' . $uf' : ''}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)))]),
            if ('${p['cidade'] ?? ''}'.isNotEmpty) Text('${p['cidade']}', style: const TextStyle(color: suave, fontSize: 13)),
          ])),
          if (confirmado) const Icon(Icons.check_circle, color: Color(0xFF2E9E5B), size: 24),
        ]),
      ),
    );
  }

  Widget _card(Widget f, {EdgeInsets? pad, VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity, margin: const EdgeInsets.only(top: 10), padding: pad ?? const EdgeInsets.all(12),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
          child: f,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = e;
    final capa = _capa(d?['capa']);
    final ini = d == null ? null : DateTime.tryParse('${d['inicio']}')?.toLocal();
    final bloqueado = passado || d?['lista'] == 'secreta' && d?['meu_status'] == null || d?['criador'] == eu;
    final vou = d?['meu_status'] == 'confirmado';
    final lugarFoto = _capa(lugar?['foto']);
    final cidadeUf = d == null ? '' : [if ('${d['cidade'] ?? ''}'.isNotEmpty) '${d['cidade']}', if ('${d['uf'] ?? ''}'.isNotEmpty) '${d['uf']}'].join(' - ');
    final lista = soPendentes ? pend : conf;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('📅 EVENTO', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5)), actions: [
        if (d != null && d['criador'] == eu) TextButton(onPressed: () async { final r = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => TelaFormEvento(tipo: '${d['tipo'] ?? 'evento'}', ev: d))); if (r != null) carregar(); }, child: const Text('✏️ Editar', style: TextStyle(color: ouro))),
      ]),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : d == null
              ? const Center(child: Text('Evento não encontrado ou sem acesso.', style: TextStyle(color: suave)))
              : Stack(children: [
                  ListView(controller: ctrl, padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: [
                    if (capa != null) ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(height: 92, width: double.infinity, child: reinv(Image.network(capa, fit: BoxFit.cover, alignment: Alignment.topCenter, errorBuilder: (_, __, ___) => const SizedBox())))),
                    _card(Row(children: [
                      if (ini != null) Padding(padding: const EdgeInsets.only(right: 12), child: Column(children: [Text('${ini.day}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w500)), Text(_mesesCurtos[ini.month - 1], style: const TextStyle(fontSize: 12, color: suave))])),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${d['titulo']}', style: const TextStyle(fontSize: 21, color: Color(0xFFD98A1F))),
                        if ('${d['chamada'] ?? ''}'.isNotEmpty) Text('${d['chamada']}', style: const TextStyle(color: suave, fontSize: 13)),
                      ])),
                    ])),
                    if (ini != null) _card(Text(_quandoLongo(ini), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
                    if ('${d['local'] ?? ''}'.isNotEmpty)
                      _card(
                        Row(children: [
                          if (lugarFoto != null) Padding(padding: const EdgeInsets.only(right: 12), child: ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox(width: 74, height: 62, child: reinv(Image.network(lugarFoto, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2)))))),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${d['local']}', style: const TextStyle(fontSize: 18)),
                            Text([d['endereco'], cidadeUf].where((x) => x != null && '$x'.isNotEmpty).join(', '), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 13)),
                          ])),
                        ]),
                        pad: const EdgeInsets.all(8),
                        onTap: lugar == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: '${lugar!['id']}'))),
                      ),
                    if ('${d['descricao'] ?? ''}'.trim().isNotEmpty) _card(SelectableText('${d['descricao']}', style: const TextStyle(height: 1.4, fontSize: 15))),
                    if (capa != null) Padding(padding: const EdgeInsets.only(top: 10), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: reinv(Image.network(capa, fit: BoxFit.fitWidth, errorBuilder: (_, __, ___) => const SizedBox())))),
                    if ('${d['criador_apelido'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Organizador: ${d['criador_apelido']}${'${d['criador_uf'] ?? ''}'.isNotEmpty ? ' . ${d['criador_uf']}' : ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaChatEvento(id: widget.id, titulo: '${d['titulo']}', capa: d['capa'] as String?, encerrado: passado))).then((_) => carregar()), style: FilledButton.styleFrom(minimumSize: const Size(0, 48)), icon: const Icon(Icons.chat_bubble_outline, size: 18), label: const Text('CHAT DO EVENTO', style: TextStyle(fontSize: 13)))),
                      const SizedBox(width: 10),
                      Expanded(child: FilledButton.icon(
                        onPressed: bloqueado ? null : participar,
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 48), backgroundColor: vou ? const Color(0xFF2E9E5B) : null),
                        icon: Icon(vou ? Icons.check : d['meu_status'] == 'pendente' ? Icons.hourglass_top : Icons.check, size: 18),
                        label: Text(passado ? 'JÁ ACONTECEU' : vou ? 'EU VOU! ✓' : d['meu_status'] == 'pendente' ? 'PEDIDO ENVIADO' : d['lista'] == 'secreta' ? 'LISTA SECRETA' : d['lista'] == 'fechada' ? 'PEDIR PARA ENTRAR' : 'EU VOU!', style: const TextStyle(fontSize: 13)),
                      )),
                    ]),
                    if (vou && !passado && d['criador'] != eu) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Toque em "EU VOU! ✓" para sair da lista.', textAlign: TextAlign.center, style: const TextStyle(color: suave, fontSize: 11.5))),
                    const SizedBox(height: 14),
                    Row(children: [
                      for (final t in [[false, 'Confirmados (${d['confirmados'] ?? conf.length})'], [true, 'Pendentes (${pend.length})']])
                        Expanded(child: InkWell(
                          onTap: () => setState(() => soPendentes = t[0] as bool),
                          child: Container(height: 42, alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: soPendentes == t[0] ? ouro : linha, width: soPendentes == t[0] ? 3 : 1))), child: Text('${t[1]}', style: TextStyle(fontSize: 15, color: soPendentes == t[0] ? texto : suave, fontWeight: soPendentes == t[0] ? FontWeight.w700 : FontWeight.w500))),
                        )),
                    ]),
                    if (d['lista'] == 'fechada') Container(width: double.infinity, margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.symmetric(vertical: 7), color: const Color(0xFF2F9E44), child: const Text('Essa Lista é Muito Confiável', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5))),
                    const SizedBox(height: 10),
                    for (final p in lista) _pessoa(p, confirmado: !soPendentes),
                    Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(soPendentes ? 'não há mais pendentes...' : 'não há mais confirmados...', textAlign: TextAlign.center, style: const TextStyle(color: suave))),
                    _card(const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.info, size: 18, color: suave), SizedBox(width: 8), Expanded(child: Text('A comunidade não é responsável pelo conteúdo deste anúncio nem pela qualidade do evento divulgado neste espaço.', style: TextStyle(color: suave, fontSize: 12.5)))])),
                  ]),
                  if (mostrarTopo)
                    Positioned(left: 8, right: 8, top: 6, child: Material(
                      color: const Color(0xFF2B7A99), borderRadius: BorderRadius.circular(10), elevation: 4,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => ctrl.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: Row(children: [
                          const Text('📅', style: TextStyle(fontSize: 22)), const SizedBox(width: 10),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${d['titulo']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)), if (cidadeUf.isNotEmpty) Text(cidadeUf, style: const TextStyle(color: Colors.white70, fontSize: 11))])),
                          const Text('TOPO ⌃', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                        ])),
                      ),
                    )),
                ]),
    );
  }
}

/// Chat do evento = grupo do evento. Quem confirma "Eu vou" entra no grupo e aparece a mensagem automática
/// ("Nós vamos!" / "Eu vou!"). Quem não confirmou pode entrar e sair livremente. Acabou o evento, o grupo é apagado.
class TelaChatEvento extends StatefulWidget {
  final int id;
  final String titulo;
  final String? capa;
  final bool encerrado;
  const TelaChatEvento({super.key, required this.id, required this.titulo, this.capa, this.encerrado = false});
  @override
  State<TelaChatEvento> createState() => _TelaChatEventoState();
}

class _TelaChatEventoState extends State<TelaChatEvento> {
  List<Map<String, dynamic>> msgs = [];
  bool carregando = true, enviando = false, membro = true, novoFormato = true;
  int membros = 0;
  final txt = TextEditingController();
  final ctrl = ScrollController();
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() { super.initState(); carregar(); }

  @override
  void dispose() { txt.dispose(); ctrl.dispose(); super.dispose(); }

  Future<void> carregar({bool descer = true}) async {
    try {
      msgs = await _rows('evento_chat', {'p_evento': widget.id});
      novoFormato = true;
      try {
        final r = await _rows('evento_chat_info', {'p_evento': widget.id});
        if (r.isNotEmpty) { membros = (r.first['membros'] as num?)?.toInt() ?? 0; membro = r.first['sou_membro'] == true; }
      } catch (_) {}
    } catch (_) {
      // Ainda sem o SQL novo: usa a conversa simples de antes.
      novoFormato = false; membro = true;
      try { msgs = (await _rows('mensagens_evento', {'p_evento': widget.id})).reversed.toList(); } catch (_) {}
    }
    if (mounted) setState(() => carregando = false);
    if (descer) WidgetsBinding.instance.addPostFrameCallback((_) { if (ctrl.hasClients) ctrl.jumpTo(ctrl.position.maxScrollExtent); });
  }

  Future<void> enviar() async {
    final s = txt.text.trim();
    if (s.isEmpty) return;
    setState(() => enviando = true);
    try {
      if (novoFormato) { await sb.rpc('evento_chat_enviar', params: {'p_evento': widget.id, 'p_texto': s}); }
      else { await sb.from('evento_msgs').insert({'evento': widget.id, 'autor': eu, 'texto': s}); }
      txt.clear();
      await carregar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
    if (mounted) setState(() => enviando = false);
  }

  Future<void> bloquear(String autor, String nome) async {
    final ok = await confirmarBloqueio(context, nome);
    if (ok != true) return;
    try { await sb.from('bloqueios').insert({'quem': eu, 'bloqueado': autor}); if (mounted) { aviso(context, 'Perfil bloqueado.'); carregar(descer: false); } } catch (_) { if (mounted) aviso(context, 'Não foi possível bloquear.'); }
  }

  String _hora(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    String z(int n) => n.toString().padLeft(2, '0');
    final h = DateTime.now();
    final hm = '${d.hour}:${z(d.minute)}h';
    if (d.year == h.year && d.month == h.month && d.day == h.day) return hm;
    final ontem = h.subtract(const Duration(days: 1));
    if (d.year == ontem.year && d.month == ontem.month && d.day == ontem.day) return 'ontem às $hm';
    const m = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];
    return '${z(d.day)} ${m[d.month - 1]} às $hm';
  }

  Widget _glifos(Map<String, dynamic> p) {
    final tipo = '${p['tipo'] ?? ''}';
    final s1 = p['sexo_1'] ?? (tipo == 'solteira' ? 'F' : (tipo == 'casal' || tipo == 'solteiro') ? 'M' : null);
    final s2 = tipo == 'casal' ? (p['sexo_2'] ?? 'F') : null;
    Widget g(dynamic x) => Text(x == 'M' ? '♂' : '♀', style: TextStyle(color: x == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w800, fontSize: 15));
    return Row(mainAxisSize: MainAxisSize.min, children: [if (s1 != null) g(s1), if (s2 != null) g(s2)]);
  }

  Widget _msg(Map<String, dynamic> m) {
    final uf = '${m['uf'] ?? ''}', cidade = '${m['cidade'] ?? ''}';
    final id = '${m['autor'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, right: 60),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(onTap: id.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: id))), child: Avatar(caminho: m['foto_perfil'] as String?, apelido: '${m['apelido']}', tam: 40, emoji: m['tipo'] == 'casal' ? '💑' : m['tipo'] == 'solteira' ? '👩' : '👨')),
        const SizedBox(width: 10),
        Flexible(child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              _glifos(m), const SizedBox(width: 4),
              Flexible(child: Text('${m['apelido']}${uf.isNotEmpty ? ' . $uf' : ''}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              if (id.isNotEmpty && id != eu) SizedBox(width: 24, height: 24, child: PopupMenuButton<String>(padding: EdgeInsets.zero, icon: const Icon(Icons.more_vert, size: 16, color: suave), onSelected: (_) => bloquear(id, '${m['apelido']}'), itemBuilder: (_) => const [PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))])),
            ]),
            if (cidade.isNotEmpty) Text('📍 $cidade${uf.isNotEmpty ? ' . $uf' : ''}', style: const TextStyle(color: suave, fontSize: 12)),
            const SizedBox(height: 3),
            Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
              Text('${m['texto']}', style: const TextStyle(fontSize: 17)),
              Text(_hora(m['criado_em']), style: const TextStyle(color: suave, fontSize: 11)),
            ]),
          ]),
        )),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final capa = _capa(widget.capa);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: cartao,
        titleSpacing: 0,
        title: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(widget.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            if (novoFormato) Text('$membros ${membros == 1 ? 'membro' : 'membros'}', style: const TextStyle(fontSize: 12, color: suave)),
          ])),
          const SizedBox(width: 10),
          if (capa != null) ClipOval(child: SizedBox(width: 38, height: 38, child: reinv(Image.network(capa, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2))))),
          const SizedBox(width: 10),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: carregando
              ? const Center(child: CircularProgressIndicator(color: ouro))
              : ListView(controller: ctrl, padding: const EdgeInsets.fromLTRB(12, 14, 12, 8), children: [
                  if (msgs.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Nenhuma mensagem ainda.\nQuem confirmar "Eu vou" aparece aqui.', textAlign: TextAlign.center, style: TextStyle(color: suave))),
                  for (final m in msgs) _msg(m),
                ]),
        ),
        if (widget.encerrado)
          const SafeArea(child: Padding(padding: EdgeInsets.all(14), child: Text('Este evento já acabou. O grupo é encerrado e as mensagens são apagadas.', textAlign: TextAlign.center, style: TextStyle(color: suave))))
        else if (!membro)
          const SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 14), child: Text('Você não é membro desse grupo, por isso não pode postar mensagens. Para entrar, confirme "Eu vou" no evento.', style: TextStyle(color: suave, fontSize: 14))))
        else
          SafeArea(child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
            child: Row(children: [
              Expanded(child: TextField(controller: txt, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Mensagem para o grupo', isDense: true))),
              IconButton(onPressed: enviando ? null : enviar, icon: const Icon(Icons.send, color: ouro)),
            ]),
          )),
      ]),
    );
  }
}

/// Minha Agenda no layout da comunidade: eventos que eu cadastrei + os que marquei "Eu vou", em Próximos/Anteriores,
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
