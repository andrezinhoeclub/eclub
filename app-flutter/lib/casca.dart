// Tela principal depois de entrar: barra de baixo + Início, Últimas, Radar, Fórum, Grupos; Chat e Perfil.
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel, PostgresChangeEvent, PostgresChangeFilter, PostgresChangeFilterType;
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
  bool _mostrando = false;
  DateTime? _ultimoVoltar;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SharedPreferences.getInstance().then((p) { escalaTexto.value = p.getBool('letras_grandes') == true ? 1.2 : 1.0; discreta.value = p.getBool('discreta') ?? true; modoEscuro.value = p.getString('modo_escuro') ?? 'liga'; });
    notif.addListener(_checarAlbum);
    carregarNotif();
    sb.rpc('marcar_visto', params: {'p_chave': 'sigame'}).then((_) => carregarNotif(), onError: (_) {});
    _ouvirMensagens();
    _t = Timer.periodic(const Duration(seconds: 45), (_) => carregarNotif());
  }

  RealtimeChannel? _canal;

  // Mensagem nova chega na hora (como no site): atualiza as bolinhas e mostra um aviso para abrir a conversa.
  void _ouvirMensagens() {
    try {
      final eu = sb.auth.currentUser!.id;
      _canal = sb.channel('avisos-$eu').onPostgresChanges(
        event: PostgresChangeEvent.insert, schema: 'public', table: 'mensagens',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'para', value: eu),
        callback: (p) async {
          carregarNotif();
          final de = '${p.newRecord['de']}';
          if (conversaAberta == de || !mounted) return;
          String nome = 'um membro';
          try { final q = await sb.from('perfis_publicos').select('apelido').eq('id', de).maybeSingle(); if (q != null) nome = '${q['apelido']}'; } catch (_) {}
          if (!mounted) return;
          final t = '${p.newRecord['texto'] ?? ''}';
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            duration: const Duration(seconds: 6),
            content: Text('💬 $nome: ${t.isEmpty ? '📷 Foto' : (t.length > 80 ? t.substring(0, 80) : t)}'),
            action: SnackBarAction(label: 'Abrir', onPressed: () => _ir(Conversa(outro: de, apelido: nome))),
          ));
        },
      ).subscribe();
    } catch (_) {}
  }

  @override
  void dispose() { _canal?.unsubscribe(); notif.removeListener(_checarAlbum); _t?.cancel(); WidgetsBinding.instance.removeObserver(this); super.dispose(); }

  @override
  void didChangeAppLifecycleState(AppLifecycleState e) { if (e == AppLifecycleState.resumed) carregarNotif(); }

  Future<void> _checarAlbum() async {
    if (_mostrando || (notif.value['album_liberado'] ?? 0) <= 0 || !mounted) return;
    _mostrando = true;
    try {
      final l = ((await sb.rpc('album_avisos_lista')) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (l.isNotEmpty && mounted) {
        final ver = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: cartao,
            title: const Text('🔓 Álbum liberado'),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final a in l) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: InkWell(onTap: () => Navigator.pop(c, a), child: Text('${a['apelido']} liberou o álbum "${a['album']}" para você. Toque para ver.', style: const TextStyle(color: ouro)))),
            ]),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Ok'))],
          ),
        );
        await sb.rpc('album_avisos_lidos');
        carregarNotif();
        if (ver != null && mounted) _ir(PerfilMembro(id: '${ver['dono']}'));
      }
    } catch (_) {}
    _mostrando = false;
  }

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
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (aba != 0) { _aba(0); return; }
        final agora = DateTime.now();
        if (_ultimoVoltar != null && agora.difference(_ultimoVoltar!).inSeconds < 2) { SystemNavigator.pop(); return; }
        _ultimoVoltar = agora;
        aviso(context, 'Toque em voltar de novo para sair');
      },
      child: Scaffold(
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
              if ((notif.value['fotolog_posts'] ?? 0) > 0) { _aba(0); pedidoCompor.value = 3; } else { _aba(0); pedidoCompor.value = 2; }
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
    ));
  }
}

class MeuPerfil extends StatelessWidget {
  const MeuPerfil({super.key});
  @override
  Widget build(BuildContext context) => PerfilMembro(id: sb.auth.currentUser!.id);
}
