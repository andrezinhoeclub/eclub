// Fórum CL nativo (estilo CRS): Tópicos / Textos, Principais / outros, busca, regras, estatísticas, tópico com respostas, criar tópico.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'social.dart' show PerfilMembro;

Future<List<Map<String, dynamic>>> _lista(String nome, Map<String, dynamic> p) async {
  final r = await sb.rpc(nome, params: p);
  return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

String _dataHora(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '';
  String z(int n) => n.toString().padLeft(2, '0');
  return '${z(d.day)}/${z(d.month)}/${z(d.year % 100)} - ${z(d.hour)}:${z(d.minute)}h';
}

String _milhar(dynamic n) {
  final s = '${(n is num ? n.toInt() : int.tryParse('$n') ?? 0)}';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) { if (i > 0 && (s.length - i) % 3 == 0) b.write('.'); b.write(s[i]); }
  return b.toString();
}

class Forum extends StatefulWidget {
  const Forum({super.key});
  @override
  State<Forum> createState() => _ForumState();
}

class _ForumState extends State<Forum> {
  String aba = 'topicos', sub = 'principais';
  final busca = TextEditingController();
  final rolagem = ScrollController();
  List<Map<String, dynamic>> itens = [], textos = [];
  Map<String, dynamic> est = {};
  bool carregando = true, mostrarBusca = false, mostrarTopo = false;
  int limite = 20;
  String? erro;

  @override
  void initState() {
    super.initState();
    rolagem.addListener(() {
      final v = rolagem.hasClients && rolagem.offset > 400;
      if (v != mostrarTopo && mounted) setState(() => mostrarTopo = v);
    });
    carregar();
  }

  @override
  void dispose() { rolagem.dispose(); busca.dispose(); super.dispose(); }

  Future<void> carregar() async {
    setState(() { carregando = true; erro = null; limite = 20; });
    try {
      final e = await _lista('forum_estatisticas', {});
      est = e.isNotEmpty ? e.first : {};
      final q = busca.text.trim();
      if (aba == 'textos' && q.isEmpty) {
        textos = await _lista('forum_textos', {});
      } else {
        itens = await _lista('forum_topicos_lista', {'p_aba': sub, 'p_busca': q.isEmpty ? null : q});
      }
    } catch (_) { erro = 'Não foi possível carregar o Fórum.'; }
    if (mounted) setState(() => carregando = false);
  }

  Future<void> novo() async {
    if (!await liberadoParaCriar(context)) return;
    final minimo = (est['minimo'] as num?) ?? 0, minhas = (est['minhas'] as num?) ?? 0;
    if (minimo > 0 && minhas < minimo) {
      aviso(context, 'Para criar um tópico você precisa de $minimo respostas em tópicos existentes (você tem $minhas).');
      return;
    }
    final id = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => const NovoTopico()));
    if (id != null && mounted) { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaTopico(id: id))); carregar(); }
  }

  Widget _aba(String k, String t) => Expanded(
        child: InkWell(
          onTap: () { if (aba != k) { aba = k; carregar(); } },
          child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: aba == k ? ouro : linha, width: aba == k ? 2.5 : 1))), child: Text(t, style: TextStyle(fontSize: 15, color: aba == k ? texto : suave, fontWeight: aba == k ? FontWeight.w700 : FontWeight.w500))),
        ),
      );

  Widget _sub(String k, String t) => Expanded(
        child: InkWell(
          onTap: () { if (sub != k) { sub = k; carregar(); } },
          child: Container(height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: sub == k ? const Color(0x33D6B26E) : cartao, border: Border.all(color: sub == k ? ouro : linha)), child: Text(t, style: TextStyle(fontSize: 13.5, color: sub == k ? ouro : suave, fontWeight: FontWeight.w600))),
        ),
      );

  Widget _cartaoTopico(Map<String, dynamic> t) {
    final n = t['novas'] is num ? (t['novas'] as num).toInt() : (t['novas'] == true ? 1 : 0);
    return InkWell(
      onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaTopico(id: (t['id'] as num).toInt()))); carregar(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Row(children: [
          Avatar(caminho: t['foto_perfil'] as String?, apelido: '${t['apelido'] ?? '?'}'),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text('${t['fixo'] == true ? '📌 ' : ''}${t['favorito'] == true ? '⭐ ' : ''}${t['titulo']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: n > 0 ? FontWeight.w800 : FontWeight.w600))),
              if (n > 0) Container(margin: const EdgeInsets.only(left: 8), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: const Color(0xFFD0342C), borderRadius: BorderRadius.circular(5)), child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              const Icon(Icons.chat_bubble_outline, size: 13, color: suave),
              const SizedBox(width: 4),
              Flexible(child: Text('${_milhar(t['respostas'] ?? 0)} ${(t['respostas'] ?? 0) == 1 ? 'Resposta' : 'Respostas'} • ${_dataHora(t['ultima_em'] as String?)}${t['fechado'] == true ? ' • fechado' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 12))),
              const SizedBox(width: 4),
              const Icon(Icons.fast_rewind, size: 15, color: Color(0xFF2F9E44)),
            ]),
          ])),
        ]),
      ),
    );
  }

  Widget _cartaoTexto(Map<String, dynamic> p) => InkWell(
        onTap: p['autor'] == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['autor']}'))),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido'] ?? '?'}'),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['apelido'] ?? 'perfil removido'}${'${p['uf'] ?? ''}'.isNotEmpty ? ' . ${p['uf']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${_dataHora(p['criado_em'] as String?)}${(p['comentarios'] ?? 0) is num && (p['comentarios'] ?? 0) > 0 ? ' • ${p['comentarios']} comentários' : ''}', style: const TextStyle(color: suave, fontSize: 12)),
              const SizedBox(height: 4),
              Text('${p['texto'] ?? ''}', maxLines: 6, overflow: TextOverflow.ellipsis),
            ])),
          ]),
        ),
      );

  Widget _caixa(Widget filho) => Container(width: double.infinity, margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)), child: filho);

  @override
  Widget build(BuildContext context) {
    final emBusca = busca.text.trim().isNotEmpty;
    final mostrandoTextos = aba == 'textos' && !emBusca;
    final lista = mostrandoTextos ? textos : itens;
    final visiveis = lista.length > limite ? lista.sublist(0, limite) : lista;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        RefreshIndicator(
          color: ouro,
          onRefresh: carregar,
          child: ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(10, 8, 10, 24), children: [
            Row(children: [
              const Text('💬', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 8),
              const Expanded(child: Text('Fórum CL', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
              TextButton(onPressed: novo, child: const Text('Criar Tópico', style: TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: 14))),
            ]),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF3B6FA0), foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 44)),
              onPressed: () => setState(() => mostrarBusca = !mostrarBusca),
              child: const Text('Busca de Tópicos e Postagens', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (mostrarBusca || emBusca)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(controller: busca, onSubmitted: (_) => carregar(), textInputAction: TextInputAction.search, decoration: InputDecoration(hintText: 'Buscar no Fórum', prefixIcon: const Icon(Icons.search), isDense: true, suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: carregar))),
              ),
            const SizedBox(height: 6),
            Row(children: [_aba('topicos', 'Tópicos'), _aba('textos', 'Textos')]),
            if (!mostrandoTextos) Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [_sub('principais', 'Principais'), _sub('outros', 'outros'), _sub('meus', 'Meus')])),
            const SizedBox(height: 10),
            if (carregando) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: ouro)))
            else if (erro != null) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(erro!, style: const TextStyle(color: suave))))
            else ...[
              if (emBusca) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(itens.isEmpty ? 'Nada encontrado para "${busca.text.trim()}"' : '${itens.length} tópicos com "${busca.text.trim()}"', style: const TextStyle(color: suave, fontSize: 13))),
              if (lista.isEmpty && !emBusca) Padding(padding: const EdgeInsets.all(30), child: Text(mostrandoTextos ? 'Nenhuma publicação de texto ainda.' : sub == 'meus' ? 'Você ainda não participou de nenhum tópico.' : sub == 'outros' ? 'Nenhum tópico em outros.' : 'Nenhum tópico aqui ainda.', textAlign: TextAlign.center, style: const TextStyle(color: suave))),
              for (final t in visiveis) mostrandoTextos ? _cartaoTexto(t) : _cartaoTopico(t),
              if (lista.length > limite) InkWell(
                onTap: () => setState(() => limite += 20),
                child: Container(margin: const EdgeInsets.only(top: 2), padding: const EdgeInsets.all(14), alignment: Alignment.center, decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)), child: Text(mostrandoTextos ? 'mostrar mais textos...' : 'mostrar mais tópicos...', style: const TextStyle(color: texto, fontWeight: FontWeight.w600))),
              ),
            ],
            _caixa(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Sobre as abas:', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Na aba TÓPICOS estão os Tópicos de Debate do Fórum. Na aba TEXTOS estão as postagens de texto da comunidade.', style: TextStyle(color: suave, fontSize: 12.5)),
              const SizedBox(height: 10),
              const Text('Entre os Tópicos de Debate, na sub-aba PRINCIPAIS estão os tópicos mais debatidos e que você não ocultou. Na sub-aba OUTROS estão listados os menos debatidos e os que você ocultou.', style: TextStyle(color: suave, fontSize: 12.5)),
              const SizedBox(height: 10),
              const Text('Dentro de um Tópico de Debate, adicione como FAVORITO para fixá-lo na sub-aba PRINCIPAIS ou OCULTE para movê-lo para a sub-aba OUTROS.', style: TextStyle(color: suave, fontSize: 12.5)),
              const SizedBox(height: 10),
              InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaRegrasForum())), child: const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Regras do Fórum (clique aqui)', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)))),
            ])),
            if (est.isNotEmpty) _caixa(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Estatísticas do Fórum:', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text.rich(TextSpan(children: [const TextSpan(text: 'Tópicos Existentes: ', style: TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: '${_milhar(est['topicos'] ?? 0)} Tópicos Criados')]), style: const TextStyle(color: suave, fontSize: 12.5)),
              Text.rich(TextSpan(children: [const TextSpan(text: 'Postagens Existentes: ', style: TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: '${_milhar(est['respostas'] ?? 0)} Respostas')]), style: const TextStyle(color: suave, fontSize: 12.5)),
              Text.rich(TextSpan(children: [const TextSpan(text: 'Usuários com Postagens: ', style: TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: '${_milhar(est['foristas'] ?? 0)} Foristas')]), style: const TextStyle(color: suave, fontSize: 12.5)),
              if (est['minhas'] != null) Text('Suas respostas: ${est['minhas']}', style: const TextStyle(color: suave, fontSize: 12.5)),
            ])),
          ]),
        ),
        if (mostrarTopo) Positioned(top: 0, left: 0, right: 0, child: Material(color: cartao, elevation: 4, child: InkWell(
          onTap: () => rolagem.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Row(children: [
            const Text('💬', style: TextStyle(fontSize: 26)),
            const SizedBox(width: 10),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('FÓRUM CL', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              Text('Lista de Tópicos', style: TextStyle(color: suave, fontSize: 11.5)),
            ])),
            const Text('TOPO', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 12)),
            const Icon(Icons.keyboard_arrow_up, color: ouro),
          ])),
        ))),
      ]),
    );
  }
}

/// Regras de utilização do Fórum (texto adaptado para a Comunidade Liberal; o dono pode ajustar).
class TelaRegrasForum extends StatelessWidget {
  const TelaRegrasForum({super.key});

  static const _regras = [
    'É proibido postar imagens de crianças.',
    'É proibido postar número de telefone/WhatsApp, endereços de e-mail ou demais dados pessoais e contatos, sejam próprios ou de terceiros.',
    'É proibido reproduzir no Fórum recados e/ou comentários recebidos de forma pessoal e privada (recados, chat), assim como copiar o conteúdo do Fórum para outros lugares.',
    'É proibido se referir de forma preconceituosa, irônica ou discriminatória a pessoas ou grupos, quanto às suas opções, fantasias, propostas ou práticas sexuais, orientação sexual, classe econômica, estado civil, etnia, credo, posição política, cultura ou nível intelectual.',
    'É proibido postar comentários sem conteúdo ou que não agreguem ao debate, assim como chats estendidos.',
    'É proibida a prática de trolling, o comportamento hostil e insistente de desestabilizar as discussões, acabar com a proposta do tópico, expulsar, afastar ou inibir outros foristas.',
    'É proibida a prática de flood, a inundação do Fórum com tópicos ou postagens repetitivos, vazios, sem sentido ou sem relação com o assunto.',
    'É proibida a prática de flame, o comportamento agressivo de provocar conflitos, com mensagens deliberadamente ofensivas ou provocativas.',
    'É proibido debater no Fórum sobre denúncias, infrações, moderações, punições, decisões ou regras da Comunidade ou do Fórum. Se tiver algum assunto dessa natureza, procure a Administração no privado.',
    'É proibida a postagem de conteúdo de caráter eleitoral, político ou partidário, seja em texto, foto, vídeo ou qualquer outro meio, de forma direta, indireta ou por menção.',
  ];

  Widget _tit(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 4), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)));
  Widget _p(String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: const TextStyle(color: suave, fontSize: 14, height: 1.4)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('FÓRUM CL')),
        body: ListView(padding: const EdgeInsets.all(18), children: [
          const Text('REGRAS DE UTILIZAÇÃO DO FÓRUM', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 4),
          _p('O comportamento dos usuários perante seus iguais segue as regras de convivência da Comunidade.'),
          for (var i = 0; i < _regras.length; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('${i + 1}. ${_regras[i]}', style: const TextStyle(color: suave, fontSize: 14, height: 1.4))),
          const Divider(color: linha, height: 28),
          _tit('CRIAÇÃO DE NOVOS TÓPICOS'),
          _p('Não serão aceitos tópicos repetitivos, vazios, sem sentido, sem conteúdo ou sem propósito de debate, que infrinjam ou incitem a infração das regras, assim como os que tenham como tema perfis específicos, seja para promoção, autopromoção ou crítica.'),
          const Divider(color: linha, height: 28),
          _tit('POSTAGENS ANÔNIMAS'),
          _p('O Fórum da Comunidade não permite postagens anônimas.'),
          const Divider(color: linha, height: 28),
          _tit('MODERAÇÃO E PUNIÇÕES'),
          _p('Serão moderadas, a critério da Administração, as postagens que contenham conteúdo subliminar, ofensivo, constrangedor ou preconceituoso direcionado a qualquer perfil ou grupo.'),
          const Text('Punições previstas:', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          _p('a) Advertência\nb) Suspensão do Fórum por 1 dia\nc) Suspensão do Fórum por 7 dias\nd) Suspensão do Fórum por 14 dias\ne) Suspensão do Fórum por tempo indeterminado\nf) Banimento do Fórum e expulsão da Comunidade'),
          _p('A Administração pode, a qualquer tempo e a seu exclusivo critério, aplicar qualquer uma das punições previstas.'),
          const Divider(color: linha, height: 28),
          _tit('INFORMAÇÕES COMPLEMENTARES'),
          _p('As regras do Fórum poderão ser alteradas, a qualquer momento, a critério da Administração.'),
          _p('Toda e qualquer dúvida ou omissão contida nestas regras será dirimida pela Administração.'),
          _p('Estas regras valem a partir do momento da sua publicação no Fórum. Ao utilizar o Fórum você está sujeito a elas.'),
        ]),
      );
}

class NovoTopico extends StatefulWidget {
  const NovoTopico({super.key});
  @override
  State<NovoTopico> createState() => _NovoTopicoState();
}

class _NovoTopicoState extends State<NovoTopico> {
  final t = TextEditingController(), x = TextEditingController();
  bool ocupado = false;

  Future<void> publicar() async {
    if (t.text.trim().length < 5) { aviso(context, 'Escreva um título (pelo menos 5 letras).'); return; }
    if (x.text.trim().length < 10) { aviso(context, 'Escreva o texto (pelo menos 10 letras).'); return; }
    setState(() => ocupado = true);
    try {
      final id = await sb.rpc('forum_criar', params: {'p_titulo': t.text.trim(), 'p_texto': x.text.trim()});
      if (mounted) Navigator.pop(context, (id as num).toInt());
    } catch (e) {
      if (mounted) { aviso(context, 'Não foi possível publicar agora.'); setState(() => ocupado = false); }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Novo tópico')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          TextField(controller: t, maxLength: 120, decoration: const InputDecoration(hintText: 'Título')),
          const SizedBox(height: 8),
          TextField(controller: x, minLines: 6, maxLines: 12, decoration: const InputDecoration(hintText: 'Escreva o assunto. Sem nudez e sem menores.')),
          const SizedBox(height: 14),
          FilledButton(onPressed: ocupado ? null : publicar, child: Text(ocupado ? 'Publicando…' : 'Publicar')),
        ]),
      );
}

class TelaTopico extends StatefulWidget {
  final int id;
  const TelaTopico({super.key, required this.id});
  @override
  State<TelaTopico> createState() => _TelaTopicoState();
}

class _TelaTopicoState extends State<TelaTopico> {
  Map<String, dynamic>? t;
  List<Map<String, dynamic>> resp = [];
  bool carregando = true, enviando = false;
  final txt = TextEditingController();
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final r = await _lista('forum_topico', {'p_id': widget.id});
      t = r.isNotEmpty ? r.first : null;
      resp = await _lista('forum_respostas', {'p_topico': widget.id, 'p_depois': 0});
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> responder() async {
    final s = txt.text.trim();
    if (s.length < 2) return;
    setState(() => enviando = true);
    try {
      await sb.rpc('forum_responder', params: {'p_topico': widget.id, 'p_texto': s});
      txt.clear();
      await carregar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar a resposta.'); }
    if (mounted) setState(() => enviando = false);
  }

  Future<void> favoritar() async {
    final f = !(t!['favorito'] == true);
    try { await sb.rpc('forum_marcar', params: {'p_topico': widget.id, 'p_favorito': f, 'p_oculto': f ? false : null}); await carregar(); } catch (_) {}
  }

  Future<void> apagarResposta(int id) async {
    try { await sb.rpc('forum_apagar_resposta', params: {'p_id': id}); await carregar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível apagar.'); }
  }

  Future<void> bloquear(String autor, String nome) async {
    final ok = await confirmarBloqueio(context, nome);
    if (ok != true) return;
    try { await sb.from('bloqueios').insert({'quem': eu, 'bloqueado': autor}); if (mounted) { aviso(context, 'Perfil bloqueado.'); carregar(); } } catch (_) { if (mounted) aviso(context, 'Não foi possível bloquear.'); }
  }

  Future<void> denunciar(String nome, String texto) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(backgroundColor: cartao, title: const Text('Denunciar'), content: Text('Enviar à administração uma denúncia sobre o conteúdo de $nome neste tópico? Quem escreveu não saberá quem denunciou.', style: const TextStyle(color: suave)), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Denunciar'))]));
    if (ok != true) return;
    final trecho = texto.length > 300 ? texto.substring(0, 300) : texto;
    try { await sb.rpc('abrir_chamado', params: {'p_assunto': 'Denúncia de perfil ou golpe', 'p_texto': 'Denúncia no Fórum. Tópico #${widget.id}. Perfil: $nome. Trecho: $trecho'}); if (mounted) aviso(context, 'Denúncia enviada. Obrigado por cuidar da comunidade.'); } catch (_) { if (mounted) aviso(context, 'Não foi possível denunciar agora.'); }
  }

  Widget bolha(Map<String, dynamic> r, {bool abertura = false}) {
    final autor = r['autor'] as String?;
    final nome = '${r['apelido'] ?? 'perfil removido'}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: abertura ? cartao2 : cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(caminho: r['foto_perfil'] as String?, apelido: nome, tam: 32),
          const SizedBox(width: 8),
          Expanded(child: Text('$nome${r['uf'] != null ? ' . ${r['uf']}' : ''}  ·  ${tempo(r['criado_em'] as String?)}', style: const TextStyle(color: suave, fontSize: 12))),
          if (autor != null && autor != eu)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, size: 18, color: suave),
              onSelected: (v) => v == 'd' ? denunciar(nome, '${r['texto'] ?? r['conteudo'] ?? ''}') : bloquear(autor, nome),
              itemBuilder: (_) => const [PopupMenuItem(value: 'd', child: Text('Denunciar à administração')), PopupMenuItem(value: 'b', child: Text('Bloquear este perfil'))],
            ),
        ]),
        const SizedBox(height: 6),
        Text('${r['texto'] ?? ''}'),
        if (!abertura && r['posso_apagar'] == true)
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => apagarResposta((r['id'] as num).toInt()), child: const Text('apagar', style: TextStyle(color: suave, fontSize: 12)))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = t;
    final fechado = d?['fechado'] == true && d?['sou_admin'] != true;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('Fórum CL'), actions: [
        if (d != null) IconButton(onPressed: favoritar, icon: Icon(d['favorito'] == true ? Icons.star : Icons.star_border, color: ouro), tooltip: 'Favorito'),
      ]),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : d == null
              ? const Center(child: Text('Tópico não encontrado.', style: TextStyle(color: suave)))
              : Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.all(12), children: [
                      Text('${d['fixo'] == true ? '📌 ' : ''}${d['titulo']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      bolha(d, abertura: true),
                      Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('${resp.length} ${resp.length == 1 ? 'resposta' : 'respostas'}', style: const TextStyle(color: ouro))),
                      if (d['fechado'] == true) const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('🔒 Tópico fechado pela administração.', style: TextStyle(color: suave))),
                      for (final r in resp) bolha(r),
                    ]),
                  ),
                  if (!fechado)
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                        child: Row(children: [
                          Expanded(child: TextField(controller: txt, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Sua resposta', isDense: true))),
                          IconButton(onPressed: enviando ? null : responder, icon: const Icon(Icons.send, color: ouro)),
                        ]),
                      ),
                    ),
                ]),
    );
  }
}
