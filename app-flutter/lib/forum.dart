// Fórum CL nativo (layout da comunidade): Tópicos / Textos, Principais / outros, busca, regras, estatísticas, tópico com respostas, criar tópico.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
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

String _msgErro(Object e, String padrao) {
  if (e is PostgrestException && e.message.isNotEmpty && !e.message.contains('function') && !e.message.contains('schema cache')) return e.message;
  return padrao;
}

String _dataLonga(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '';
  String z(int n) => n.toString().padLeft(2, '0');
  return '${z(d.day)}/${z(d.month)}/${d.year} às ${z(d.hour)}:${z(d.minute)}h';
}

class _TelaTopicoState extends State<TelaTopico> {
  static const _por = 20;
  Map<String, dynamic>? t;
  List<Map<String, dynamic>> resp = [];
  bool carregando = true, abrirTexto = false, mostrarTopo = false, primeira = true;
  int pagina = 0;
  final rolagem = ScrollController();
  final eu = sb.auth.currentUser!.id;

  int get paginas => resp.isEmpty ? 1 : ((resp.length + _por - 1) ~/ _por);

  @override
  void initState() {
    super.initState();
    rolagem.addListener(() {
      final v = rolagem.hasClients && rolagem.offset > 420;
      if (v != mostrarTopo && mounted) setState(() => mostrarTopo = v);
    });
    carregar();
  }

  @override
  void dispose() { rolagem.dispose(); super.dispose(); }

  Future<void> carregar({bool irFim = false}) async {
    try {
      final r = await _lista('forum_topico', {'p_id': widget.id});
      t = r.isNotEmpty ? r.first : null;
      try {
        resp = await _lista('forum_respostas2', {'p_topico': widget.id, 'p_depois': 0});
      } catch (_) {
        resp = await _lista('forum_respostas', {'p_topico': widget.id, 'p_depois': 0});
      }
      if (primeira || irFim) { pagina = paginas - 1; primeira = false; }
      if (pagina > paginas - 1) pagina = paginas - 1;
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  void _ir(int p) {
    setState(() => pagina = p.clamp(0, paginas - 1));
    if (rolagem.hasClients) rolagem.jumpTo(0);
  }

  Future<void> abrirResposta({Map<String, dynamic>? alvo}) async {
    final c = TextEditingController();
    final nomeAlvo = alvo == null ? null : '${alvo['apelido'] ?? 'perfil removido'}';
    final s = await showModalBottomSheet<String>(
      context: context, isScrollControlled: true, backgroundColor: cartao,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(14, 14, 14, MediaQuery.of(ctx).viewInsets.bottom + 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(alvo == null ? 'Responder ao tópico' : 'Respondendo à postagem de $nomeAlvo', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
          if (alvo != null) Container(
            width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: cartao2, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)),
            child: Text('${alvo['texto'] ?? ''}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontStyle: FontStyle.italic, fontSize: 13)),
          ),
          const SizedBox(height: 10),
          TextField(controller: c, autofocus: true, minLines: 3, maxLines: 8, maxLength: 4000, decoration: const InputDecoration(hintText: 'Sua resposta', border: OutlineInputBorder())),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Responder')),
          ]),
        ]),
      ),
    );
    if (s == null || s.length < 2) return;
    try {
      try {
        await sb.rpc('forum_responder2', params: {'p_topico': widget.id, 'p_texto': s, 'p_resposta_a': alvo?['id']});
      } catch (e) {
        final m = '$e';
        if (alvo == null && (m.contains('forum_responder2') || m.contains('PGRST202'))) {
          await sb.rpc('forum_responder', params: {'p_topico': widget.id, 'p_texto': s});
        } else { rethrow; }
      }
      await carregar(irFim: true);
      if (mounted && rolagem.hasClients) rolagem.jumpTo(0);
    } catch (e) { if (mounted) aviso(context, _msgErro(e, 'Não foi possível enviar a resposta.')); }
  }

  Future<void> marcar({bool? favorito, bool? oculto, String? ok}) async {
    try { await sb.rpc('forum_marcar', params: {'p_topico': widget.id, 'p_favorito': favorito, 'p_oculto': oculto}); if (ok != null && mounted) aviso(context, ok); await carregar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível agora.'); }
  }

  Future<void> votar(Map<String, dynamic> r, int v) async {
    try {
      final x = await sb.rpc('forum_votar', params: {'p_post': r['id'], 'p_voto': v});
      final l = x is List && x.isNotEmpty ? x.first : x;
      if (l is Map && mounted) setState(() { r['concordo'] = l['concordo']; r['discordo'] = l['discordo']; r['meu_voto'] = l['meu_voto']; });
    } catch (e) { if (mounted) aviso(context, _msgErro(e, 'Não foi possível registrar agora.')); }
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

  static const _azul = Color(0xFF4A8FD8), _rosa = Color(0xFFE0457B), _roxo = Color(0xFFB04BC8);

  List<InlineSpan> _sexos(Object? tipo, Object? s1, Object? s2) => [
        for (final s in [s1, if ('$tipo' == 'casal') s2]) if (s != null) TextSpan(text: '$s' == 'M' ? '♂ ' : '♀ ', style: TextStyle(color: '$s' == 'M' ? _azul : _rosa, fontWeight: FontWeight.w700)),
      ];

  Color _corNome(Object? tipo) => '$tipo' == 'solteiro' ? _azul : '$tipo' == 'solteira' ? _roxo : suave;

  Widget _post(Map<String, dynamic> r) {
    final autor = r['autor'] as String?;
    final nome = '${r['apelido'] ?? 'perfil removido'}';
    final uf = '${r['uf'] ?? ''}'.trim();
    final tem = r['resposta_a'] != null && r['cit_texto'] != null;
    final meu = r['meu_voto'] is num ? (r['meu_voto'] as num).toInt() : 0;
    final conc = r['concordo'] is num ? (r['concordo'] as num).toInt() : 0;
    final disc = r['discordo'] is num ? (r['discordo'] as num).toInt() : 0;
    final cuf = '${r['cit_uf'] ?? ''}'.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            onTap: autor == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: autor))),
            child: Stack(children: [
              Avatar(caminho: r['foto_perfil'] as String?, apelido: nome, tam: 54),
              if (r['online'] == true) Positioned(bottom: 0, left: 0, child: Container(width: 13, height: 13, decoration: BoxDecoration(color: const Color(0xFF2F9E44), shape: BoxShape.circle, border: Border.all(color: cartao, width: 2)))),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [..._sexos(r['tipo'], r['sexo_1'], r['sexo_2']), TextSpan(text: nome, style: TextStyle(color: _corNome(r['tipo']), fontWeight: FontWeight.w700)), if (uf.isNotEmpty) TextSpan(text: ' . $uf', style: TextStyle(color: _corNome(r['tipo']), fontWeight: FontWeight.w600, fontSize: 14))]), style: const TextStyle(fontSize: 16.5)),
            const SizedBox(height: 2),
            Text('${r['topicos_autor'] ?? 0} ${(r['topicos_autor'] ?? 0) == 1 ? 'Tópico' : 'Tópicos'} • ${_milhar(r['posts_autor'] ?? 0)} Postagens', style: const TextStyle(color: suave, fontSize: 13)),
          ])),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 18, color: suave),
            onSelected: (v) {
              if (v == 'd') { denunciar(nome, '${r['texto'] ?? ''}'); }
              else if (v == 'b') { bloquear(autor!, nome); }
              else if (v == 'a') { apagarResposta((r['id'] as num).toInt()); }
            },
            itemBuilder: (_) => [
              if (autor != null && autor != eu) const PopupMenuItem(value: 'd', child: Text('Denunciar à administração')),
              if (autor != null && autor != eu) const PopupMenuItem(value: 'b', child: Text('Bloquear este perfil')),
              if (r['posso_apagar'] == true) const PopupMenuItem(value: 'a', child: Text('Apagar esta resposta')),
            ],
          ),
        ]),
        if (tem) Container(
          width: double.infinity, margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: cartao2, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('em resposta à postagem de', style: TextStyle(color: suave, fontSize: 12)),
            Text.rich(TextSpan(children: [..._sexos(r['cit_tipo'], r['cit_sexo_1'], r['cit_sexo_2']), TextSpan(text: '${r['cit_apelido'] ?? 'perfil removido'}', style: TextStyle(color: _corNome(r['cit_tipo']), fontWeight: FontWeight.w700)), if (cuf.isNotEmpty) TextSpan(text: ' . $cuf', style: TextStyle(color: _corNome(r['cit_tipo']), fontWeight: FontWeight.w600, fontSize: 13))]), style: const TextStyle(fontSize: 14.5)),
            const SizedBox(height: 4),
            Text('${r['cit_texto']}', maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontStyle: FontStyle.italic, fontSize: 13.5)),
            const SizedBox(height: 4),
            Text('postado em ${_dataLonga(r['cit_em'] as String?)} .', style: const TextStyle(color: suave, fontSize: 11.5)),
          ]),
        ),
        const SizedBox(height: 10),
        Text('${r['texto'] ?? ''}', style: const TextStyle(fontSize: 15.5, height: 1.35)),
        const SizedBox(height: 8),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Postado em ${_dataLonga(r['criado_em'] as String?)} . ', style: const TextStyle(color: suave, fontSize: 12)),
          if (!(t?['fechado'] == true && t?['sou_admin'] != true)) InkWell(onTap: () => abrirResposta(alvo: r), child: const Text('Responder', style: TextStyle(color: ouro, fontSize: 12.5, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          _voto('Concordo', conc, meu == 1, Icons.thumb_up_alt_outlined, const Color(0xFF2F9E44), () => votar(r, 1)),
          Container(width: 1, height: 22, color: linha, margin: const EdgeInsets.symmetric(horizontal: 6)),
          _voto('Discordo', disc, meu == -1, Icons.thumb_down_alt_outlined, const Color(0xFFD0342C), () => votar(r, -1)),
        ]),
      ]),
    );
  }

  Widget _voto(String rot, int n, bool ativo, IconData ic, Color cor, VoidCallback f) => InkWell(
        onTap: f,
        borderRadius: BorderRadius.circular(8),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Row(children: [
          Icon(ic, size: 20, color: cor),
          const SizedBox(width: 6),
          Text(rot, style: TextStyle(color: cor, fontWeight: ativo ? FontWeight.w900 : FontWeight.w700, fontSize: 14.5, decoration: ativo ? TextDecoration.underline : null)),
          if (n > 0) Container(margin: const EdgeInsets.only(left: 6), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(5)), child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800))),
        ])),
      );

  Widget _controles(bool fechado) => Container(
        margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Row(children: [
          if (!fechado) FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF3B6FA0), foregroundColor: Colors.white, minimumSize: const Size(0, 38)), onPressed: () => abrirResposta(), child: const Text('Responder', style: TextStyle(fontWeight: FontWeight.w700))),
          const Spacer(),
          IconButton(visualDensity: VisualDensity.compact, onPressed: pagina > 0 ? () => _ir(0) : null, icon: const Icon(Icons.first_page)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: pagina > 0 ? () => _ir(pagina - 1) : null, icon: const Icon(Icons.chevron_left)),
          Text('pág. ${pagina + 1} de $paginas', style: const TextStyle(color: suave, fontSize: 13)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: pagina < paginas - 1 ? () => _ir(pagina + 1) : null, icon: const Icon(Icons.chevron_right)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: pagina < paginas - 1 ? () => _ir(paginas - 1) : null, icon: const Icon(Icons.last_page)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = t;
    final fechado = d?['fechado'] == true && d?['sou_admin'] != true;
    final ini = pagina * _por;
    final visiveis = resp.length <= ini ? <Map<String, dynamic>>[] : resp.sublist(ini, (ini + _por) > resp.length ? resp.length : ini + _por);
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('TÓPICO DO FÓRUM')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : d == null
              ? const Center(child: Text('Tópico não encontrado.', style: TextStyle(color: suave)))
              : Stack(children: [
                  RefreshIndicator(
                    color: ouro,
                    onRefresh: carregar,
                    child: ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(10, 10, 10, 24), children: [
                      InkWell(
                        onTap: () => setState(() => abrirTexto = !abrirTexto),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              const Text('💬', style: TextStyle(fontSize: 22)),
                              const SizedBox(width: 10),
                              Expanded(child: Text('${d['fixo'] == true ? '📌 ' : ''}${d['titulo']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
                              Icon(abrirTexto ? Icons.expand_less : Icons.expand_more, color: suave),
                            ]),
                            if (abrirTexto) ...[
                              const SizedBox(height: 10),
                              Text('${d['apelido'] ?? 'perfil removido'}${'${d['uf'] ?? ''}'.isNotEmpty ? ' . ${d['uf']}' : ''} • ${_dataLonga(d['criado_em'] as String?)}', style: const TextStyle(color: suave, fontSize: 12)),
                              const SizedBox(height: 6),
                              Text('${d['texto'] ?? ''}', style: const TextStyle(fontSize: 15, height: 1.35)),
                            ],
                          ]),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
                        child: Column(children: [
                          ListTile(dense: true, leading: Icon(d['favorito'] == true ? Icons.star : Icons.star_border, color: ouro), title: Text(d['favorito'] == true ? 'Remover dos Favoritos' : 'Adicionar aos Favoritos'), onTap: () => marcar(favorito: !(d['favorito'] == true), oculto: d['favorito'] == true ? null : false, ok: d['favorito'] == true ? 'Removido dos favoritos' : 'Adicionado aos favoritos')),
                          ListTile(dense: true, leading: Icon(Icons.block, color: d['oculto'] == true ? suave : erro), title: Text(d['oculto'] == true ? 'Reexibir Tópico' : 'Ocultar Tópico'), onTap: () => marcar(favorito: d['oculto'] == true ? null : false, oculto: !(d['oculto'] == true), ok: d['oculto'] == true ? 'Tópico volta para Principais' : 'Tópico movido para outros')),
                        ]),
                      ),
                      if (d['fechado'] == true) const Padding(padding: EdgeInsets.only(top: 8), child: Text('🔒 Tópico fechado pela administração.', style: TextStyle(color: suave))),
                      _controles(fechado),
                      if (visiveis.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('Ainda não há respostas. Seja o primeiro a responder!', textAlign: TextAlign.center, style: TextStyle(color: suave))),
                      for (final r in visiveis) _post(r),
                      if (visiveis.isNotEmpty) _controles(fechado),
                    ]),
                  ),
                  if (mostrarTopo) Positioned(top: 0, left: 0, right: 0, child: Material(color: cartao, elevation: 4, child: InkWell(
                    onTap: () => rolagem.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Row(children: [
                      const Text('💬', style: TextStyle(fontSize: 24)),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${d['titulo']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        Text('Página ${pagina + 1} de $paginas', style: const TextStyle(color: suave, fontSize: 11.5)),
                      ])),
                      const Text('TOPO', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 12)),
                      const Icon(Icons.keyboard_arrow_up, color: ouro),
                    ])),
                  ))),
                ]),
    );
  }
}
