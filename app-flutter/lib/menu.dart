// Menu ☰: perfil, busca de ferramentas e atalhos organizados em seções.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'aovivo.dart';
import 'casca.dart';
import 'checkin.dart';
import 'chat.dart';
import 'comum.dart';
import 'conta.dart';
import 'editar.dart';
import 'social.dart';
import 'avaliacao.dart';
import 'eventos.dart';
import 'ranking.dart';

class _Item {
  final IconData icone;
  final String nome;
  final VoidCallback acao;
  _Item(this.icone, this.nome, this.acao);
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

  @override
  void initState() {
    super.initState();
    sb.from('perfis').select('apelido, cidade, uf, foto_perfil').eq('id', sb.auth.currentUser!.id).maybeSingle().then((r) { if (mounted) setState(() => p = r); });
  }

  void _abrir(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
  void _aba(int i) { Navigator.pop(context); widget.irAba(i); }

  Widget _cab(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 4), child: Text(t, style: const TextStyle(color: ouro, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)));

  Widget _linha(_Item i) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
        child: ListTile(leading: Icon(i.icone, color: ouro), title: Text(i.nome), trailing: const Icon(Icons.chevron_right, color: suave), onTap: i.acao),
      );

  @override
  Widget build(BuildContext context) {
    final minhas = <_Item>[
      _Item(Icons.markunread_mailbox_outlined, 'Meus recados', () => _abrir(const TelaRecados())),
      _Item(Icons.photo_camera_back_outlined, 'Meu fotolog', () => _abrir(const TelaFotolog())),
      _Item(Icons.star_outline, 'Avaliar amigos', () => _abrir(const TelaAvaliar())),
      _Item(Icons.people_outline, 'Meus amigos', () => _abrir(const TelaAmigos())),
      _Item(Icons.rss_feed, 'Seguidores', () => _abrir(const TelaSeguidores())),
      _Item(Icons.favorite_border, 'Paqueras e favoritos', () => _abrir(const TelaPaqueras())),
      _Item(Icons.rate_review_outlined, 'Meus depoimentos', () => _abrir(const TelaDepoimentos())),
      _Item(Icons.sticky_note_2_outlined, 'Minhas anotações', () => _abrir(const TelaAnotacoes())),
      _Item(Icons.mail_outline, 'Minhas conversas', () => _abrir(Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Mensagens')), body: const Conversas()))),
      _Item(Icons.place_outlined, 'Check-in', () => _abrir(const TelaCheckin())),
      _Item(Icons.photo_camera_outlined, 'Ao Vivo', () => _abrir(const TelaAoVivo())),
      _Item(Icons.person_add_alt, 'Convidar pessoas', () => _abrir(const TelaConvites())),
      _Item(Icons.block, 'Perfis bloqueados', () => _abrir(const TelaBloqueados())),
    ];
    final ferramentas = <_Item>[
      _Item(Icons.dynamic_feed_outlined, 'Siga-me', () => _aba(0)),
      _Item(Icons.photo_library_outlined, 'Últimas atualizações', () => _aba(1)),
      _Item(Icons.radar, 'Radar', () => _aba(2)),
      _Item(Icons.forum_outlined, 'Fórum', () => _aba(3)),
      _Item(Icons.groups_outlined, 'Grupos', () => _aba(4)),
      _Item(Icons.event_outlined, 'Eventos', () => _abrir(Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Eventos')), body: const Eventos()))),
      _Item(Icons.emoji_events_outlined, 'Ranking', () => _abrir(const Ranking())),
    ];
    final config = <_Item>[
      _Item(Icons.edit_outlined, 'Editar meu perfil', () => _abrir(const EditarPerfil())),
      _Item(Icons.lock_outline, 'Segurança e conta', () => _abrir(const TelaSeguranca())),
      _Item(Icons.rule, 'Regras e privacidade', () => launchUrl(Uri.parse('https://comunidadeliberal.com.br/regras.html'), mode: LaunchMode.externalApplication)),
      _Item(Icons.support_agent, 'Falar com a administração', () => _abrir(const TelaSuporte())),
    ];
    bool bate(_Item i) => busca.isEmpty || i.nome.toLowerCase().contains(busca.toLowerCase());
    final m = minhas.where(bate).toList(), f = ferramentas.where(bate).toList(), c = config.where(bate).toList();
    final nome = '${p?['apelido'] ?? ''}';
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('Menu')),
      body: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        Container(
          margin: const EdgeInsets.fromLTRB(10, 10, 10, 4),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: ListTile(
            leading: Avatar(caminho: p?['foto_perfil'] as String?, apelido: nome, tam: 44),
            title: Text(nome, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text([p?['cidade'], p?['uf']].where((e) => e != null && '$e'.isNotEmpty).join(' · '), style: const TextStyle(color: suave)),
            trailing: const Icon(Icons.chevron_right, color: suave),
            onTap: () => _abrir(const MeuPerfil()),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(10, 6, 10, 0), child: TextField(onChanged: (v) => setState(() => busca = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar ferramentas…'))),
        if (m.isNotEmpty) _cab('MINHAS COISAS'),
        for (final i in m) _linha(i),
        if (f.isNotEmpty) _cab('FERRAMENTAS'),
        for (final i in f) _linha(i),
        if (c.isNotEmpty) _cab('CONFIGURAÇÕES'),
        for (final i in c) _linha(i),
        if (busca.isEmpty) ...[
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: Row(children: [
              const Icon(Icons.text_fields, color: ouro),
              const SizedBox(width: 16),
              const Expanded(child: Text('Letras')),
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
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: ListTile(leading: const Icon(Icons.logout, color: erro), title: const Text('Sair', style: TextStyle(color: erro)), onTap: () { Navigator.pop(context); sb.auth.signOut(); }),
          ),
        ],
      ]),
    );
  }
}
