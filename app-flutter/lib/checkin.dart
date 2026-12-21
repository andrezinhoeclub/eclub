// Check-in: GPS nativo, todos os lugares perto (OpenStreetMap, 300 m ou 700 m) + lugares da Comunidade, busca por nome.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'casas.dart';
import 'comum.dart';

const _overpass = ['https://maps.mail.ru/osm/tools/overpass/api/interpreter', 'https://overpass-api.de/api/interpreter', 'https://overpass.kumi.systems/api/interpreter', 'https://overpass.private.coffee/api/interpreter'];

Future<T> _primeiro<T>(List<Future<T> Function()> fs) {
  final c = Completer<T>();
  var falhas = 0;
  for (final f in fs) {
    f().then((v) { if (!c.isCompleted) c.complete(v); }).catchError((Object e) {
      falhas++;
      if (falhas == fs.length && !c.isCompleted) c.completeError(e);
    });
  }
  return c.future;
}

double distM(double a1, double o1, double a2, double o2) {
  const r = 6371000.0;
  double rad(double g) => g * m.pi / 180;
  final dl = rad(a2 - a1), dn = rad(o2 - o1);
  final x = m.sin(dl / 2) * m.sin(dl / 2) + m.cos(rad(a1)) * m.cos(rad(a2)) * m.sin(dn / 2) * m.sin(dn / 2);
  return 2 * r * m.asin(m.min(1, m.sqrt(x)));
}

class Lugar {
  final String? id; // null = vem do mapa, ainda não cadastrado
  final String nome, tipo, endereco, cidade, uf;
  final double lat, lng;
  final num raio;
  double dist;
  final bool jaFez;
  Lugar({this.id, required this.nome, this.tipo = '', this.endereco = '', this.cidade = '', this.uf = '', required this.lat, required this.lng, this.raio = 150, this.dist = 0, this.jaFez = false});
}

class TelaCheckin extends StatefulWidget {
  const TelaCheckin({super.key});
  @override
  State<TelaCheckin> createState() => _TelaCheckinState();
}

class _TelaCheckinState extends State<TelaCheckin> with WidgetsBindingObserver {
  bool _foiAoMaps = false;
  Position? pos;
  bool provisoria = true, buscandoGps = true, carregando = false;
  String? erroGps;
  final lista = <Lugar>[];
  final busca = TextEditingController();
  Timer? _deb;
  bool modoBusca = false;
  String falhas = '';
  int raio = 300;
  String erroMapa = '', erroCom = '';
  int nCom = 0, nMapa = 0;
  static String _rotulo(String t) => const {'bar': 'Bar', 'pub': 'Bar', 'nightclub': 'Balada', 'restaurant': 'Restaurante', 'cafe': 'Café', 'fast_food': 'Lanchonete', 'hotel': 'Hotel', 'motel': 'Motel', 'pharmacy': 'Farmácia', 'bank': 'Banco', 'fuel': 'Posto', 'supermarket': 'Mercado', 'convenience': 'Conveniência', 'clothes': 'Loja de roupas', 'hairdresser': 'Salão', 'gym': 'Academia', 'fitness_centre': 'Academia', 'park': 'Parque', 'school': 'Escola', 'hospital': 'Hospital', 'clinic': 'Clínica', 'theatre': 'Teatro', 'cinema': 'Cinema', 'casino': 'Cassino', 'stripclub': 'Casa noturna', 'swingerclub': 'Casa liberal', 'love_hotel': 'Motel', 'events_venue': 'Eventos', 'fire_station': 'Bombeiros', 'police': 'Polícia', 'post_office': 'Correios', 'dentist': 'Dentista', 'doctors': 'Consultório', 'veterinary': 'Veterinário', 'parking': 'Estacionamento', 'atm': 'Caixa eletrônico', 'bakery': 'Padaria', 'butcher': 'Açougue', 'ice_cream': 'Sorveteria', 'biergarten': 'Cervejaria', 'marketplace': 'Mercado', 'place_of_worship': 'Igreja', 'university': 'Universidade', 'college': 'Faculdade', 'library': 'Biblioteca', 'museum': 'Museu', 'arts_centre': 'Centro cultural', 'community_centre': 'Centro comunitário', 'social_facility': 'Assistência social', 'bus_station': 'Rodoviária', 'car_wash': 'Lava-rápido', 'car_repair': 'Oficina', 'beauty': 'Beleza', 'massage': 'Massagem', 'sauna': 'Sauna', 'spa': 'Spa', 'hostel': 'Hostel', 'guest_house': 'Pousada', 'apartment': 'Apartamentos', 'commercial': 'Comercial', 'retail': 'Loja', 'office': 'Escritório'}[t] ?? t.replaceAll('_', ' ');

  @override
  void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); iniciar(); }

  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); _deb?.cancel(); super.dispose(); }

  /// Voltou do Google Maps: oferece cadastrar o lugar que acabou de achar e já fazer o check-in.
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st != AppLifecycleState.resumed || !_foiAoMaps || !mounted) return;
    _foiAoMaps = false;
    showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: cartao,
        title: const Text('Achou o lugar?'),
        content: const Text('O check-in é feito aqui no app. Cadastre o lugar com o nome que viu no Google Maps e o check-in sai na hora. Você precisa estar no local.', style: TextStyle(color: suave)),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Agora não')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cadastrar e fazer check-in'))],
      ),
    ).then((v) { if (v == true && mounted) cadastrar(); });
  }

  Future<void> iniciar() async {
    setState(() { buscandoGps = true; erroGps = null; });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) { setState(() { erroGps = 'Ligue o GPS do celular.'; buscandoGps = false; }); return; }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        setState(() { erroGps = 'Permita o acesso à localização para fazer check-in.'; buscandoGps = false; });
        return;
      }
      // 1) última posição conhecida: abre a lista na hora
      final rapida = await Geolocator.getLastKnownPosition();
      if (rapida != null) { pos = rapida; provisoria = true; carregar(); }
      // 2) posição fina
      final fina = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)));
      final mudou = pos == null || distM(pos!.latitude, pos!.longitude, fina.latitude, fina.longitude) > 150;
      pos = fina; provisoria = false;
      if (mounted) setState(() => buscandoGps = false);
      if (mudou || lista.isEmpty) { await carregar(); } else { reordenar(); }
    } catch (_) {
      if (pos == null && mounted) setState(() => erroGps = 'Não consegui pegar sua localização. Tente de novo.');
    }
    if (mounted) setState(() => buscandoGps = false);
  }

  void reordenar() {
    if (pos == null) return;
    for (final l in lista) { l.dist = distM(pos!.latitude, pos!.longitude, l.lat, l.lng); }
    lista.sort((a, b) => a.dist.compareTo(b.dist));
    if (mounted) setState(() {});
  }

  Future<void> carregar() async {
    if (pos == null) return;
    final p = pos!;
    setState(() => carregando = true);
    final ids = <String>{};
    final novos = <Lugar>[];
    void juntar(List<Lugar> l) {
      for (final x in l) {
        final chave = x.id ?? '${x.nome.toLowerCase()}|${x.lat.toStringAsFixed(4)}';
        if (ids.add(chave)) novos.add(x);
      }
    }
    // Comunidade e mapa em paralelo; cada um aparece assim que chega
    falhas = ''; erroMapa = ''; erroCom = ''; nCom = 0; nMapa = 0;
    final f1 = _nossos(p).then((l) { nCom = l.length; juntar(l); _mostrar(novos, p); });
    final f2 = _mapa(p).then((l) { nMapa = l.length; juntar(l); _mostrar(novos, p); });
    await Future.wait([f1.catchError((e) { if (!falhas.contains('comunidade')) falhas += 'comunidade '; }), f2.catchError((e) { if (!falhas.contains('mapa')) falhas += 'mapa '; })]);
    if (mounted) setState(() => carregando = false);
  }

  void _mostrar(List<Lugar> novos, Position p) {
    if (!mounted) return;
    // lugar da Comunidade vence o igual do mapa
    final porNome = <String, Lugar>{};
    for (final l in novos) {
      final k = '${l.nome.toLowerCase()}|${l.lat.toStringAsFixed(3)}';
      if (!porNome.containsKey(k) || (porNome[k]!.id == null && l.id != null)) porNome[k] = l;
    }
    for (final l in porNome.values) { l.dist = distM(p.latitude, p.longitude, l.lat, l.lng); }
    final ord = porNome.values.toList()..sort((a, b) => a.dist.compareTo(b.dist));
    setState(() { lista..clear()..addAll(ord.where((l) => l.dist < 3000)); });
  }

  Future<List<Lugar>> _nossos(Position p) async {
    dynamic r;
    try {
      r = await sb.rpc('lugares_lista', params: {'p_lat': p.latitude, 'p_lng': p.longitude, 'p_modo': 'perto', 'p_km': 30, 'p_limite': 30});
    } catch (e1) {
      try {
        r = await sb.rpc('lugares_perto', params: {'p_lat': p.latitude, 'p_lng': p.longitude, 'p_km': 3});
      } catch (e2) {
        erroCom = '${e1.toString().split('\n').first} / ${e2.toString().split('\n').first}';
        rethrow;
      }
    }
    final out = <Lugar>[];
    for (final d in (r as List)) {
      try { out.add(_deRegistro(Map<String, dynamic>.from(d as Map))); } catch (_) {}
    }
    return out;
  }

  Lugar _deRegistro(Map<String, dynamic> d) {
    final lat = num.tryParse('${d['lat'] ?? d['latitude']}'), lng = num.tryParse('${d['lng'] ?? d['longitude'] ?? d['lon']}');
    if (lat == null || lng == null) throw Exception('sem coordenadas');
    return Lugar(
      id: '${d['id']}', nome: '${d['nome']}', tipo: '${d['tipo'] ?? ''}', endereco: '${d['endereco'] ?? ''}', cidade: '${d['cidade'] ?? ''}', uf: '${d['uf'] ?? ''}',
      lat: lat.toDouble(), lng: lng.toDouble(), raio: num.tryParse('${d['raio_m'] ?? 150}') ?? 150,
      jaFez: d['meu_ultimo'] != null && DateTime.now().difference(DateTime.parse('${d['meu_ultimo']}')).inHours < 6,
    );
  }

  // Plano B do mapa: Photon (OpenStreetMap), lugares mais perto do ponto
  Future<List<Lugar>> _photon(Position p) async {
    final u = Uri.parse('https://photon.komoot.io/reverse?lon=${p.longitude}&lat=${p.latitude}&radius=${(raio / 1000).toStringAsFixed(2)}&limit=50');
    final r = await http.get(u, headers: {'User-Agent': 'ComunidadeLiberal/3.0 (app Android; comunidadeliberal.com.br)'}).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    const chaves = {'amenity', 'shop', 'tourism', 'leisure', 'office'};
    final out = <Lugar>[];
    for (final f in ((j['features'] as List?) ?? [])) {
      final pr = (f['properties'] as Map?) ?? {};
      final co = (f['geometry']?['coordinates'] as List?) ?? [];
      if (pr['name'] == null || co.length < 2 || !chaves.contains(pr['osm_key'])) continue;
      out.add(Lugar(nome: '${pr['name']}', tipo: _rotulo('${pr['osm_value'] ?? ''}'), endereco: [pr['street'], pr['housenumber']].where((x) => x != null).join(', '), cidade: '${pr['city'] ?? ''}', lat: (co[1] as num).toDouble(), lng: (co[0] as num).toDouble()));
    }
    return out;
  }

  Future<List<Lugar>> _mapa(Position p) async {
    const ruido = '^(parking|parking_space|parking_entrance|bicycle_parking|bench|toilets|waste_basket|recycling|post_box|vending_machine|bicycle_rental|charging_station|shelter|drinking_water|fountain)\$';
    final r0 = '(around:$raio,${p.latitude},${p.longitude})';
    final q = '[out:json][timeout:8];('
        'nwr$r0["name"]["amenity"]["amenity"!~"$ruido"];'
        'nwr$r0["name"]["shop"];'
        'nwr$r0["name"]["tourism"]["tourism"!~"^(information|viewpoint|artwork)\$"];'
        'nwr$r0["name"]["leisure"];'
        'nwr$r0["name"]["office"];'
        ');out center 150;';
    Future<List<Lugar>> um(String url) async {
      final r = await http.post(Uri.parse(url), headers: {'User-Agent': 'ComunidadeLiberal/3.0 (app Android; comunidadeliberal.com.br)', 'Accept': '*/*'}, body: {'data': q}).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      return ((j['elements'] as List?) ?? []).map<Lugar?>((e) {
        final t = (e['tags'] as Map?) ?? {};
        final lat = (e['lat'] ?? (e['center'] as Map?)?['lat']) as num?, lng = (e['lon'] ?? (e['center'] as Map?)?['lon']) as num?;
        if (t['name'] == null || lat == null || lng == null) return null;
        return Lugar(nome: '${t['name']}', tipo: _rotulo('${t['amenity'] ?? t['shop'] ?? t['tourism'] ?? t['leisure'] ?? t['office'] ?? ''}'), endereco: [t['addr:street'], t['addr:housenumber']].where((x) => x != null).join(', '), cidade: '${t['addr:city'] ?? ''}', lat: lat.toDouble(), lng: lng.toDouble());
      }).whereType<Lugar>().toList();
    }
    final erros = <String>[];
    try {
      final tentativas = <Future<List<Lugar>> Function()>[
        () => _photon(p).catchError((Object e) { erros.add('photon: ${e.toString().split('\n').first}'); throw e; }),
        ..._overpass.map<Future<List<Lugar>> Function()>((u) => () => um(u).catchError((Object e) { erros.add('${Uri.parse(u).host}: ${e.toString().split('\n').first}'); throw e; })),
      ];
      return await _primeiro<List<Lugar>>(tentativas);
    } catch (_) {
      erroMapa = erros.take(3).join(' | ');
      rethrow;
    }
  }

  Future<void> pesquisar(String t) async {
    _deb?.cancel();
    if (t.trim().length < 2) { setState(() => modoBusca = false); carregar(); return; }
    _deb = Timer(const Duration(milliseconds: 450), () async {
      setState(() { modoBusca = true; carregando = true; });
      try {
        final termo = t.trim();
        final r = await sb.rpc('buscar_lugares', params: {'p_busca': termo, 'p_lat': pos?.latitude, 'p_lng': pos?.longitude});
        final regs = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        // O servidor pode não mandar a posição do lugar: pega na tabela, e sem posição NÃO calcula distância (antes dava ~5 mil km).
        final semPos = regs.where((d) => num.tryParse('${d['lat'] ?? d['latitude']}') == null).map((d) => '${d['id']}').toList();
        if (semPos.isNotEmpty) {
          try {
            final c = await sb.from('lugares').select('id, lat, lng').inFilter('id', semPos);
            final mapa = {for (final e in (c as List)) '${e['id']}': e};
            for (final d in regs) { final e = mapa['${d['id']}']; if (e != null) { d['lat'] = e['lat']; d['lng'] = e['lng']; } }
          } catch (_) {}
        }
        final nossos = <Lugar>[];
        for (final d in regs.take(8)) {
          try {
            final tem = num.tryParse('${d['lat'] ?? d['latitude']}') != null;
            final x = _deRegistro(tem ? d : {...d, 'lat': 0, 'lng': 0});
            final dsrv = num.tryParse('${d['distancia_m']}');
            x.dist = dsrv != null ? dsrv.toDouble() : ((tem && pos != null) ? distM(pos!.latitude, pos!.longitude, x.lat, x.lng) : double.nan);
            nossos.add(x);
          } catch (_) {}
        }
        if (mounted) setState(() { lista..clear()..addAll(nossos); });
        // Também procura no mapa (Photon), como no site
        try {
          var url = 'https://photon.komoot.io/api/?limit=10&q=${Uri.encodeQueryComponent(termo)}';
          if (pos != null) url += '&lat=${pos!.latitude}&lon=${pos!.longitude}&location_bias_scale=0.4';
          final h = await http.get(Uri.parse(url), headers: {'User-Agent': 'ComunidadeLiberal/3.0 (app Android; comunidadeliberal.com.br)'}).timeout(const Duration(seconds: 8));
          final j = jsonDecode(h.body) as Map<String, dynamic>;
          final nomes = nossos.map((e) => e.nome.toLowerCase()).toSet();
          for (final f in ((j['features'] as List?) ?? [])) {
            final pr = (f['properties'] as Map?) ?? {};
            final co = (f['geometry']?['coordinates'] as List?) ?? [];
            if (pr['name'] == null || co.length < 2 || nomes.contains('${pr['name']}'.toLowerCase())) continue;
            final x = Lugar(nome: '${pr['name']}', tipo: _rotulo('${pr['osm_value'] ?? ''}'), endereco: [pr['street'], pr['housenumber']].where((e) => e != null).join(', '), cidade: '${pr['city'] ?? pr['town'] ?? pr['village'] ?? ''}', lat: (co[1] as num).toDouble(), lng: (co[0] as num).toDouble());
            x.dist = pos != null ? distM(pos!.latitude, pos!.longitude, x.lat, x.lng) : double.nan;
            nossos.add(x);
          }
          if (mounted && termo == busca.text.trim()) setState(() { lista..clear()..addAll(nossos); });
        } catch (_) {}
      } catch (_) {}
      if (mounted) setState(() => carregando = false);
    });
  }

  Future<void> cadastrar() async {
    final p = pos;
    if (p == null) return;
    if (p.accuracy > 150) { aviso(context, 'GPS impreciso (${p.accuracy.round()} m). Vá para a porta do lugar e toque em 🎯.'); return; }
    final nomeC = TextEditingController(text: busca.text.trim());
    final nome = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: cartao,
        title: const Text('Cadastrar lugar'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Use só se você está no lugar agora. Ele será cadastrado aqui e o check-in será feito.', style: TextStyle(color: suave, fontSize: 13)),
          TextField(controller: nomeC, autofocus: true, decoration: const InputDecoration(hintText: 'Nome do lugar')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(c, nomeC.text.trim()), child: const Text('Cadastrar'))],
      ),
    );
    if (nome == null || nome.length < 2) return;
    await fazer(Lugar(nome: nome, lat: p.latitude, lng: p.longitude));
  }

  Future<void> fazer(Lugar l) async {
    if (pos == null || provisoria) { aviso(context, 'Aguarde o GPS confirmar onde você está.'); return; }
    try {
      String id = l.id ?? '';
      if (l.id == null) {
        final r = await sb.rpc('criar_lugar_aqui', params: {'p_nome': l.nome, 'p_lat': l.lat, 'p_lng': l.lng, 'p_cidade': l.cidade.isEmpty ? null : l.cidade, 'p_uf': l.uf.isEmpty ? null : l.uf, 'p_endereco': l.endereco.isEmpty ? null : l.endereco});
        id = '$r';
      }
      final r = await sb.rpc('fazer_checkin', params: {'p_lugar': id, 'p_lat': pos!.latitude, 'p_lng': pos!.longitude, 'p_precisao': pos!.accuracy.round(), 'p_visivel': 'feed', 'p_evento': null});
      final x = (r is List && r.isNotEmpty) ? r.first : r;
      if (x is Map && x['ok'] == true) { if (mounted) aviso(context, '${x['mensagem'] ?? 'Check-in feito ✓'}'); carregar(); if (mounted) await mostrarBrinde(context, id); }
      else { if (mounted) aviso(context, '${(x is Map ? x['mensagem'] : null) ?? 'Não foi possível fazer o check-in.'}'); }
    } catch (e) { if (mounted) aviso(context, 'Não foi possível fazer o check-in.'); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Check-in'), actions: [IconButton(onPressed: iniciar, icon: const Icon(Icons.my_location, color: ouro))]),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(controller: busca, onChanged: pesquisar, decoration: const InputDecoration(hintText: 'Buscar lugar pelo nome', prefixIcon: Icon(Icons.search), isDense: true)),
          ),
          if (buscandoGps) const LinearProgressIndicator(color: ouro, minHeight: 2),
          if (erroGps != null) Padding(padding: const EdgeInsets.all(16), child: Text(erroGps!, style: const TextStyle(color: erro))),
          if (pos != null && !modoBusca) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(provisoria ? 'Confirmando sua posição…' : 'Lugares em até $raio m de você', style: const TextStyle(color: suave, fontSize: 12))),
          if (pos != null && !modoBusca && !carregando) Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Align(alignment: Alignment.centerLeft, child: Text('Comunidade: $nCom · Mapa: $nMapa · GPS ±${pos!.accuracy.round()} m · © OpenStreetMap', style: const TextStyle(color: suave, fontSize: 10)))),
          if (pos != null && !modoBusca) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () { raio = raio == 300 ? 700 : 300; carregar(); }, child: Text(raio == 300 ? 'Ampliar para 700 m' : 'Voltar para 300 m', style: const TextStyle(color: ouro, fontSize: 12)))),
          Expanded(
            child: lista.isEmpty && !carregando
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(modoBusca ? 'Nenhum lugar com esse nome.' : 'Nenhum lugar encontrado perto de você.${falhas.isNotEmpty ? '\n(Não consegui consultar: ${falhas.trim()}${erroCom.isNotEmpty ? '\n$erroCom' : ''}${erroMapa.isNotEmpty ? '\n$erroMapa' : ''})' : ''}', textAlign: TextAlign.center, style: const TextStyle(color: suave)),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(onPressed: pos == null ? null : cadastrar, icon: const Icon(Icons.add_location_alt_outlined, color: ouro), label: const Text('Cadastrar o lugar onde estou')),
                  ])))
                : ListView.separated(
                    itemCount: lista.length + (carregando ? 1 : 0),
                    separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
                    itemBuilder: (c, i) {
                      if (i >= lista.length) return const Padding(padding: EdgeInsets.all(16), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: ouro, strokeWidth: 2))));
                      final l = lista[i];
                      final dentro = pos != null && !provisoria && (l.dist.isNaN || l.dist <= (l.raio > 0 ? l.raio : 150) + (pos!.accuracy > 100 ? 100 : pos!.accuracy));
                      return ListTile(
                        title: Text(l.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([if (l.tipo.isNotEmpty) l.tipo, [l.endereco, l.cidade].where((e) => e.isNotEmpty).join(', ')].where((e) => e.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave)),
                        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(l.dist.isNaN ? '' : (l.dist < 1000 ? '${l.dist.round()} m' : '${(l.dist / 1000).toStringAsFixed(1)} km'), style: const TextStyle(color: suave, fontSize: 12)),
                          const SizedBox(height: 4),
                          if (l.jaFez) const Text('✓ Feito', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))
                          else SizedBox(height: 30, child: FilledButton(onPressed: dentro ? () => fazer(l) : null, style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), padding: const EdgeInsets.symmetric(horizontal: 12)), child: Text(provisoria ? 'Aguarde…' : (dentro ? 'Check-in' : 'Longe')))),
                        ]),
                      );
                    },
                  ),
          ),
          SafeArea(top: false, child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: _abrirGoogleMaps, icon: const Icon(Icons.map_outlined, color: ouro, size: 18), label: const Text('Ver no Google Maps', style: TextStyle(fontSize: 13)))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: pos == null ? null : cadastrar, icon: const Icon(Icons.add_location_alt_outlined, color: ouro, size: 18), label: const Text('Cadastrar e check-in', style: TextStyle(fontSize: 13)))),
            ]),
          )),
        ]),
      );

  /// O Google Maps tem mais casas cadastradas que o mapa gratuito: abre perto de você para achar nome e endereço.
  Future<void> _abrirGoogleMaps() async {
    final q = busca.text.trim().isEmpty ? 'casa noturna' : busca.text.trim();
    final p = pos;
    final url = p == null
        ? 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}'
        : 'https://www.google.com/maps/search/${Uri.encodeComponent(q)}/@${p.latitude},${p.longitude},17z';
    _foiAoMaps = true;
    try { await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication); } catch (_) { if (mounted) aviso(context, 'Não foi possível abrir o Google Maps.'); }
  }
}
