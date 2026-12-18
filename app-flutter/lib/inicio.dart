// Início e Últimas no formato do APK: CL Ao Vivo (stories), botões de postar, abas Publicações/Histórico/Atividades.
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'aovivo.dart';
import 'barras.dart' show Selo;
import 'albuns.dart' show TelaMeusAlbuns;
import 'ranking.dart';
import 'checkin.dart';
import 'comum.dart';
import 'feed.dart';
import 'postar.dart';
import 'social.dart';

const _ufs = ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'];

/// Pedido vindo da barra de cima: 1 = texto, 2 = foto.
final ValueNotifier<int> pedidoCompor = ValueNotifier<int>(0);

class Inicio extends StatefulWidget {
  final String modo; // 'seguindo' ou 'ultimas'
  const Inicio({super.key, required this.modo});
  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int aba = 0;
  int recarga = 0;
  String? uf;
  List<Map<String, dynamic>> autores = [];
  Map<String, int> qtd = {};
  bool abrirCompor = false;
  final texto_ = TextEditingController();
  final fotosNovas = <Uint8List>[];
  bool publicando = false;

  @override
  void initState() {
    super.initState();
    pedidoCompor.addListener(_pedido);
    carregarBarra();
    carregarEstados();
    carregarMeu();
    limparAoVivo();
  }

  @override
  void dispose() { pedidoCompor.removeListener(_pedido); super.dispose(); }

  void _pedido() {
    final v = pedidoCompor.value;
    if (v == 0 || !mounted) return;
    if (v == 4) { pedidoCompor.value = 0; _menuPostar(); return; }
    if (v == 3) {
      if (widget.modo != 'seguindo') return;
      pedidoCompor.value = 0;
      setState(() { abrirCompor = false; aba = 2; recarga++; });
      return;
    }
    pedidoCompor.value = 0;
    setState(() { abrirCompor = true; aba = 0; });
    if (v == 2) anexar();
  }

  Map<String, dynamic>? eu_;
  bool tenhoAoVivo = false;

  Future<void> carregarMeu() async {
    try {
      final id = sb.auth.currentUser!.id;
      eu_ = await sb.from('perfis').select('apelido, tipo, foto_perfil').eq('id', id).maybeSingle();
      final l = await sb.rpc('aovivo_de', params: {'p_autor': id});
      tenhoAoVivo = l is List && l.isNotEmpty;
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Widget get _meuStory => GestureDetector(
        onTap: () async {
          if (tenhoAoVivo) {
            final id = sb.auth.currentUser!.id;
            sb.rpc('marcar_visto', params: {'p_chave': 'aovivo'}).then((_) => carregarNotif(), onError: (_) {});
            await Navigator.push(context, MaterialPageRoute(builder: (_) => VerAoVivo(autor: {'autor': id, 'apelido': eu_?['apelido'] ?? '', 'tipo': eu_?['tipo'], 'foto_perfil': eu_?['foto_perfil'], 'eu': true})));
          } else {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaPostarAoVivo()));
          }
          carregarMeu(); carregarBarra();
        },
        child: Container(
          width: 66, margin: const EdgeInsets.only(right: 8),
          child: Column(children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: tenhoAoVivo ? ouro : linha, width: 2)),
                child: Avatar(caminho: eu_?['foto_perfil'] as String?, apelido: '${eu_?['apelido'] ?? ''}', tam: 50, emoji: eu_?['tipo'] == 'casal' ? '💑' : eu_?['tipo'] == 'solteira' ? '👩' : '👨'),
              ),
              Positioned(right: -2, bottom: -2, child: GestureDetector(
                onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaPostarAoVivo())); carregarMeu(); carregarBarra(); },
                child: const CircleAvatar(radius: 10, backgroundColor: ouro, child: Icon(Icons.add, size: 14, color: Color(0xFF1B1408))),
              )),
              Positioned(right: 0, top: -4, child: ValueListenableBuilder<Map<String, int>>(valueListenable: notif, builder: (_, n, __) { final t = bolinhaTxt(n['aovivo']); return t.isEmpty ? const SizedBox.shrink() : Selo(t); })),
            ]),
            const SizedBox(height: 3),
            const Text('Meu', maxLines: 1, style: TextStyle(fontSize: 11)),
          ]),
        ),
      );

  Future<void> carregarBarra() async {
    try {
      final r = await sb.rpc('aovivo_barra', params: {'p_uf': uf, 'p_limite': 40, 'p_pular': 0});
      final l = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (mounted) setState(() => autores = l);
    } catch (_) {}
  }

  Future<void> carregarEstados() async {
    try {
      final r = await sb.rpc('aovivo_estados');
      final m = <String, int>{};
      for (final e in (r as List)) { m['${e['uf']}'] = (e['qtd'] as num).toInt(); }
      if (mounted) setState(() => qtd = m);
    } catch (_) {}
  }

  Future<void> anexar() async {
    if (fotosNovas.length >= 4) { aviso(context, 'No máximo 4 fotos por publicação.'); return; }
    final b = await escolherFoto(context);
    if (b != null && mounted) setState(() { fotosNovas.add(b); abrirCompor = true; });
  }

  Future<void> publicar() async {
    final t = texto_.text.trim();
    if ((t.isEmpty && fotosNovas.isEmpty) || publicando) return;
    setState(() => publicando = true);
    final caminhos = <String>[];
    try {
      for (final b in fotosNovas) { caminhos.add(await subirFoto(b, album: 'post', prefixo: 'post-')); }
      await sb.from('posts').insert({'autor': sb.auth.currentUser!.id, 'texto': t.isEmpty ? null : t, 'fotos': caminhos});
      texto_.clear();
      fotosNovas.clear();
      FocusManager.instance.primaryFocus?.unfocus();
      if (mounted) setState(() { abrirCompor = false; recarga++; });
    } catch (_) {
      await apagarFotosEnviadas(caminhos);
      if (mounted) aviso(context, 'Não foi possível publicar. Tente de novo.');
    }
    if (mounted) setState(() => publicando = false);
  }

  Widget _botao(String t, VoidCallback f) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: InkWell(
            onTap: f,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
              child: Text(t, style: const TextStyle(fontSize: 12.5)),
            ),
          ),
        ),
      );

  Widget _aba(String t, int i) => Expanded(
        child: InkWell(
          onTap: () => setState(() => aba = i),
          child: Container(
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == i ? ouro : linha, width: aba == i ? 2 : 1))),
            child: Text(t, style: TextStyle(color: aba == i ? ouro : suave, fontWeight: aba == i ? FontWeight.w700 : FontWeight.w500)),
          ),
        ),
      );

  Widget _story(Map<String, dynamic> a) {
    final novo = (a['nao_vistos'] ?? 0) is num && (a['nao_vistos'] as num) > 0;
    return GestureDetector(
      onTap: () async {
        if ('${a['autor']}' == sb.auth.currentUser!.id) { sb.rpc('marcar_visto', params: {'p_chave': 'aovivo'}).then((_) => carregarNotif(), onError: (_) {}); }
        await Navigator.push(context, MaterialPageRoute(builder: (_) => VerAoVivo(autor: a)));
        carregarBarra();
      },
      child: Container(
        width: 66,
        margin: const EdgeInsets.only(right: 8),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: novo ? const Color(0xFF51B36A) : const Color(0xFF8A8A8A), width: 2)),
            child: Avatar(caminho: a['foto_perfil'] as String?, apelido: '${a['apelido']}', tam: 50),
          ),
          const SizedBox(height: 3),
          Text('${a['apelido']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
        ]),
      ),
    );
  }

  Widget get _aoVivo {
    final total = qtd.values.fold<int>(0, (a, b) => a + b);
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('CL Ao Vivo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const Spacer(),
          DropdownButton<String?>(
            value: uf,
            dropdownColor: cartao2,
            underline: const SizedBox(),
            isDense: true,
            items: [
              DropdownMenuItem<String?>(value: null, child: Text('todos estados ($total)', style: const TextStyle(fontSize: 13))),
              for (final u in _ufs) DropdownMenuItem<String?>(value: u, child: Text('$u (${qtd[u] ?? 0})', style: const TextStyle(fontSize: 13))),
            ],
            onChanged: (v) { setState(() => uf = v); carregarBarra(); },
          ),
        ]),
        const SizedBox(height: 6),
        SizedBox(
          height: 88,
          child: autores.isEmpty
              ? ListView(scrollDirection: Axis.horizontal, children: [_meuStory, const Padding(padding: EdgeInsets.only(left: 10, top: 24), child: Text('Ninguém mais no Ao Vivo agora.', style: TextStyle(color: suave, fontSize: 12)))])
              : ListView(scrollDirection: Axis.horizontal, children: [_meuStory, ...autores.map(_story)]),
        ),
      ]),
    );
  }

  Widget get _compor => Container(
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('🚫 Proibido rosto à mostra nas fotos (nem olho, nariz ou boca). Ao escolher a foto, o app procura os rostos e esconde; você confere antes de publicar.', style: TextStyle(color: suave, fontSize: 12)),
          const SizedBox(height: 8),
          TextField(controller: texto_, maxLength: 2000, minLines: 2, maxLines: 5, decoration: const InputDecoration(hintText: 'O que vocês querem compartilhar?', counterText: '')),
          if (fotosNovas.isNotEmpty)
            SizedBox(
              height: 76,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (var i = 0; i < fotosNovas.length; i++)
                  Stack(children: [
                    Padding(padding: const EdgeInsets.only(top: 8, right: 8), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: reinv(Image.memory(fotosNovas[i], width: 64, height: 64, fit: BoxFit.cover)))),
                    Positioned(right: 0, top: 0, child: GestureDetector(onTap: () => setState(() => fotosNovas.removeAt(i)), child: const CircleAvatar(radius: 10, backgroundColor: erro, child: Icon(Icons.close, size: 12, color: Colors.white)))),
                  ]),
              ]),
            ),
          const SizedBox(height: 8),
          Row(children: [
            OutlinedButton.icon(onPressed: publicando ? null : anexar, icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: const Text('Foto (até 4)')),
            const Spacer(),
            TextButton(onPressed: () => setState(() => abrirCompor = false), child: const Text('Fechar', style: TextStyle(color: suave))),
            FilledButton(onPressed: publicando ? null : publicar, style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408)), child: Text(publicando ? '...' : 'Publicar')),
          ]),
        ]),
      );

  Future<void> _menuPostar() async {
    Widget op(String emoji, String t, String sub, String v, BuildContext c) => InkWell(
          onTap: () => Navigator.pop(c, v),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Column(children: [
              Text('$emoji  $t', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              Text(sub, style: const TextStyle(color: suave, fontSize: 12.5)),
            ]),
          ),
        );
    final v = await showDialog<String>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: cartao,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          op('✏️', 'Postar Texto', 'atualiza o Siga-me', 'texto', c),
          const Divider(height: 1, color: linha),
          op('🖼️', 'Postar Foto', 'atualiza o Fotolog Público', 'foto', c),
          const Divider(height: 1, color: linha),
          op('🎬', 'Postar Vídeo', 'atualiza o Fotolog Público', 'video', c),
          const Divider(height: 1, color: linha),
          op('🫣', 'Postar Rosto', 'atualiza o Álbum Privado', 'rosto', c),
          const Divider(height: 1, color: linha),
          TextButton(onPressed: () => Navigator.pop(c), child: const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('cancelar', style: TextStyle(fontSize: 16)))),
        ]),
      ),
    );
    if (v == null || !mounted) return;
    if (v == 'texto') { setState(() { abrirCompor = true; aba = 0; }); }
    else if (v == 'foto') { setState(() { abrirCompor = true; aba = 0; }); anexar(); }
    else if (v == 'video') { launchUrl(Uri.parse('https://comunidadeliberal.com.br/inicio.html'), mode: LaunchMode.externalApplication); }
    else if (v == 'rosto') { Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaMeusAlbuns())); }
  }

  Widget _tabTopo(String rot, bool sel, VoidCallback f) => Expanded(child: InkWell(
        onTap: f,
        child: Container(
          height: 46, alignment: Alignment.center,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: sel ? ouro : Colors.transparent, width: 3))),
          child: Text(rot, style: TextStyle(fontSize: 15, color: sel ? texto : suave, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
        ),
      ));

  Widget get _cabecalho => Column(children: [
        _aoVivo,
        if (widget.modo != 'ultimas')
          Container(
            margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
            child: Row(children: [
              _tabTopo('≡  Siga-me', true, () {}),
              _tabTopo('★  Ranking', false, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Ranking()))),
              InkWell(
                onTap: _menuPostar,
                child: Container(width: 62, height: 46, alignment: Alignment.center, decoration: const BoxDecoration(border: Border(left: BorderSide(color: linha))), child: const Icon(Icons.add, size: 26)),
              ),
            ]),
          ),
        if (widget.modo == 'ultimas')
          Padding(
            padding: const EdgeInsets.fromLTRB(5, 0, 5, 8),
            child: Row(children: [
              _botao('✏️ Texto', () => setState(() => abrirCompor = !abrirCompor)),
              _botao('🖼️ Foto', anexar),
              _botao('📍 Check-in', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaCheckin()))),
            ]),
          ),
        if (abrirCompor) _compor,
        if (widget.modo == 'ultimas')
          Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [_aba('📷 Fotolog', 0), _aba('🆕 Perfis', 1), _aba('🟢 Acessos', 2)])),
      ]);

  @override
  Widget build(BuildContext context) {
    if (widget.modo == 'ultimas' && aba != 0) {
      return ListView(children: [_cabecalho, GradePerfis(key: ValueKey('gp$aba'), lista: aba == 1 ? 'novos' : 'acessos')]);
    }
    if (aba == 2) {
      return ListView(children: [_cabecalho, const Atividades()]);
    }
    return Feed(
      key: ValueKey('${widget.modo}-$aba-$recarga'),
      modo: aba == 1 ? 'autor' : widget.modo,
      autor: aba == 1 ? sb.auth.currentUser!.id : null,
      topo: _cabecalho,
      vazio: aba == 1
          ? 'Você ainda não publicou nada. Use os botões Texto ou Foto.'
          : (widget.modo == 'ultimas' ? 'Ainda não há publicações.' : 'Aqui aparecem as publicações de quem você segue. Abra as "Últimas" na barra de baixo para conhecer membros e seguir.'),
    );
  }
}

class Atividades extends StatefulWidget {
  const Atividades({super.key});
  @override
  State<Atividades> createState() => _AtividadesState();
}

class _AtividadesState extends State<Atividades> {
  List<Map<String, dynamic>>? l;
  @override
  void initState() {
    super.initState();
    sb.rpc('marcar_visto', params: {'p_chave': 'fotolog'}).then((_) => carregarNotif(), onError: (_) {});
    sb.rpc('minhas_atividades', params: {'p_limite': 50}).then((r) {
      if (mounted) setState(() => l = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList());
    }, onError: (_) { if (mounted) setState(() => l = []); });
  }

  @override
  Widget build(BuildContext context) {
    if (l == null) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: ouro)));
    if (l!.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Text('Quando alguém curtir, comentar ou começar a seguir vocês, aparece aqui.', style: TextStyle(color: suave)));
    const txt = {'curtiu': 'curtiu sua publicação ❤️', 'comentou': 'comentou sua publicação 💬', 'seguiu': 'começou a seguir vocês ➕'};
    return Column(children: [
      for (final a in l!)
        ListTile(
          onTap: () { if (a['quem'] != null) Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${a['quem']}'))); },
          title: Text('${a['apelido'] ?? ''} ${txt[a['tipo']] ?? ''}'),
          subtitle: Text(tempo(a['quando'] as String?), style: const TextStyle(color: suave, fontSize: 12)),
        ),
    ]);
  }
}


/// Últimas > Perfis (membros novos, com selo NOVO) e Acessos (quem entrou por último).
class GradePerfis extends StatefulWidget {
  final String lista; // 'novos' ou 'acessos'
  const GradePerfis({super.key, required this.lista});
  @override
  State<GradePerfis> createState() => _GradePerfisState();
}

class _GradePerfisState extends State<GradePerfis> {
  String tipo = '';
  bool carregando = true, erro = false;
  List<Map<String, dynamic>> dados = [];

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = false; });
    try {
      final r = await sb.rpc('ultimas_perfis', params: {'p_lista': widget.lista, 'p_tipo': tipo.isEmpty ? null : tipo, 'p_uf': null});
      dados = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) { erro = true; }
    if (mounted) setState(() => carregando = false);
  }

  Widget _filtro(String t, String v) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(t), selected: tipo == v, onSelected: (_) { tipo = v; carregar(); }, selectedColor: const Color(0x33D6B26E), side: BorderSide(color: tipo == v ? ouro : linha), backgroundColor: cartao),
      );

  @override
  Widget build(BuildContext context) {
    final filtros = SizedBox(
      height: 44,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
        _filtro('Todos', ''), _filtro('Casais', 'casal'), _filtro('Homens', 'solteiro'), _filtro('Mulheres', 'solteira'),
      ]),
    );
    if (carregando) return Column(children: [filtros, const Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator(color: ouro))]);
    if (erro || dados.isEmpty) return Column(children: [filtros, Padding(padding: const EdgeInsets.all(30), child: Text(erro ? 'Não foi possível carregar.' : 'Ninguém por aqui ainda.', style: const TextStyle(color: suave)))]);
    return Column(children: [
      filtros,
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(8),
        itemCount: dados.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.72),
        itemBuilder: (c, i) {
          final p = dados[i];
          final q = DateTime.tryParse('${p['quando'] ?? ''}');
          final novo = widget.lista == 'novos' && q != null && DateTime.now().toUtc().difference(q.toUtc()).inDays < 3;
          final foto = p['foto_perfil'] as String?;
          return InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['id']}'))),
            child: Container(
              decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
              padding: const EdgeInsets.all(6),
              child: Column(children: [
                Expanded(
                  child: Stack(children: [
                    Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: (foto == null || foto.isEmpty) ? Container(color: cartao2, alignment: Alignment.center, child: Text(p['tipo'] == 'casal' ? '💑' : (p['tipo'] == 'solteira' ? '👩' : '👨'), style: const TextStyle(fontSize: 28))) : SizedBox.expand(child: FotoProtegida(caminho: foto)))),
                    if (p['online'] == true) Positioned(right: 5, top: 5, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: const Color(0xFF51B36A), shape: BoxShape.circle, border: Border.all(color: cartao, width: 1.5)))),
                    if (novo) Positioned(left: 4, top: 4, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), decoration: BoxDecoration(color: const Color(0xFFE5484D), borderRadius: BorderRadius.circular(6)), child: const Text('NOVO', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)))),
                  ]),
                ),
                const SizedBox(height: 4),
                Text('${p['apelido']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                Text([p['uf'], p['cidade']].where((x) => x != null && '$x'.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 10.5)),
                Text((widget.lista == 'novos' ? 'entrou ' : '') + tempo('${p['quando'] ?? ''}'), maxLines: 1, style: const TextStyle(color: ouro, fontSize: 10)),
              ]),
            ),
          );
        },
      ),
    ]);
  }
}
