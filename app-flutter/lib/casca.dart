// Tela principal depois de entrar: barra de baixo + Início, Últimas, Radar, Fórum, Grupos; Chat e Perfil.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'chat.dart';
import 'checkin.dart';
import 'comum.dart';
import 'conta.dart';
import 'editar.dart';
import 'feed.dart';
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

class _CascaState extends State<Casca> {
  int aba = 0;

  Future<void> noSite(String pagina) => launchUrl(Uri.parse('$_site/$pagina'), mode: LaunchMode.externalApplication);

  Widget _emBreve(String nome, String pagina) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(nome, style: const TextStyle(fontSize: 20, color: ouro)),
            const SizedBox(height: 8),
            const Text('Esta tela chega nas próximas etapas do app. Por enquanto, abra pelo site.', textAlign: TextAlign.center, style: TextStyle(color: suave)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: () => noSite(pagina), child: const Text('Abrir no site')),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final telas = <Widget>[
      const Feed(modo: 'seguindo'),
      const Feed(modo: 'ultimas'),
      const Radar(),
      const Forum(),
      const Grupos(),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: cartao,
        title: const Text('Comunidade Liberal', style: TextStyle(color: ouro, fontStyle: FontStyle.italic)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.apps, color: ouro),
            tooltip: 'Mais',
            color: cartao,
            onSelected: (v) {
              if (v == 'e') Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Eventos')), body: const Eventos())));
              if (v == 'a') Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaAoVivo()));
              if (v == 'r') Navigator.push(context, MaterialPageRoute(builder: (_) => const Ranking()));
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'a', child: Text('📸 Ao Vivo')), PopupMenuItem(value: 'e', child: Text('📅 Eventos')), PopupMenuItem(value: 'r', child: Text('🏆 Ranking'))],
          ),
          IconButton(icon: const Icon(Icons.place, color: ouro), tooltip: 'Check-in', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaCheckin()))),
          IconButton(icon: const Icon(Icons.mail_outline, color: ouro), tooltip: 'Mensagens', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(backgroundColor: cartao, title: const Text('Mensagens')), body: const Conversas())))),
          IconButton(icon: const Icon(Icons.person_outline, color: ouro), tooltip: 'Meu perfil', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MeuPerfil()))),
        ],
      ),
      body: telas[aba],
      bottomNavigationBar: NavigationBar(
        backgroundColor: cartao,
        indicatorColor: const Color(0x33D6B26E),
        selectedIndex: aba,
        onDestinationSelected: (i) => setState(() => aba = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dynamic_feed_outlined), label: 'Siga-me'),
          NavigationDestination(icon: Icon(Icons.photo_library_outlined), label: 'Últimas'),
          NavigationDestination(icon: Icon(Icons.place_outlined), label: 'Radar'),
          NavigationDestination(icon: Icon(Icons.forum_outlined), label: 'Fórum'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Grupos'),
        ],
      ),
    );
  }
}

class MeuPerfil extends StatefulWidget {
  const MeuPerfil({super.key});
  @override
  State<MeuPerfil> createState() => _MeuPerfilState();
}

class _MeuPerfilState extends State<MeuPerfil> {
  Map<String, dynamic>? p;

  @override
  void initState() {
    super.initState();
    sb.from('perfis').select('id, apelido, cidade, uf, bio, foto_perfil').eq('id', sb.auth.currentUser!.id).maybeSingle().then((r) { if (mounted) setState(() => p = r); });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Meu perfil')),
        body: p == null
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(padding: const EdgeInsets.all(20), children: [
                Center(child: Avatar(caminho: p!['foto_perfil'] as String?, apelido: '${p!['apelido'] ?? ''}', tam: 96)),
                const SizedBox(height: 12),
                Center(child: Text('${p!['apelido'] ?? ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
                Center(child: Text([p!['cidade'], p!['uf']].where((e) => e != null && '$e'.isNotEmpty).join(' - '), style: const TextStyle(color: suave))),
                const SizedBox(height: 16),
                if ((p!['bio'] ?? '').toString().isNotEmpty) Text('${p!['bio']}'),
                const SizedBox(height: 20),
                const Text('Foto de perfil: sem nudez e sem menores de idade. Perfis que descumprirem as regras são removidos.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 12)),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const EditarPerfil())); }, child: const Text('Editar perfil')),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => launchUrl(Uri.parse('$_site/meu-perfil.html'), mode: LaunchMode.externalApplication), child: const Text('Trocar foto no site')),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaSeguranca())), child: const Text('Segurança e conta (código, senha, excluir conta)')),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaBloqueados())), child: const Text('Perfis bloqueados')),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaConvites())), child: const Text('Convidar pessoas')),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaSuporte())), child: const Text('Suporte')),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () { Navigator.pop(context); sb.auth.signOut(); }, child: const Text('Sair')),
              ]),
      );
}
