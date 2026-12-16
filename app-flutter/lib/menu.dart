// Menu ☰: perfil, busca de ferramentas e atalhos organizados em seções.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'aovivo.dart';
import 'casca.dart';
import 'checkin.dart';
import 'chat.dart';
import 'casas.dart';
import 'planos.dart';
import 'regras.dart' show perguntarQuem;
import 'comum.dart';
import 'conta.dart';
import 'editar.dart';
import 'social.dart';
import 'avaliacao.dart';
import 'eventos.dart';
import 'barras.dart';
import 'busca.dart';
import 'inicio.dart';
import 'lugares.dart';
import 'albuns.dart';
import 'ranking.dart';

class _Item {
  final IconData icone;
  final String nome;
  final VoidCallback acao;
  final String? chave;
  final bool mais; // fica atrás de "mostrar mais ferramentas…" (como no APK)
  _Item(this.icone, this.nome, this.acao, {this.chave, this.mais = false});
}

class TelaMenu extends StatefulWidget {
  final void Function(int) irAba;
  const TelaMenu({super.key, required this.irAba});
  @override
  State<TelaMenu> createState() => _TelaMenuState();
}

class _TelaMenuState extends State<TelaMenu> {
  Map<String, dynamic>? p;
  String busca = '';
  List<Map<String, dynamic>> casas = [];
  Map<String, dynamic>? ass;
  String? quem;
  bool maisAberto = false;

  @override
  void initState() {
    super.initState();
    sb.rpc('minhas_casas').then((r) { if (mounted && r is List && r.isNotEmpty) setState(() => casas = r.map((e) => Map<String, dynamic>.from(e as Map)).toList()); }, onError: (_) {});
    sb.rpc('estado_sessao').then((r) { final l = (r is List && r.isNotEmpty) ? r.first : r; if (mounted && l is Map) setState(() => quem = l['quem'] as String?); }, onError: (_) {});
    sb.rpc('minha_assinatura').then((r) { final l = (r is List && r.isNotEmpty) ? r.first : r; if (mounted && l is Map) setState(() => ass = Map<String, dynamic>.from(l)); }, onError: (_) {});
    sb.from('perfis').select('apelido, cidade, uf, foto_perfil, tipo').eq('id', sb.auth.currentUser!.id).maybeSingle().then((r) { if (mounted) setState(() => p = r); });
  }

  void _casas() {}
  void _abrir(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
  void _aba(int i) { Navigator.pop(context); widget.irAba(i); }

  Widget _cab(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 4), child: Text(t.toUpperCase(), style: const TextStyle(color: ouro, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.4)));

  Widget _linha(_Item i) => InkWell(
        onTap: i.acao,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: linha))),
          child: Row(children: [
            Icon(i.icone, color: ouro, size: 22),
            const SizedBox(width: 14),
            Expanded(child: Text(i.nome, style: const TextStyle(fontSize: 15))),
            if (i.chave != null) ValueListenableBuilder<Map<String, int>>(valueListenable: notif, builder: (_, n, __) { final t = bolinhaTxt(n[i.chave]); return t.isEmpty ? const SizedBox() : Selo(t); }),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final minhas = <_Item>[
      _Item(Icons.mail_outline, 'Meus Recados', () => _abrir(const TelaRecados()), chave: 'recados', mais: true),
      _Item(Icons.people_outline, 'Meus Amigos', () => _abrir(const TelaAmigos()), chave: 'amigos', mais: true),
      _Item(Icons.add_a_photo_outlined, '+ Atualizar Fotolog', () { Navigator.pop(context); pedidoCompor.value = 2; }),
      _Item(Icons.photo_camera_outlined, 'Meu Fotolog', () => _abrir(const TelaFotolog())),
      _Item(Icons.person_add_alt_outlined, '+ Postar Foto de Rosto', () => _abrir(const TelaMeusAlbuns()), chave: 'privado'),
      _Item(Icons.account_circle_outlined, 'Fotos de Rosto', () => _abrir(const TelaMeusAlbuns())),
      _Item(Icons.event_outlined, 'Minha Agenda', () => _abrir(Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Eventos')), body: const Eventos(abaInicial: 'agenda')))),
      _Item(Icons.rate_review_outlined, 'Meus Depoimentos', () => _abrir(const TelaDepoimentos()), chave: 'depoimentos', mais: true),
      _Item(Icons.favorite_border, 'Minhas Paqueras', () => _abrir(const TelaPaqueras()), chave: 'paqueras', mais: true),
      _Item(Icons.sticky_note_2_outlined, 'Minhas Anotações', () => _abrir(const TelaAnotacoes()), mais: true),
      _Item(Icons.mail_outline, 'Convidar Amigos', () => _abrir(const TelaConvites())),
    ];
    final ferramentas = <_Item>[
      _Item(Icons.rss_feed, 'Meus Seguidores', () => _abrir(const TelaSeguidores())),
      _Item(Icons.dynamic_feed_outlined, 'Siga-me', () => _aba(0), chave: 'sigame'),
      _Item(Icons.photo_library_outlined, 'Últimas Atualizações', () => _aba(1), chave: 'ultimas'),
      _Item(Icons.place_outlined, 'Radar CL', () => _aba(2), chave: 'radar'),
      _Item(Icons.people_alt_outlined, 'Ao Vivo (online agora)', () => _abrir(const TelaAoVivo())),
      _Item(Icons.forum_outlined, 'Fórum CL', () => _aba(3), chave: 'forum'),
      _Item(Icons.groups_outlined, 'Círculos', () => _aba(4), chave: 'grupos'),
      _Item(Icons.event_outlined, 'Eventos', () => _abrir(Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Eventos')), body: const Eventos())), chave: 'eventos'),
      _Item(Icons.pin_drop_outlined, 'Fazer Check-in', () => _abrir(const TelaCheckin())),
      _Item(Icons.emoji_events_outlined, 'Ranking TOP CL', () => _abrir(const Ranking())),
    ];
    final config = <_Item>[
      _Item(Icons.edit_outlined, 'Editar Meu Perfil', () => _abrir(const EditarPerfil())),
      _Item(Icons.vpn_key_outlined, 'Trocar Senha', () => _abrir(const TelaSeguranca())),
      _Item(Icons.pin_outlined, 'Acesso Rápido (código)', () => _abrir(const TelaSeguranca())),
      _Item(Icons.shield_outlined, 'Privacidade e Segurança', () => _abrir(const TelaSeguranca())),
      _Item(Icons.smartphone, 'Aparelhos e Acessos', () => _abrir(const TelaSeguranca())),
      _Item(Icons.block, 'Perfis Bloqueados', () => _abrir(const TelaBloqueados())),
      if (p != null && p!['tipo'] == 'casal') _Item(Icons.person_outline, 'Quem está usando: ${quem == 'ela' ? 'Ela' : quem == 'ele' ? 'Ele' : '—'}', () async { final r = await perguntarQuem(context); if (r != null && mounted) setState(() => quem = r); }),
      _Item(Icons.rule, 'Informativos', () => launchUrl(Uri.parse('https://comunidadeliberal.com.br/regras.html'), mode: LaunchMode.externalApplication)),
      _Item(Icons.help_outline, 'Ajuda', () => launchUrl(Uri.parse('https://comunidadeliberal.com.br/suporte.html#faq'), mode: LaunchMode.externalApplication)),
      if (casas.isNotEmpty) _Item(Icons.storefront_outlined, 'Painel da casa (brindes)', () => _abrir(TelaPainelCasa(casaId: casas.length == 1 ? '${casas.first['id']}' : null))),
      _Item(Icons.support_agent, 'Falar com a Administração', () => _abrir(const TelaSuporte()), chave: 'suporte'),
    ];
    bool bate(_Item i) => busca.isEmpty || i.nome.toLowerCase().contains(busca.toLowerCase());
    final m = minhas.where(bate).toList(), f = ferramentas.where(bate).toList(), c = config.where(bate).toList();
    final nome = '${p?['apelido'] ?? ''}';
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: InkWell(
              onTap: () => Navigator.pop(context),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF6E6B4), Color(0xFFD6B26E), Color(0xFFA77C37), Color(0xFFF1DCA6), Color(0xFFB88A42)], stops: [0, .32, .55, .72, 1])),
                child: const Text('Fechar', style: TextStyle(color: Color(0xFF1B1408), fontWeight: FontWeight.w700, fontSize: 15)),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
            child: ListTile(
              leading: Avatar(caminho: p?['foto_perfil'] as String?, apelido: nome, tam: 44),
              title: Text(nome, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([p?['cidade'], p?['uf']].where((e) => e != null && '$e'.isNotEmpty).join(' · '), style: const TextStyle(color: suave)),
              trailing: const Icon(Icons.chevron_right, color: suave),
              onTap: () => _abrir(const MeuPerfil()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => _abrir(const EditarPerfil()), icon: const Icon(Icons.edit_outlined, color: ouro), label: const Text('Editar meu perfil'))),
              const SizedBox(width: 8),
              Expanded(child: ValueListenableBuilder<bool>(valueListenable: discreta, builder: (_, d, __) => OutlinedButton.icon(onPressed: () async { discreta.value = !d; final sp = await SharedPreferences.getInstance(); await sp.setBool('discreta', !d); }, icon: Icon(d ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: ouro), label: Text(d ? 'Fotos: desfocadas' : 'Fotos: nítidas')))),
            ]),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 0), child: TextField(onChanged: (v) => setState(() => busca = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar ferramenta…'))),
          if (busca.isEmpty) ...[
            _cab('Configurações'),
            if (p != null && p!['tipo'] != 'solteira' && ass != null)
              InkWell(
                onTap: () => _abrir(const TelaPlanos()),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: linha))),
                  child: Row(children: [
                    const Icon(Icons.workspace_premium_outlined, color: ouro, size: 22),
                    const SizedBox(width: 14),
                    const Expanded(child: Text('Pagamento', style: TextStyle(fontSize: 15))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: (ass!['admin'] == true || ass!['isento'] == true || ass!['ativa'] == true) ? ouro : erro, borderRadius: BorderRadius.circular(6)),
                      child: Text(ass!['admin'] == true ? 'administração' : ass!['isento'] == true ? 'isento' : ass!['ativa'] == true ? '${ass!['dias_restantes'] ?? ''} dias restantes' : 'vencido', style: const TextStyle(color: Color(0xFF1B1408), fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  ]),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: linha))),
              child: Row(children: [
                const Icon(Icons.visibility_off_outlined, color: ouro, size: 22),
                const SizedBox(width: 14),
                const Expanded(child: Text('Navegação Discreta', style: TextStyle(fontSize: 15))),
                ValueListenableBuilder<bool>(
                  valueListenable: discreta,
                  builder: (_, d, __) => SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [ButtonSegment(value: false, label: Text('Desligada')), ButtonSegment(value: true, label: Text('Ligada'))],
                    selected: {d},
                    onSelectionChanged: (s) async {
                      final v = s.first;
                      discreta.value = v;
                      final sp = await SharedPreferences.getInstance();
                      await sp.setBool('discreta', v);
                    },
                  ),
                ),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: linha))),
              child: Row(children: [
                const Icon(Icons.text_fields, color: ouro, size: 22),
                const SizedBox(width: 14),
                const Expanded(child: Text('Letras', style: TextStyle(fontSize: 15))),
                ValueListenableBuilder<double>(
                  valueListenable: escalaTexto,
                  builder: (_, e, __) => SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [ButtonSegment(value: false, label: Text('Normais')), ButtonSegment(value: true, label: Text('Grandes'))],
                    selected: {e > 1.0},
                    onSelectionChanged: (s) async {
                      escalaTexto.value = s.first ? 1.2 : 1.0;
                      final sp = await SharedPreferences.getInstance();
                      await sp.setBool('letras_grandes', s.first);
                    },
                  ),
                ),
              ]),
            ),
          ],
          if (m.isNotEmpty) _cab('Minhas Coisas'),
          for (final i in m) if (!i.mais || maisAberto || busca.isNotEmpty) _linha(i),
          if (busca.isEmpty && !maisAberto) TextButton(onPressed: () => setState(() => maisAberto = true), child: const Text('mostrar mais ferramentas…', style: TextStyle(color: suave))),
          if (f.isNotEmpty) _cab('Ferramentas'),
          for (final i in f) _linha(i),
          if (c.isNotEmpty) _cab('Configurações'),
          for (final i in c) _linha(i),
          if (busca.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: erro, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(46)),
                onPressed: () { Navigator.pop(context); sb.auth.signOut(); },
                child: const Text('SAIR', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      ),
    );
  }
}
