// Tela principal depois de entrar: barra de baixo + Início, Últimas, Radar, Fórum, Grupos; Chat e Perfil.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'chat.dart';
import 'checkin.dart';
import 'comum.dart';
import 'menu.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'conta.dart';
import 'editar.dart';
import 'inicio.dart';
import 'barras.dart';
import 'busca.dart';
import 'social.dart';
import 'aovivo.dart';
import 'eventos.dart';
import 'forum.dart';
import 'ranking.dart';
import 'grupos.dart';
import 'radar.dart';

const _site = 'https://comunidadeliberal.com.br';

class Casca extends StatefulWidget {
  const Casca({super.key});
  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> with WidgetsBindingObserver {
  int aba = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SharedPreferences.getInstance().then((p) { escalaTexto.value = p.getBool('letras_grandes') == true ? 1.2 : 1.0; discreta.value = p.getBool('discreta') ?? true; });
    carregarNotif();
    _t = Timer.periodic(const Duration(seconds: 45), (_) => carregarNotif());
  }

  @override
  void dispose() { _t?.cancel(); WidgetsBinding.instance.removeObserver(this); super.dispose(); }

  @override
  void didChangeAppLifecycleState(AppLifecycleState e) { if (e == AppLifecycleState.resumed) carregarNotif(); }

  void _ir(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w)).then((_) => carregarNotif());

  void _aba(int i) {
    setState(() => aba = i);
    const chaves = {0: 'sigame', 1: 'ultimas', 3: 'forum'};
    final c = chaves[i];
    if (c != null) { sb.rpc('marcar_visto', params: {'p_chave': c}).then((_) => carregarNotif(), onError: (_) {}); }
  }

  @override
  Widget build(BuildContext context) {
    final telas = <Widget>[
      const Inicio(modo: 'seguindo'),
      const Inicio(modo: 'ultimas'),
      const Radar(),
      const Forum(),
      const Grupos(),
    ];
    return Scaffold(
      body: Column(children: [
        BarraTopo(
          aoTocarMarca: () => _aba(0),
          icones: [
            BolinhaIcone(icone: Icons.menu, dica: 'Menu', aoTocar: () => _ir(TelaMenu(irAba: _aba)), fixo: null, chave: 'menu_total'),
            BolinhaIcone(icone: Icons.calendar_month_outlined, dica: 'Eventos', chave: 'eventos', aoTocar: () => _ir(Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Eventos')), body: const Eventos()))),
            BolinhaIcone(icone: Icons.people_alt_outlined, dica: 'Amigos e pedidos', chave: 'amigos', aoTocar: () => _ir(const TelaAmigos())),
            BolinhaIcone(icone: Icons.mail_outline, dica: 'Recados', chave: 'recados', aoTocar: () => _ir(const TelaRecados())),
            BolinhaIcone(icone: Icons.chat_outlined, dica: 'Mensagens', chave: 'chat', aoTocar: () => _ir(Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Mensagens')), body: const Conversas()))),
            BolinhaIcone(icone: Icons.photo_camera_outlined, dica: 'Publicar foto', chave: 'fotolog', aoTocar: () {
              if ((notif.value['fotolog_posts'] ?? 0) > 0) { _aba(0); } else { _aba(0); pedidoCompor.value = 2; }
            }),
            BolinhaIcone(icone: Icons.search, dica: 'Buscar membros', aoTocar: () => _ir(const TelaBusca())),
          ],
        ),
        Expanded(child: telas[aba]),
      ]),
      bottomNavigationBar: BarraBaixo(
        ativo: aba,
        aoEscolher: _aba,
        itens: const [
          ItemBaixo(Icons.rss_feed, 'Siga-me', 'sigame'),
          ItemBaixo(Icons.photo_library_outlined, 'Últimas', 'ultimas'),
          ItemBaixo(Icons.place_outlined, 'Radar', 'radar'),
          ItemBaixo(Icons.forum_outlined, 'Fórum', 'forum'),
          ItemBaixo(Icons.groups_outlined, 'Grupos', 'grupos'),
        ],
      ),
    );
  }
}

class MeuPerfil extends StatelessWidget {
  const MeuPerfil({super.key});
  @override
  Widget build(BuildContext context) => PerfilMembro(id: sb.auth.currentUser!.id);
}
