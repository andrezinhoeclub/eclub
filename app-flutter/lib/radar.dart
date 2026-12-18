// Radar (pessoas perto de você) e tela do Lugar, no app nativo.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'chat.dart';
import 'casas.dart';
import 'checkin.dart';
import 'comum.dart';
import 'lugares.dart' show avaliarLugar, estrelas;
import 'radar_menu.dart';
import 'social.dart';

String _km(num n) => n < 10 ? '${n.toStringAsFixed(1).replaceAll('.', ',')} km' : '${n.round()} km';
String _icone(String? t) => t == 'casal' ? '💑' : t == 'solteira' ? '👩' : '👨';
const _afim = {'Sexo': '😈', 'Barzinho': '🍺', 'Balada': '🎵'};

Future<Position?> _posicao(BuildContext c) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) { if (c.mounted) aviso(c, 'Ligue o GPS do celular.'); return null; }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) { if (c.mounted) aviso(c, 'Permita o acesso à localização.'); return null; }
    return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)));
  } catch (_) {
    if (c.mounted) aviso(c, 'Não consegui pegar o GPS agora.');
    return null;
  }
}


Future<Position?> posicaoSilenciosa() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
    return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)));
  } catch (_) { return null; }
}

/// Cidade e UF pelo mapa gratuito (OpenStreetMap), como no site.
Future<Map<String, String>> cidadeDe(Position p) async {
  try {
    final r = await http.get(Uri.parse('https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=10&addressdetails=1&lat=${p.latitude}&lon=${p.longitude}'), headers: {'Accept-Language': 'pt-BR', 'User-Agent': 'ComunidadeLiberal/3 (app)'}).timeout(const Duration(seconds: 6));
    final ad = (jsonDecode(r.body)['address'] ?? {}) as Map;
    final uf = '${ad['ISO3166-2-lvl4'] ?? ''}'.replaceAll('BR-', '');
    return {'cidade': '${ad['city'] ?? ad['town'] ?? ad['village'] ?? ad['municipality'] ?? ''}', 'uf': RegExp(r'^[A-Z]{2}$').hasMatch(uf) ? uf : ''};
  } catch (_) { return {'cidade': '', 'uf': ''}; }
}

class Radar extends StatefulWidget {
  const Radar({super.key});
  @override
  State<Radar> createState() => _RadarState();
}

class _RadarState extends State<Radar> with WidgetsBindingObserver {
  bool carregando = true, ativo = false, tentouAuto = false, atualizando = false, maisFiltros = false;
  String? lugarId, lugarNome, tipo, filtro, aFim, erro;
  String cidade = '', aba = 'pessoas', modo = 'proximos';
  int novos = 0, lugaresHoje = 0, cutNovas = 0;
  List<Map<String, dynamic>> gente = [];
  Position? pos;
  Timer? _t;
  DateTime _ultimaAuto = DateTime.now();

  // lugares
  String lgModo = 'proximos', lgBusca = '';
  String? lgCidade;
  List<Map<String, dynamic>> lugares = [], cidades = [];
  bool lgCarregando = false, cidadesProntas = false, cidadesTodas = false;
  Timer? _busca;
  final rolagem = ScrollController();
  bool mostrarTopo = false, verDistantes = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    rolagem.addListener(() {
      final v = rolagem.hasClients && rolagem.offset > 380;
      if (v != mostrarTopo && mounted) setState(() => mostrarTopo = v);
    });
    iniciar();
    _t = Timer.periodic(const Duration(minutes: 5), (_) async { if (mounted && ativo) { await atualizarLocal(auto: true); } });
  }

  @override
  void dispose() { _t?.cancel(); _busca?.cancel(); rolagem.dispose(); WidgetsBinding.instance.removeObserver(this); super.dispose(); }

  @override
  void didChangeAppLifecycleState(AppLifecycleState e) {
    if (e == AppLifecycleState.resumed && ativo && DateTime.now().difference(_ultimaAuto).inMinutes >= 2) atualizarLocal(auto: true);
  }

  Future<void> lerConfig() async {
    final c = await sb.rpc('radar_minha_config');
    final m = (c is List && c.isNotEmpty) ? Map<String, dynamic>.from(c.first as Map) : <String, dynamic>{};
    ativo = m['ativo'] == true;
    lugarId = m['checkin_lugar'] == null ? null : '${m['checkin_lugar']}';
    lugarNome = m['checkin_nome'] as String?;
    aFim = m['a_fim'] as String?;
  }

  Future<void> iniciar() async {
    setState(() { carregando = true; erro = null; });
    try {
      await lerConfig();
      // Radar desligado mas nunca desligado de propósito: liga sozinho, como no site
      if (!ativo && !tentouAuto) {
        tentouAuto = true;
        final p = await posicaoSilenciosa();
        if (p != null) {
          pos = p;
          final c = await cidadeDe(p);
          cidade = c['cidade']!;
          try { final r = await sb.rpc('radar_auto', params: {'p_lat': p.latitude, 'p_lng': p.longitude, 'p_precisao': p.accuracy.round(), 'p_cidade': c['cidade'] == '' ? null : c['cidade'], 'p_uf': c['uf'] == '' ? null : c['uf']}); if (r == true) await lerConfig(); } catch (_) {}
        }
      }
      if (ativo) { carregar(); novosCheckins(); contarCutucadas(); atualizarLocal(auto: true); }
    } catch (e) { erro = 'Não foi possível carregar o Radar.'; }
    if (mounted) setState(() => carregando = false);
  }

  Future<bool> atualizarLocal({bool auto = false}) async {
    if (atualizando) return false;
    atualizando = true;
    if (mounted) setState(() {});
    bool ok = false;
    try {
      final p = auto ? await posicaoSilenciosa() : await _posicao(context);
      if (p != null) {
        pos = p;
        final c = await cidadeDe(p);
        if (c['cidade']!.isNotEmpty) cidade = c['cidade']!;
        await sb.rpc('radar_atualizar_local', params: {'p_lat': p.latitude, 'p_lng': p.longitude, 'p_precisao': p.accuracy.round(), 'p_cidade': c['cidade'] == '' ? null : c['cidade'], 'p_uf': c['uf'] == '' ? null : c['uf']});
        _ultimaAuto = DateTime.now();
        await lerConfig();
        ok = true;
      }
    } catch (_) { if (!auto && mounted) aviso(context, 'Não foi possível atualizar sua localização.'); }
    atualizando = false;
    if (mounted) setState(() {});
    if (ok) { carregar(); novosCheckins(); contarCutucadas(); contarHoje(); if (aba == 'lugares') carregarLugares(); }
    return ok;
  }

  Future<void> carregar() async {
    try {
      final par = {'p_tipo': tipo, 'p_filtro': filtro, 'p_modo': modo};
      dynamic r;
      try { r = await sb.rpc('radar_grade2', params: par); } catch (_) { r = await sb.rpc('radar_grade', params: par); }
      final l = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final fotos = await linksFotos(l.map((e) => e['foto_perfil'] as String?));
      for (final e in l) { e['_url'] = fotos[e['foto_perfil']]; }
      if (mounted) setState(() { gente = l; erro = null; });
    } catch (e) { if (mounted) setState(() => erro = 'Não foi possível listar as pessoas.'); }
  }

  Future<void> contarHoje() async {
    final p = pos;
    if (p == null) return;
    try {
      final r = await sb.rpc('radar_lugares', params: {'p_lat': p.latitude, 'p_lng': p.longitude, 'p_modo': 'proximos', 'p_cidade': null, 'p_busca': null});
      final n = (r as List).where((e) => ((e as Map)['confirmados_hoje'] ?? 0) is num && ((e['confirmados_hoje'] ?? 0) as num) > 0).length;
      if (mounted) setState(() => lugaresHoje = n);
    } catch (_) {}
  }

  Future<void> contarCutucadas() async {
    try { final n = await sb.rpc('cutucadas_novas'); if (mounted) setState(() => cutNovas = n is num ? n.toInt() : 0); } catch (_) {}
  }

  Future<void> novosCheckins() async {
    try { final n = await sb.rpc('radar_checkins_novos'); if (mounted) setState(() => novos = n is num ? n.toInt() : 0); } catch (_) {}
  }

  Future<void> ligar() async {
    if (await atualizarLocal()) iniciar();
  }

  Future<void> escolherAFim() async {
    final op = await showDialog<List<String?>>(
      context: context,
      builder: (c) => SimpleDialog(
        backgroundColor: cartao,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Está a fim de que hoje?', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        children: [
          for (final o in const [['Sexo', '😈  Sexo', 0xFFB04BC8], ['Barzinho', '🍺  Barzinho', 0xFFE8641E], ['Balada', '🎵  Balada', 0xFF3C8DD8], [null, 'nada específico', 0xFF8A8A8A]])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, [o[0] as String?]),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(o[1] as String, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: aFim == o[0] ? FontWeight.w800 : FontWeight.w400, color: Color(o[2] as int)))),
            ),
          SimpleDialogOption(onPressed: () => Navigator.pop(c), child: const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Cancelar', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF3C8DD8), fontWeight: FontWeight.w800, fontSize: 17)))),
        ],
      ),
    );
    if (op == null) return;
    try {
      await sb.rpc('radar_a_fim', params: {'p_texto': op[0]});
      aFim = op[0];
      if (mounted) aviso(context, op[0] != null ? '${_afim[op[0]]} A fim de ${op[0]!.toLowerCase()} hoje (por 24 horas)' : 'Ok, nada específico hoje');
      carregar();
    } catch (e) { if (mounted) aviso(context, 'Não foi possível agora.'); }
  }

  // ---------- Lugares ----------
  Future<void> carregarLugares() async {
    var p = pos;
    if (p == null) { if (!await atualizarLocal()) return; p = pos; }
    if (p == null) return;
    setState(() => lgCarregando = true);
    if (!cidadesProntas) {
      cidadesProntas = true;
      try { cidades = ((await sb.rpc('radar_cidades', params: {'p_lat': p.latitude, 'p_lng': p.longitude})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) {}
    }
    try {
      final r = await sb.rpc('radar_lugares', params: {'p_lat': p.latitude, 'p_lng': p.longitude, 'p_modo': lgModo, 'p_cidade': lgCidade, 'p_busca': lgBusca.isEmpty ? null : lgBusca});
      lugares = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) { lugares = []; }
    if (mounted) setState(() => lgCarregando = false);
  }

  Widget _seg(List<List<String>> ops, String atual, void Function(String) f) => Row(children: [
        for (final o in ops)
          Expanded(child: InkWell(
            onTap: () => f(o[0]),
            child: Container(
              height: 38, alignment: Alignment.center, margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(color: atual == o[0] ? const Color(0x33D6B26E) : cartao, borderRadius: BorderRadius.circular(9), border: Border.all(color: atual == o[0] ? ouro : linha)),
              child: Text(o[1], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: atual == o[0] ? ouro : suave)),
            ),
          )),
      ]);

  Widget chip(String t, bool sel, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(t), selected: sel, onSelected: (_) => f(), selectedColor: const Color(0x33D6B26E), backgroundColor: cartao, labelStyle: TextStyle(color: sel ? ouro : suave, fontSize: 12)),
      );

  Widget _topo() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))),
        child: Row(children: [
          SizedBox(width: 44, child: IconButton(tooltip: 'Menu do Radar', onPressed: () => abrirMenuRadar(context, aoVoltar: () { if (ativo) { carregar(); contarCutucadas(); } }), icon: const Icon(Icons.settings, color: Color(0xFF3C8DD8), size: 26))),
          Expanded(child: InkWell(
            onTap: () async { if (!ativo) { ligar(); return; } if (await atualizarLocal() && mounted) aviso(context, 'Radar atualizado ✓'); },
            child: Column(children: [
              Text(cidade.isEmpty ? 'Radar CL' : cidade, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text(atualizando ? 'atualizando…' : 'toque para atualizar', style: const TextStyle(color: suave, fontSize: 11.5)),
            ]),
          )),
          SizedBox(width: 44, child: IconButton(tooltip: 'A fim de que hoje?', onPressed: ativo ? escolherAFim : null, icon: const Text('•••', style: TextStyle(fontSize: 18, color: ouro, fontWeight: FontWeight.w800)))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (carregando) return const Center(child: CircularProgressIndicator(color: ouro));
    if (!ativo) {
      return Column(children: [
        _topo(),
        Expanded(child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Radar', style: TextStyle(fontSize: 22, color: ouro)),
              const SizedBox(height: 8),
              Text(erro ?? 'Veja quem da comunidade está perto de você. Só aparece quem também liga o Radar. Sua localização aproximada fica visível como distância (km).', textAlign: TextAlign.center, style: const TextStyle(color: suave)),
              const SizedBox(height: 16),
              FilledButton(onPressed: atualizando ? null : ligar, child: Text(atualizando ? 'Ativando…' : '📡 Ativar o Radar agora')),
            ]),
          ),
        )),
      ]);
    }
    return Column(children: [
      _topo(),
      Container(
        margin: const EdgeInsets.fromLTRB(8, 6, 8, 0), decoration: BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))),
        child: Row(children: [
          for (final t in const [['pessoas', 'Pessoas'], ['lugares', 'Lugares']])
            Expanded(child: InkWell(
              onTap: () { setState(() => aba = t[0]); if (t[0] == 'lugares') carregarLugares(); },
              child: Container(padding: const EdgeInsets.symmetric(vertical: 12), alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == t[0] ? ouro : Colors.transparent, width: 2.5))), child: Text(t[1], style: TextStyle(fontSize: 14.5, color: aba == t[0] ? texto : suave, fontWeight: aba == t[0] ? FontWeight.w700 : FontWeight.w500))),
            )),
        ]),
      ),
      Expanded(child: Stack(children: [
        RefreshIndicator(
          color: ouro,
          onRefresh: () async { await atualizarLocal(); if (aba == 'lugares') await carregarLugares(); },
          child: aba == 'pessoas' ? _pessoas() : _lugares(),
        ),
        if (mostrarTopo) Positioned(top: 0, left: 0, right: 0, child: Material(color: cartao, elevation: 4, child: InkWell(
          onTap: () => rolagem.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Row(children: [
            const Icon(Icons.place, color: Color(0xFFE5484D), size: 28),
            const SizedBox(width: 10),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('RADAR CL', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              Text('Pessoas e Lugares Próximos', style: TextStyle(color: suave, fontSize: 11.5)),
            ])),
            const Text('TOPO', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 12)),
            const Icon(Icons.keyboard_arrow_up, color: ouro),
          ])),
        ))),
      ])),
    ]);
  }

  /// Perfis até 50 km; os mais distantes (até 300 km) aparecem ao tocar em "CLIQUE AQUI".
  List<Widget> _listaGrade() {
    final perto = [for (final e in gente) if (((e['distancia_km'] ?? 0) as num) <= 50) e];
    final longe = gente.length - perto.length;
    final lista = verDistantes ? gente : perto;
    return [
      if (lista.isEmpty)
        Padding(padding: const EdgeInsets.all(30), child: Text(erro ?? (filtro != null ? 'Ninguém com esse filtro perto de você agora.' : 'Ninguém com o Radar ligado perto de você agora. Volte mais tarde ou chame os amigos para ativar o Radar!'), textAlign: TextAlign.center, style: const TextStyle(color: suave)))
      else
        GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: lista.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 12, mainAxisSpacing: 14, childAspectRatio: 0.62),
          itemBuilder: (_, i) => _Pessoa(p: lista[i]),
        ),
      if (gente.isNotEmpty || erro == null && lista.isNotEmpty) Container(
        margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(14), alignment: Alignment.center,
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)),
        child: Column(children: [
          const Text('não há mais perfis próximos de você', style: TextStyle(color: suave, fontSize: 13)),
          if (!verDistantes && longe > 0) InkWell(
            onTap: () => setState(() => verDistantes = true),
            child: const Padding(padding: EdgeInsets.only(top: 4), child: Text('CLIQUE AQUI para visualizar perfis mais distantes', textAlign: TextAlign.center, style: TextStyle(color: ouro, fontSize: 13, decoration: TextDecoration.underline))),
          ),
        ]),
      ),
    ];
  }

  Widget _pessoas() => ListView(controller: rolagem, padding: const EdgeInsets.all(10), children: [
        if (lugarId != null)
          Container(
            margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: Row(children: [
              Expanded(child: GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: lugarId!))), child: Text('📍 Você está no ${lugarNome ?? 'lugar'}', style: const TextStyle(color: ouro, fontWeight: FontWeight.w700)))),
              TextButton(onPressed: () async { await sb.rpc('fazer_checkout'); if (mounted) aviso(context, 'Check-out feito ✓'); await lerConfig(); setState(() {}); carregar(); }, child: const Text('Check-out')),
            ]),
          ),
        Row(children: [
          Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF3B6FD4), foregroundColor: Colors.white, minimumSize: const Size(0, 44)), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaPapoRadar())), child: const Text('BATER PAPO', style: TextStyle(fontWeight: FontWeight.w800)))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2F9E44), foregroundColor: Colors.white, minimumSize: const Size(0, 44)), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaCheckin())).then((_) { iniciar(); }), child: const Text('FAZER CHECK-IN', style: TextStyle(fontWeight: FontWeight.w800)))),
        ]),
        InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaPapoRadar())),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: const Row(children: [
              Text('📍💬', style: TextStyle(fontSize: 22)), SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Bate-papo do Radar', style: TextStyle(fontWeight: FontWeight.w700)), Text('Clique aqui para conversar', style: TextStyle(color: suave, fontSize: 12))])),
              Icon(Icons.chevron_right, color: suave),
            ]),
          ),
        ),
        _seg(const [['', 'Todos'], ['casal', 'Casais'], ['solteiro', 'Homens'], ['solteira', 'Mulheres']], tipo ?? '', (v) { tipo = v.isEmpty ? null : v; carregar(); }),
        const SizedBox(height: 6),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final f in const [['viagem', '✈️ Viagem'], ['checkin', '📍 Check-in'], ['Sexo', '😈 Sexo'], ['Balada', '🎵 Balada'], ['Barzinho', '🍺 Barzinho'], ['online', '🟢 Online']])
            chip(f[1], filtro == f[0], () { filtro = filtro == f[0] ? null : f[0]; carregar(); }),
        ])),
        Center(child: TextButton(onPressed: () => setState(() => maisFiltros = !maisFiltros), child: const Text('mais filtros (clique aqui)', style: TextStyle(color: ouro, fontSize: 12.5)))),
        if (maisFiltros) _seg(const [['proximos', 'Mais próximos'], ['ativos', 'Mais ativos agora']], modo, (v) { modo = v; carregar(); }),
        if (novos > 0)
          Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton(
            onPressed: () { filtro = 'checkin'; carregar(); setState(() {}); },
            child: Text('$novos ${novos == 1 ? 'Novo Check-in Por Perto' : 'Novos Check-ins Por Perto'}', style: const TextStyle(color: Color(0xFF51B36A), fontWeight: FontWeight.w700)),
          )),
        if (cutNovas > 0)
          Padding(padding: const EdgeInsets.only(top: 8), child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC0392B), foregroundColor: Colors.white, minimumSize: const Size(0, 42)),
            onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaCutucadas())); contarCutucadas(); },
            child: Text('$cutNovas ${cutNovas == 1 ? 'Nova Cutucada Recebida' : 'Novas Cutucadas Recebidas'}', style: const TextStyle(fontWeight: FontWeight.w800)),
          )),
        if (lugaresHoje > 0)
          Padding(padding: const EdgeInsets.only(top: 8), child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD98A1F), foregroundColor: Colors.white, minimumSize: const Size(0, 42)),
            onPressed: () { setState(() => aba = 'lugares'); carregarLugares(); },
            child: Text('$lugaresHoje ${lugaresHoje == 1 ? 'Lugar Para Ir Hoje' : 'Lugares Para Ir Hoje'}', style: const TextStyle(fontWeight: FontWeight.w800)),
          )),
        const SizedBox(height: 8),
        ..._listaGrade(),
        const SizedBox(height: 10),
      ]);

  Widget _lugares() => ListView(controller: rolagem, padding: const EdgeInsets.all(10), children: [
        _seg(const [['proximos', 'Mais Próximos'], ['ativos', 'Mais Ativos']], lgModo, (v) { lgModo = v; carregarLugares(); }),
        if (cidades.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 6, runSpacing: 0, children: [
            for (final c in (cidadesTodas ? cidades : cidades.take(5)))
              ChoiceChip(label: Text('${c['cidade']}'), selected: lgCidade == c['cidade'], selectedColor: const Color(0x33D6B26E), backgroundColor: cartao, labelStyle: TextStyle(color: lgCidade == c['cidade'] ? ouro : suave, fontSize: 12), onSelected: (_) { lgCidade = lgCidade == c['cidade'] ? null : '${c['cidade']}'; carregarLugares(); }),
            if (!cidadesTodas && cidades.length > 5) ActionChip(label: const Text('mais…'), backgroundColor: cartao, onPressed: () => setState(() => cidadesTodas = true)),
          ])),
        Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Digite o nome do local…', isDense: true),
          onChanged: (v) { _busca?.cancel(); _busca = Timer(const Duration(milliseconds: 400), () { lgBusca = v.trim(); carregarLugares(); }); },
        )),
        Text(lgBusca.isNotEmpty ? 'RESULTADO DA BUSCA' : lgCidade != null ? 'LUGARES EM ${lgCidade!.toUpperCase()}' : (lgModo == 'ativos' ? 'LUGARES MAIS ATIVOS PERTO DE VOCÊ' : 'LUGARES MAIS PRÓXIMOS DE VOCÊ'), style: const TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 12.5)),
        const SizedBox(height: 6),
        if (lgCarregando) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: ouro)))
        else if (lugares.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nenhum lugar encontrado.', style: TextStyle(color: suave))))
        else for (final l in lugares) _lugar(l),
        Center(child: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaCheckin())), child: const Text('Não achou a casa? Cadastre o lugar onde você está', style: TextStyle(color: ouro, fontSize: 12.5)))),
      ]);

  Widget _lugar(Map<String, dynamic> l) {
    final n = ((l['media'] ?? 0) as num).round().clamp(0, 5);
    final dist = l['distancia_km'];
    final tags = <Widget>[];
    Widget tag(String t, Color c, {bool cheio = true}) => Container(margin: const EdgeInsets.only(right: 6, top: 6), padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: cheio ? c : const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(7)), child: Text(t, style: TextStyle(color: cheio ? Colors.white : suave, fontSize: 12, fontWeight: FontWeight.w700)));
    final at = (l['ativos'] ?? 0) as num, hj = (l['confirmados_hoje'] ?? 0) as num, am = (l['confirmados_amanha'] ?? 0) as num, es = (l['estiveram'] ?? 0) as num;
    if (at > 0) tags.add(tag('$at ${at == 1 ? 'Pessoa Agora' : 'Pessoas Agora'}', const Color(0xFF2F9E44)));
    if (hj > 0) tags.add(tag('$hj ${hj == 1 ? 'Confirmado' : 'Confirmados'} - HOJE', const Color(0xFFD98A1F)));
    if (am > 0) tags.add(tag('$am ${am == 1 ? 'Confirmado' : 'Confirmados'} - AMANHÃ', const Color(0xFF8A6A2F)));
    if (es > 0) tags.add(tag('$es ${es == 1 ? 'já esteve aqui' : 'já estiveram aqui'}', suave, cheio: false));
    String? foto;
    try { if (l['foto'] != null && '${l['foto']}'.isNotEmpty) foto = sb.storage.from('eventos').getPublicUrl('${l['foto']}'); } catch (_) {}
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: '${l['id']}'))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${l['nome']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text('${'★' * n}${'☆' * (5 - n)} ${(l['avaliacoes'] ?? 0) == 0 ? '(sem avaliação)' : '(${l['avaliacoes']})'}${dist is num ? ' · ${_km(dist)} de distância' : ''}', style: const TextStyle(color: ouro, fontSize: 12.5)),
            Text([l['endereco'], l['cidade'], l['uf'], 'Brasil'].where((e) => e != null && '$e'.isNotEmpty).join(' - '), style: const TextStyle(color: suave, fontSize: 12)),
            if (tags.isNotEmpty) Wrap(children: tags),
          ])),
          const SizedBox(width: 8),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 64, height: 64, child: foto != null ? reinv(Image.network(foto, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2, alignment: Alignment.center, child: const Text('🏠', style: TextStyle(fontSize: 24))))) : Container(color: cartao2, alignment: Alignment.center, child: const Text('🏠', style: TextStyle(fontSize: 24))))),
        ]),
      ),
    );
  }
}

class _Pessoa extends StatelessWidget {
  final Map<String, dynamic> p;
  const _Pessoa({required this.p});
  @override
  Widget build(BuildContext context) {
    final url = p['_url'] as String?;
    final dist = p['distancia_km'];
    final tipo = '${p['tipo'] ?? ''}';
    final nome = [for (final s in [p['sexo_1'], if (tipo == 'casal') p['sexo_2']]) if (s != null) TextSpan(text: s == 'M' ? '♂ ' : '♀ ', style: TextStyle(color: s == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w700))];
    final corNome = tipo == 'solteiro' ? const Color(0xFF4A8FD8) : tipo == 'solteira' ? const Color(0xFFB04BC8) : suave;
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['membro']}'))),
      child: Column(children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: Container(
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.transparent, width: 2.5)),
              child: ClipOval(child: url != null ? FotoProtegida(caminho: '${p['foto_perfil']}', nitida: true, altura: 200) : Container(color: cartao2, alignment: Alignment.center, child: Text(_icone(tipo), style: const TextStyle(fontSize: 34)))),
            )),
            if (p['a_fim'] != null) Positioned(bottom: -2, right: -2, child: Text(_afim['${p['a_fim']}'] ?? '🔥', style: const TextStyle(fontSize: 26))),
            if (p['viagem'] == true) const Positioned(bottom: -2, left: -2, child: Text('✈️', style: TextStyle(fontSize: 22))),
          ]),
        ),
        const SizedBox(height: 6),
        Text.rich(TextSpan(children: [...nome, TextSpan(text: '${p['apelido']}', style: TextStyle(fontWeight: FontWeight.w500, color: corNome))]), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (p['checkin_lugar'] != null) const Icon(Icons.place, size: 17, color: Color(0xFF2F9E44)),
          Text(dist is num ? _km(dist) : '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Color(0xFFB9ADA0))),
        ]),
        if (p['checkin_nome'] != null) Container(margin: const EdgeInsets.only(top: 2), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1), decoration: BoxDecoration(color: const Color(0xFF2F9E44), borderRadius: BorderRadius.circular(6)), child: Text('${p['checkin_nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)))
        else if ('${p['cidade_atual'] ?? ''}'.isNotEmpty) Text('${p['cidade_atual']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 12)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Bate-papo do Radar (até 100 km, some em 24 h)
class TelaPapoRadar extends StatefulWidget {
  const TelaPapoRadar({super.key});
  @override
  State<TelaPapoRadar> createState() => _TelaPapoRadarState();
}

class _TelaPapoRadarState extends State<TelaPapoRadar> {
  final msgs = <Map<String, dynamic>>[];
  int? ultimo;
  bool primeira = true;
  final campo = TextEditingController();
  final rolagem = ScrollController();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    carregar();
    _t = Timer.periodic(const Duration(seconds: 8), (_) => carregar());
  }

  @override
  void dispose() { _t?.cancel(); campo.dispose(); rolagem.dispose(); super.dispose(); }

  Future<void> carregar() async {
    try {
      final r = await sb.rpc('radar_chat', params: {'p_depois': ultimo});
      final l = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (l.isNotEmpty) {
        final fotos = await linksFotos(l.map((e) => e['foto_perfil'] as String?));
        for (final m in l) { m['_url'] = fotos[m['foto_perfil']]; ultimo = (ultimo == null || (m['id'] as num).toInt() > ultimo!) ? (m['id'] as num).toInt() : ultimo; }
        msgs.addAll(l);
      }
      if (mounted) setState(() => primeira = false);
      if (l.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) { if (rolagem.hasClients) rolagem.jumpTo(rolagem.position.maxScrollExtent); });
    } catch (_) { if (mounted) setState(() => primeira = false); }
  }

  Future<void> enviar() async {
    final t = campo.text.trim();
    if (t.isEmpty) return;
    try { await sb.rpc('radar_chat_enviar', params: {'p_texto': t}); campo.clear(); carregar(); }
    catch (e) { if (mounted) aviso(context, '$e'.replaceAll(RegExp(r'^.*RADAR:\s*'), '').replaceAll(RegExp(r'[()\[\]]|PostgrestException.*message:'), '').trim().isEmpty ? 'Não foi possível enviar.' : 'Não foi possível enviar. Ative o Radar e tente de novo.'); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('📍💬 Bate-papo do Radar', style: TextStyle(fontSize: 16)), Text('Conversa aberta com quem está a até 100 km · some em 24 horas', style: TextStyle(fontSize: 11, color: suave))])),
        body: Column(children: [
          Expanded(child: primeira
              ? const Center(child: CircularProgressIndicator(color: ouro))
              : msgs.isEmpty
                  ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Ninguém conversou por aqui nas últimas 24 horas. Comece a conversa! 👋', textAlign: TextAlign.center, style: TextStyle(color: suave))))
                  : ListView(controller: rolagem, padding: const EdgeInsets.all(10), children: [for (final m in msgs) _balao(m)])),
          SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 8), child: Row(children: [
            Expanded(child: TextField(controller: campo, maxLength: 500, onSubmitted: (_) => enviar(), decoration: const InputDecoration(hintText: 'Escreva para quem está por perto…', counterText: '', isDense: true))),
            IconButton(onPressed: enviar, icon: const Icon(Icons.send, color: ouro)),
          ]))),
        ]),
      );

  Widget _balao(Map<String, dynamic> m) {
    final minha = m['minha'] == true;
    final dist = m['distancia_km'];
    return Align(
      alignment: minha ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: minha ? const Color(0x33D6B26E) : cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${m['autor']}'))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Avatar(caminho: m['foto_perfil'] as String?, apelido: '${m['apelido']}', tam: 28, emoji: _icone('${m['tipo']}')),
              const SizedBox(width: 6),
              Flexible(child: Text('${m['apelido']}', style: const TextStyle(color: ouro, fontWeight: FontWeight.w700))),
            ]),
          ),
          const SizedBox(height: 4),
          Text('${m['texto']}'),
          const SizedBox(height: 2),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text('${minha ? '' : '${dist is num ? _km(dist) : ''}${m['cidade'] != null ? ' · ${m['cidade']}' : ''} · '}${tempo(m['criado_em'] as String?)}', style: const TextStyle(color: suave, fontSize: 11)),
            if (m['posso_apagar'] == true) TextButton(style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6)), onPressed: () async { try { await sb.rpc('radar_chat_apagar', params: {'p_id': m['id']}); setState(() => msgs.remove(m)); } catch (_) {} }, child: const Text('apagar', style: TextStyle(color: suave, fontSize: 11))),
          ]),
        ]),
      ),
    );
  }
}

class TelaLugar extends StatefulWidget {
  final String id;
  const TelaLugar({super.key, required this.id});
  @override
  State<TelaLugar> createState() => _TelaLugarState();
}

class _TelaLugarState extends State<TelaLugar> {
  Map<String, dynamic>? l;
  List<Map<String, dynamic>> quem = [];
  List<Map<String, dynamic>> avals = [];
  bool carregando = true, fazendo = false;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final r = await sb.rpc('lugar_detalhe', params: {'p_lugar': widget.id});
      l = (r is List && r.isNotEmpty) ? Map<String, dynamic>.from(r.first as Map) : null;
      try { avals = ((await sb.rpc('avaliacoes_do_lugar', params: {'p_lugar': widget.id, 'p_antes': null})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) {}
      final q = await sb.rpc('quem_esteve_no_lugar', params: {'p_lugar': widget.id});
      quem = (q as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final fotos = await linksFotos(quem.map((e) => e['foto_perfil'] as String?));
      for (final e in quem) { e['_url'] = fotos[e['foto_perfil']]; }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> checkin() async {
    setState(() => fazendo = true);
    final p = await _posicao(context);
    if (p != null) {
      try {
        final r = await sb.rpc('fazer_checkin', params: {'p_lugar': widget.id, 'p_lat': p.latitude, 'p_lng': p.longitude, 'p_precisao': p.accuracy.round(), 'p_visivel': 'feed', 'p_evento': null});
        final x = (r is List && r.isNotEmpty) ? r.first : r;
        if (mounted) aviso(context, '${(x is Map ? x['mensagem'] : null) ?? (x is Map && x['ok'] == true ? 'Check-in feito ✓' : 'Não foi possível fazer o check-in.')}');
        carregar();
        if (x is Map && x['ok'] == true && mounted) await mostrarBrinde(context, widget.id);
      } catch (_) { if (mounted) aviso(context, 'Não foi possível fazer o check-in.'); }
    }
    if (mounted) setState(() => fazendo = false);
  }


  @override
  Widget build(BuildContext context) {
    final d = l;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(d?['nome'] ?? 'Lugar')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : d == null
              ? const Center(child: Text('Lugar não encontrado.', style: TextStyle(color: suave)))
              : ListView(padding: const EdgeInsets.all(14), children: [
                  Text('${d['nome']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('${estrelas(d['media'] as num?)}  ${(d['total'] ?? 0) == 0 ? 'Ainda sem avaliações' : '${d['total']} avaliações'}', style: const TextStyle(color: ouro)),
                  const SizedBox(height: 6),
                  Text([d['endereco'], d['cidade'] != null ? '${d['cidade']}${d['uf'] != null ? ' - ${d['uf']}' : ''}' : null].where((e) => e != null && '$e'.isNotEmpty).join(', '), style: const TextStyle(color: suave)),
                  if ((d['sobre'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${d['sobre']}')),
                  if ((d['funcionamento'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('🕒 ${d['funcionamento']}', style: const TextStyle(color: suave))),
                  Row(children: [
                    TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent([d['nome'], d['endereco'], d['cidade'], d['uf']].where((e) => e != null).join(', '))}'), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.map_outlined, color: ouro), label: const Text('Abrir no mapa'),
                    ),
                    if ((d['eventos_futuros'] ?? 0) != 0) Text('🎉 ${d['eventos_futuros']} evento(s)', style: const TextStyle(color: suave)),
                  ]),
                  const SizedBox(height: 6),
                  SeloParceira(lugarId: widget.id),
                  FilledButton(onPressed: fazendo ? null : checkin, child: Text(fazendo ? 'Verificando…' : 'Fazer check-in aqui')),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () async { if (await avaliarLugar(context, widget.id, d)) carregar(); }, child: Text(d['minha_nota'] != null ? '⭐ Editar minha avaliação' : '⭐ Avaliar este lugar')),
                  if (avals.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Avaliações', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                    for (final a in avals) ListTile(contentPadding: EdgeInsets.zero, leading: Avatar(caminho: a['foto_perfil'] as String?, apelido: '${a['apelido'] ?? ''}'), title: Text('${a['apelido'] ?? ''}  ${estrelas(a['nota'] as num?)}'), subtitle: Text('${(a['texto'] ?? '').toString()}', style: const TextStyle(color: suave, fontSize: 13))),
                  ],
                  const SizedBox(height: 16),
                  Text(quem.isEmpty ? 'Ninguém da comunidade marcou presença aqui ainda' : '${quem.length} ${quem.length == 1 ? 'perfil já esteve' : 'perfis já estiveram'} aqui', style: const TextStyle(color: ouro)),
                  for (final p in quem)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}'),
                      title: Text('${p['apelido']}'),
                      subtitle: Text('${tempo(p['quando'] as String?)}${p['cidade'] != null ? ' · ${p['cidade']}' : ''}', style: const TextStyle(color: suave, fontSize: 12)),
                    ),
                ]),
    );
  }
}
