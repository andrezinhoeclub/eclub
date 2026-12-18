// Menu da engrenagem do Radar (layout da comunidade): Configurações, Cutucadas, Avaliação de Lugares e Ajuda.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'lugares.dart' show estrelas;
import 'radar.dart' show TelaLugar;
import 'social.dart' show PerfilMembro;

const _azul = Color(0xFF3C8DD8);

/// Caixa "RADAR CL" aberta pela engrenagem. [aoVoltar] roda quando o usuário volta de uma tela (para recarregar o Radar).
Future<void> abrirMenuRadar(BuildContext context, {VoidCallback? aoVoltar}) async {
  final op = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      backgroundColor: cartao,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: const Text('RADAR CL', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      children: [
        for (final o in const [['config', 'Configurações'], ['cut', 'Lista de Cutucadas'], ['aval', 'Avaliação de Lugares'], ['ajuda', 'Ajuda do Radar']])
          SimpleDialogOption(onPressed: () => Navigator.pop(c, o[0]), child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(o[1], textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: suave)))),
        SimpleDialogOption(onPressed: () => Navigator.pop(c), child: const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Cancelar', textAlign: TextAlign.center, style: TextStyle(color: _azul, fontWeight: FontWeight.w800, fontSize: 17)))),
      ],
    ),
  );
  if (op == null || !context.mounted) return;
  final Widget tela = op == 'config' ? const TelaRadarConfig() : op == 'cut' ? const TelaCutucadas() : op == 'aval' ? const TelaAvaliacaoLugares() : const TelaAjudaRadar();
  await Navigator.push(context, MaterialPageRoute(builder: (_) => tela));
  aoVoltar?.call();
}

// ------------------------------------------------------------------ Configuração: "O que você procura?"
class TelaRadarConfig extends StatefulWidget {
  const TelaRadarConfig({super.key});
  @override
  State<TelaRadarConfig> createState() => _TelaRadarConfigState();
}

class _TelaRadarConfigState extends State<TelaRadarConfig> {
  String atual = 'todos';
  bool carregando = true, salvando = false;
  static const _ops = [
    ['todos', 'Casais, Homens e Mulheres', 'visível para todos os tipos de perfis', 0xFF3B8FBF],
    ['casais_homens', 'Casais e Homens', 'invisível para mulheres solteiras', 0xFF2F8AD9],
    ['casais_mulheres', 'Casais e Mulheres', 'invisível para homens solteiros', 0xFFD13FD1],
    ['casais', 'Apenas Casais', 'invisível para homens e mulheres', 0xFF8E8E8E],
  ];

  @override
  void initState() {
    super.initState();
    () async {
      try { final r = await sb.rpc('radar_procura_get'); if (r is String && r.isNotEmpty) atual = r; } catch (_) {}
      if (mounted) setState(() => carregando = false);
    }();
  }

  Future<void> escolher(String v) async {
    if (salvando || v == atual) return;
    final antes = atual;
    setState(() { atual = v; salvando = true; });
    try {
      await sb.rpc('radar_procura_set', params: {'p': v});
      if (mounted) aviso(context, 'Radar configurado ✓');
    } catch (_) {
      atual = antes;
      if (mounted) aviso(context, 'Não foi possível salvar agora.');
    }
    if (mounted) setState(() => salvando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('CONFIGURAÇÃO')),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(padding: const EdgeInsets.fromLTRB(16, 22, 16, 30), children: [
                const Text('O que você procura?', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text('Você verá e será visto no Radar\npelos tipos de perfis que selecionar abaixo.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 13.5)),
                const SizedBox(height: 22),
                for (final o in _ops)
                  GestureDetector(
                    onTap: () => escolher(o[0] as String),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(color: Color(o[3] as int), borderRadius: BorderRadius.circular(30)),
                      child: Row(children: [
                        Container(width: 36, height: 36, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: atual == o[0] ? Center(child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: Color(0xFF2F9E44), shape: BoxShape.circle))) : null),
                        const SizedBox(width: 14),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(o[1] as String, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                          Text(o[2] as String, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                        ])),
                      ]),
                    ),
                  ),
              ]),
      );
}

// ------------------------------------------------------------------ Cutucadas (Recebidas / Enviadas)
class TelaCutucadas extends StatefulWidget {
  const TelaCutucadas({super.key});
  @override
  State<TelaCutucadas> createState() => _TelaCutucadasState();
}

class _TelaCutucadasState extends State<TelaCutucadas> {
  String aba = 'recebidas', tipo = '';
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() => carregando = true);
    try {
      final r = await sb.rpc('cutucadas_lista', params: {'p_aba': aba, 'p_tipo': tipo.isEmpty ? null : tipo});
      final l = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final fotos = await linksFotos(l.map((e) => e['foto_perfil'] as String?));
      for (final e in l) { e['_url'] = fotos[e['foto_perfil']]; }
      itens = l;
      if (aba == 'recebidas') { try { await sb.rpc('cutucadas_marcar_vistas'); } catch (_) {} }
    } catch (_) { itens = []; }
    if (mounted) setState(() => carregando = false);
  }

  String _quando(dynamic v) {
    final d = DateTime.tryParse('$v')?.toLocal();
    if (d == null) return '';
    final h = DateTime.now();
    final dias = DateTime(h.year, h.month, h.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (dias == 0) return 'Hoje';
    if (dias == 1) return 'Ontem';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }

  Widget _aba(String k, String t) => Expanded(
        child: InkWell(
          onTap: () { if (aba != k) { aba = k; carregar(); } },
          child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == k ? ouro : linha, width: aba == k ? 2.5 : 1))), child: Text(t, style: TextStyle(color: aba == k ? texto : suave, fontWeight: aba == k ? FontWeight.w700 : FontWeight.w500))),
        ),
      );

  Widget _filtro(String k, String t) => Expanded(
        child: InkWell(
          onTap: () { if (tipo != k) { tipo = k; carregar(); } },
          child: Container(height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: tipo == k ? const Color(0x33D6B26E) : cartao, border: Border.all(color: tipo == k ? ouro : linha)), child: Text(t, style: TextStyle(fontSize: 13, color: tipo == k ? ouro : suave, fontWeight: FontWeight.w600))),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('CUTUCADAS')),
        body: Column(children: [
          Row(children: [_aba('recebidas', 'Recebidas'), _aba('enviadas', 'Enviadas')]),
          Container(width: double.infinity, margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: cartao, border: Border.all(color: linha)), child: Text(aba == 'recebidas' ? 'PERFIS QUE TE CUTUCARAM NO RADAR' : 'PERFIS QUE VOCÊ CUTUCOU NO RADAR', textAlign: TextAlign.center, style: const TextStyle(color: suave, fontSize: 12.5))),
          Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 6), child: Row(children: [_filtro('', 'Todos'), _filtro('casal', 'Casais'), _filtro('solteiro', 'Homens'), _filtro('solteira', 'Mulheres')])),
          Expanded(child: carregando
              ? const Center(child: CircularProgressIndicator(color: ouro))
              : ListView(padding: const EdgeInsets.fromLTRB(10, 4, 10, 20), children: [
                  for (final p in itens) _item(p),
                  Container(margin: const EdgeInsets.only(top: 6), padding: const EdgeInsets.all(16), alignment: Alignment.center, decoration: BoxDecoration(color: cartao, border: Border.all(color: linha), borderRadius: BorderRadius.circular(8)), child: const Text('não há mais cutucadas...', style: TextStyle(color: suave))),
                ])),
        ]),
      );

  Widget _item(Map<String, dynamic> p) {
    final t = '${p['tipo'] ?? ''}';
    final cor = t == 'solteiro' ? const Color(0xFF4A8FD8) : t == 'solteira' ? const Color(0xFFB04BC8) : suave;
    final sexos = [for (final s in [p['sexo_1'], if (t == 'casal') p['sexo_2']]) if (s != null) TextSpan(text: s == 'M' ? '♂ ' : '♀ ', style: TextStyle(color: s == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w700))];
    final d = p['distancia_km'];
    final local = [if ('${p['cidade'] ?? ''}'.isNotEmpty) '${p['cidade']}', if ('${p['uf'] ?? ''}'.isNotEmpty) '${p['uf']}'].join(' . ');
    final km = d is num ? ' (${d < 10 ? d.toStringAsFixed(1).replaceAll('.', ',') : d.round()} km)' : '';
    final url = p['_url'] as String?;
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['membro']}'))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Row(children: [
          Stack(children: [
            ClipOval(child: SizedBox(width: 54, height: 54, child: url != null ? FotoProtegida(caminho: '${p['foto_perfil']}', nitida: true, altura: 108) : Container(color: cartao2, alignment: Alignment.center, child: Text(t == 'casal' ? '💑' : t == 'solteira' ? '👩' : '👨', style: const TextStyle(fontSize: 24))))),
            if (p['online'] == true) Positioned(bottom: 0, left: 0, child: Container(width: 13, height: 13, decoration: BoxDecoration(color: const Color(0xFF2F9E44), shape: BoxShape.circle, border: Border.all(color: cartao, width: 2)))),
          ]),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [...sexos, TextSpan(text: '${p['apelido']}', style: TextStyle(color: cor, fontWeight: FontWeight.w700)), if ('${p['uf'] ?? ''}'.isNotEmpty) TextSpan(text: ' . ${p['uf']}', style: TextStyle(color: cor, fontWeight: FontWeight.w600, fontSize: 13))]), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
            Text('$local$km • ${_quando(p['criado_em'])}', style: const TextStyle(color: suave, fontSize: 13)),
          ])),
          if (p['a_fim'] != null) Text(const {'Sexo': '😈', 'Barzinho': '🍺', 'Balada': '🎵'}['${p['a_fim']}'] ?? '', style: const TextStyle(fontSize: 26)),
          const Icon(Icons.chevron_right, color: suave),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ Avaliação de Lugares
class TelaAvaliacaoLugares extends StatefulWidget {
  const TelaAvaliacaoLugares({super.key});
  @override
  State<TelaAvaliacaoLugares> createState() => _TelaAvaliacaoLugaresState();
}

class _TelaAvaliacaoLugaresState extends State<TelaAvaliacaoLugares> {
  String aba = 'avaliar';
  List<Map<String, dynamic>> paraAvaliar = [], avaliados = [];
  bool carregando = true;

  @override
  void initState() { super.initState(); carregar(); }

  Future<List<Map<String, dynamic>>> _modo(String m) async {
    try { return ((await sb.rpc('lista_lugares', params: {'p_modo': m, 'p_uf': null, 'p_busca': null})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) { return []; }
  }

  Future<void> carregar() async {
    setState(() => carregando = true);
    final r = await Future.wait([_modo('avaliar'), _modo('avaliados')]);
    paraAvaliar = r[0];
    avaliados = r[1];
    if (mounted) setState(() => carregando = false);
  }

  Widget _aba(String k, String t) => Expanded(
        child: InkWell(
          onTap: () => setState(() => aba = k),
          child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == k ? ouro : linha, width: aba == k ? 2.5 : 1))), child: Text(t, style: TextStyle(color: aba == k ? texto : suave, fontWeight: aba == k ? FontWeight.w700 : FontWeight.w500))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final lista = aba == 'avaliar' ? paraAvaliar : avaliados;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('AVALIAÇÃO DE LUGARES')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 24), children: [
              const Text('Com a ferramenta de Avaliações de Lugares, você poderá atribuir uma nota, compartilhar suas opiniões, percepções e preferências sobre cada lugar que visita e apontar o que é positivo e negativo lá!', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 13.5)),
              const SizedBox(height: 12),
              const Text.rich(TextSpan(children: [TextSpan(text: 'Lembre-se, uma boa avaliação é '), TextSpan(text: 'detalhada', style: TextStyle(fontWeight: FontWeight.w800, color: texto)), TextSpan(text: '! Capriche no texto de sua avaliação para que ela ganhe destaque.')]), textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 13.5)),
              const SizedBox(height: 12),
              const Text('Na lista abaixo você encontra os lugares que visitou e ainda não avaliou.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 13.5)),
              const SizedBox(height: 10),
              Row(children: [_aba('avaliar', 'Para Avaliar (${paraAvaliar.length})'), _aba('avaliados', 'Já Avaliados (${avaliados.length})')]),
              const SizedBox(height: 10),
              if (lista.isEmpty)
                Container(padding: const EdgeInsets.all(18), alignment: Alignment.center, decoration: BoxDecoration(color: cartao, border: Border.all(color: linha), borderRadius: BorderRadius.circular(8)), child: Text(aba == 'avaliar' ? 'não há lugares para avaliar' : 'você ainda não avaliou nenhum lugar', style: const TextStyle(color: suave)))
              else ...[
                for (final l in lista) _item(l),
                Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.all(16), alignment: Alignment.center, decoration: BoxDecoration(color: cartao, border: Border.all(color: linha), borderRadius: BorderRadius.circular(8)), child: const Text('não há mais avaliações para exibir', style: TextStyle(color: suave))),
              ],
            ]),
    );
  }

  Widget _item(Map<String, dynamic> l) {
    final nota = aba == 'avaliados' ? (l['minha_nota'] ?? l['media']) as num? : l['media'] as num?;
    final d = l['distancia_km'];
    String? foto;
    try { if (l['foto'] != null && '${l['foto']}'.isNotEmpty) foto = sb.storage.from('eventos').getPublicUrl('${l['foto']}'); } catch (_) {}
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: '${l['id']}'))); carregar(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${l['nome']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            Text('${estrelas(nota)} (${l['total'] ?? 0})${d is num ? ' . ${d < 10 ? d.toStringAsFixed(1).replaceAll('.', ',') : d.round()} km de distância' : ''}', style: const TextStyle(color: ouro, fontSize: 12.5)),
            Text([l['endereco'], l['cidade'], l['uf'], 'Brasil'].where((e) => e != null && '$e'.isNotEmpty).join(' - '), style: const TextStyle(color: suave, fontSize: 12.5)),
          ])),
          const SizedBox(width: 8),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 64, height: 64, child: foto != null ? reinv(Image.network(foto, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2, alignment: Alignment.center, child: const Text('🏠', style: TextStyle(fontSize: 24))))) : Container(color: cartao2, alignment: Alignment.center, child: const Text('🏠', style: TextStyle(fontSize: 24))))),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ Ajuda do Radar
class TelaAjudaRadar extends StatelessWidget {
  const TelaAjudaRadar({super.key});

  static const _paginas = [
    ['Apresentação', 'O que é, como funciona e como usar...', 'O Radar mostra os membros da comunidade que estão perto de você e também estão com o Radar ligado. Ele aparece como uma grade de fotos, com a distância (em km) de cada pessoa, e só mostra a localização aproximada: ninguém vê onde você está de verdade.\n\nCada foto pode ter avisos: o pino verde indica que a pessoa fez check-in em um lugar (o nome do lugar aparece abaixo); o avião indica que ela não é da cidade e está viajando para cá; o ícone de "a fim" mostra o que ela procura hoje (Sexo, Barzinho ou Balada).\n\nToque em uma foto para abrir o perfil. Puxe a tela para baixo ou toque no nome da cidade para atualizar a sua posição e a lista.'],
    ['Configuração', 'Aprenda a configurar o Radar...', 'Na engrenagem do Radar, abra "Configurações" e escolha o que você procura: Casais, Homens e Mulheres; Casais e Homens; Casais e Mulheres; ou Apenas Casais.\n\nA escolha vale nos dois sentidos: você vê e é visto somente pelos tipos de perfil que selecionar. Por exemplo, ao escolher "Casais e Homens" você fica invisível para mulheres solteiras (e elas ficam invisíveis para você).\n\nPara dizer o que está procurando naquele dia, toque nos três pontinhos (•••) do topo e escolha Sexo, Barzinho ou Balada. O aviso dura 24 horas.'],
    ['Configurando seu GPS', 'Como ativar o GPS do seu celular...', 'O Radar precisa da localização do celular. Se aparecer um aviso de GPS desligado ou sem permissão:\n\n1. Abra os Ajustes (Configurações) do celular e ligue a Localização.\n2. Ainda nos Ajustes, entre em Aplicativos > Comunidade Liberal > Permissões > Localização e escolha "Permitir" (de preferência "Permitir durante o uso").\n3. Volte ao app e toque no nome da cidade, no topo do Radar, para atualizar.\n\nDentro de prédios o GPS pode demorar ou ficar impreciso. Se for o caso, vá até perto de uma janela e tente de novo.'],
    ['Check-in e viagem', 'Como o check-in aparece e o que significa o avião...', 'Quem faz check-in em um lugar (bar, balada, hotel...) aparece no Radar com o pino verde e o nome do lugar. O check-in vale até as 6 horas da manhã e depois some sozinho.\n\nO avião aparece em quem não é da cidade onde o Radar está sendo visto: ou seja, a pessoa está viajando para cá.\n\nPara fazer check-in, toque em "Fazer check-in" no Radar e escolha o lugar onde você está.'],
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('RADAR CL')),
        body: ListView.separated(
          itemCount: _paginas.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
          itemBuilder: (c, i) => ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            title: Text(_paginas[i][0], style: const TextStyle(fontSize: 18)),
            subtitle: Text(_paginas[i][1], style: const TextStyle(color: suave, fontSize: 13)),
            trailing: const Icon(Icons.chevron_right, color: suave),
            onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(backgroundColor: cartao, title: Text(_paginas[i][0])), body: ListView(padding: const EdgeInsets.all(18), children: [Text(_paginas[i][2], style: const TextStyle(fontSize: 15, height: 1.5))])))),
          ),
        ),
      );
}
