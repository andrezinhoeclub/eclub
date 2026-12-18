// Segurança: menu com Dispositivo do Ele/Ela, Relação de Acessos, Bloquear um Perfil, Bloqueio Individual,
// Bloqueio de Grupo e Exceções (Lista Branca).
import 'package:flutter/material.dart';
import 'comum.dart';
import 'conta.dart' show TelaBloqueados;
import 'regras.dart' show perguntarQuem;

const _titulo = TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5);

class TelaSegurancaMenu extends StatefulWidget {
  const TelaSegurancaMenu({super.key});
  @override
  State<TelaSegurancaMenu> createState() => _TelaSegurancaMenuState();
}

class _TelaSegurancaMenuState extends State<TelaSegurancaMenu> {
  String? tipo, quem;

  @override
  void initState() { super.initState(); _carregar(); }

  Future<void> _carregar() async {
    try { final p = await sb.from('perfis').select('tipo').eq('id', sb.auth.currentUser!.id).maybeSingle(); tipo = p?['tipo'] as String?; } catch (_) {}
    try { final r = await sb.rpc('estado_sessao'); final l = (r is List && r.isNotEmpty) ? r.first : r; if (l is Map) quem = l['quem'] as String?; } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _ir(Widget t) async { await Navigator.push(context, MaterialPageRoute(builder: (_) => t)); _carregar(); }

  Widget _linha(Widget ic, String t, String sub, VoidCallback f) => Column(children: [
        InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              SizedBox(width: 34, child: Center(child: ic)), const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontSize: 16.5)), Text(sub, style: const TextStyle(color: suave, fontSize: 12.5))])),
              const Icon(Icons.chevron_right, color: suave),
            ]),
          ),
        ),
        const Divider(height: 1, color: linha),
      ]);

  @override
  Widget build(BuildContext context) {
    final ela = quem == 'ela';
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('🔒 SEGURANÇA', style: _titulo)),
      body: ListView(children: [
        if (tipo == 'casal')
          _linha(Text(ela ? '♀' : '♂', style: TextStyle(fontSize: 28, color: ela ? const Color(0xFFE0457B) : const Color(0xFF4A8FD8), fontWeight: FontWeight.w700)), 'Dispositivo ${ela ? 'da Ela' : 'do Ele'}', 'para alterar, clique aqui', () async { final r = await perguntarQuem(context); if (r != null && mounted) setState(() => quem = r); }),
        _linha(const Icon(Icons.list_alt_outlined, color: suave, size: 28), 'Relação de Acessos', 'lista dos seus últimos acessos...', () => _ir(const TelaRelacaoAcessos())),
        _linha(const Icon(Icons.do_not_disturb_on_outlined, color: suave, size: 28), 'Bloquear um Perfil', 'bloqueie sem acessar o perfil...', () => _ir(const TelaBuscarPerfil(modo: 'bloquear'))),
        _linha(const Icon(Icons.person_off_outlined, color: suave, size: 28), 'Bloqueio Individual', 'você pode bloquear perfis específicos...', () => _ir(const TelaBloqueados())),
        _linha(const Icon(Icons.group_off_outlined, color: suave, size: 28), 'Bloqueio de Grupo', 'você pode bloquear casais, solteiros(as)...', () => _ir(const TelaBloqueioGrupo())),
        _linha(const Icon(Icons.lock_open_outlined, color: suave, size: 28), 'Exceções (Lista Branca)', 'você pode liberar perfis específicos...', () => _ir(const TelaExcecoes())),
        const Padding(padding: EdgeInsets.fromLTRB(16, 18, 16, 6), child: Text('Código de acesso, troca de senha e exclusão do perfil ficam em "Acesso Rápido", "Trocar Senha" e "Editar Meu Perfil".', style: TextStyle(color: suave, fontSize: 12.5))),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Relação de acessos
class TelaRelacaoAcessos extends StatefulWidget {
  const TelaRelacaoAcessos({super.key});
  @override
  State<TelaRelacaoAcessos> createState() => _TelaRelacaoAcessosState();
}

class _TelaRelacaoAcessosState extends State<TelaRelacaoAcessos> {
  List<Map<String, dynamic>> itens = [];
  bool carregando = true;

  @override
  void initState() { super.initState(); _carregar(); }

  Future<void> _carregar() async {
    try {
      final r = await sb.rpc('meus_aparelhos') as List;
      itens = r.map((e) => Map<String, dynamic>.from(e as Map)).toList()..sort((a, b) => '${b['ultimo_uso']}'.compareTo('${a['ultimo_uso']}'));
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  String _quando(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    String z(int n) => n.toString().padLeft(2, '0');
    return '${z(d.day)}/${z(d.month)}/${d.year} às ${z(d.hour)}:${z(d.minute)}h';
  }

  String _nome(String ua) {
    final tipo = RegExp('iPhone|Android.*Mobile|Mobile').hasMatch(ua) ? 'Celular' : RegExp('iPad|Tablet|Android').hasMatch(ua) ? 'Tablet' : 'Computador';
    final so = ua.contains('Android') ? 'Android' : ua.contains('iPhone') || ua.contains('iPad') ? 'iOS' : ua.contains('Windows') ? 'Windows' : ua.contains('Mac OS') ? 'Mac' : '';
    return [tipo, so].where((e) => e.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('RELAÇÃO DE ACESSOS', style: _titulo)),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(children: [
                const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 12), child: Text('Seus últimos acessos. Se algum não for seu, apague o dispositivo em "Acesso Rápido" e troque a senha.', style: TextStyle(color: suave, fontSize: 13))),
                const Divider(height: 1, color: linha),
                if (itens.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Nenhum acesso listado.', textAlign: TextAlign.center, style: TextStyle(color: suave))),
                for (final a in itens) ...[
                  ListTile(
                    leading: Icon('${a['aparelho'] ?? ''}'.contains('Android') ? Icons.android : Icons.smartphone, size: 30, color: suave),
                    title: Text('${a['este'] == true ? 'Este aparelho · ' : ''}${_nome('${a['aparelho'] ?? ''}')}'),
                    subtitle: Text('último acesso em ${_quando(a['ultimo_uso'])}', style: const TextStyle(color: suave, fontSize: 12.5)),
                  ),
                  const Divider(height: 1, color: linha),
                ],
              ]),
      );
}

// ---------------------------------------------------------------- Buscar perfil (bloquear / liberar)
class TelaBuscarPerfil extends StatefulWidget {
  final String modo; // 'bloquear' | 'liberar'
  const TelaBuscarPerfil({super.key, required this.modo});
  @override
  State<TelaBuscarPerfil> createState() => _TelaBuscarPerfilState();
}

class _TelaBuscarPerfilState extends State<TelaBuscarPerfil> {
  final busca = TextEditingController();
  List<Map<String, dynamic>> achados = [];
  bool buscando = false, buscou = false;

  Future<void> _buscar() async {
    final t = busca.text.trim().replaceAll(RegExp(r'[%_\\,()]'), '');
    if (t.length < 2) { aviso(context, 'Digite pelo menos 2 letras do apelido ou o número do perfil.'); return; }
    setState(() { buscando = true; });
    try {
      final n = int.tryParse(t);
      var q = sb.from('perfis_publicos').select('id, apelido, tipo, cidade, uf, foto_perfil, numero');
      final r = await (n != null ? q.eq('numero', n) : q.ilike('apelido', '%$t%')).limit(20);
      achados = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).where((e) => '${e['id']}' != sb.auth.currentUser!.id).toList();
    } catch (_) { achados = []; }
    if (mounted) setState(() { buscando = false; buscou = true; });
  }

  Future<void> _agir(Map<String, dynamic> p) async {
    final bloquear = widget.modo == 'bloquear';
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: Text(bloquear ? 'Bloquear ${p['apelido']}?' : 'Liberar ${p['apelido']}?'),
      content: Text(bloquear ? 'Vocês deixam de se ver e de trocar mensagens. Você pode desbloquear depois em "Bloqueio Individual".' : 'Esse perfil poderá ver e falar com você mesmo que o grupo dele esteja bloqueado.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(c, true), child: Text(bloquear ? 'Bloquear' : 'Liberar'))],
    ));
    if (ok != true) return;
    try {
      if (bloquear) { await sb.from('bloqueios').insert({'quem': sb.auth.currentUser!.id, 'bloqueado': p['id']}); } else { await sb.rpc('excecao_add', params: {'p_membro': p['id']}); }
      if (mounted) { aviso(context, bloquear ? 'Perfil bloqueado ✓' : 'Perfil liberado ✓'); Navigator.pop(context); }
    } catch (_) { if (mounted) aviso(context, bloquear ? 'Não foi possível bloquear (talvez já esteja bloqueado).' : 'Não foi possível liberar.'); }
  }

  @override
  Widget build(BuildContext context) {
    final bloquear = widget.modo == 'bloquear';
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text(bloquear ? 'BLOQUEAR UM PERFIL' : 'LIBERAR UM PERFIL', style: _titulo)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(bloquear ? 'Procure o perfil pelo apelido ou pelo número e bloqueie sem precisar abrir o perfil.' : 'Procure o perfil pelo apelido ou pelo número para liberar.', style: const TextStyle(color: suave, fontSize: 13)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextField(controller: busca, onSubmitted: (_) => _buscar(), decoration: const InputDecoration(hintText: 'Apelido ou número do perfil', isDense: true))),
          const SizedBox(width: 8),
          FilledButton(onPressed: buscando ? null : _buscar, child: const Text('Buscar')),
        ]),
        const SizedBox(height: 10),
        if (buscou && achados.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Nenhum perfil encontrado.', textAlign: TextAlign.center, style: TextStyle(color: suave))),
        for (final p in achados)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}', tam: 42, emoji: p['tipo'] == 'casal' ? '💑' : p['tipo'] == 'solteira' ? '👩' : '👨'),
            title: Text('${p['apelido']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text([if (p['numero'] != null) 'CL ${p['numero']}', if ('${p['cidade'] ?? ''}'.isNotEmpty) '${p['cidade']}${p['uf'] != null ? ' - ${p['uf']}' : ''}'].join(' · '), style: const TextStyle(color: suave, fontSize: 12.5)),
            trailing: OutlinedButton(onPressed: () => _agir(p), child: Text(bloquear ? 'Bloquear' : 'Liberar')),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Bloqueio de grupo
class TelaBloqueioGrupo extends StatefulWidget {
  const TelaBloqueioGrupo({super.key});
  @override
  State<TelaBloqueioGrupo> createState() => _TelaBloqueioGrupoState();
}

class _TelaBloqueioGrupoState extends State<TelaBloqueioGrupo> {
  final ativos = <String>{};
  bool carregando = true, falhou = false;
  static const grupos = [['casal', 'Bloquear Casais'], ['solteiro', 'Bloquear Solteiros (homens)'], ['solteira', 'Bloquear Solteiras (mulheres)']];

  @override
  void initState() { super.initState(); _ler(); }

  Future<void> _ler() async {
    try {
      final r = await sb.rpc('bloqueio_grupo_get') as List;
      ativos..clear()..addAll(r.map((e) => e is Map ? '${e['tipo']}' : '$e'));
    } catch (_) { falhou = true; }
    if (mounted) setState(() => carregando = false);
  }

  Future<void> _mudar(String tipo, bool on) async {
    try {
      await sb.rpc('bloqueio_grupo_set', params: {'p_tipo': tipo, 'p_ativo': on});
      setState(() => on ? ativos.add(tipo) : ativos.remove(tipo));
    } catch (_) { if (mounted) aviso(context, 'Não foi possível alterar agora.'); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('BLOQUEIO DE GRUPO', style: _titulo)),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(children: [
                const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 12), child: Text('Os perfis do grupo bloqueado não veem o seu perfil, não aparecem para você e não trocam mensagens com você. Para liberar alguns perfis específicos, use "Exceções (Lista Branca)".', style: TextStyle(color: suave, fontSize: 13))),
                if (falhou) const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text('Não foi possível carregar agora.', style: TextStyle(color: erro))),
                const Divider(height: 1, color: linha),
                for (final g in grupos) ...[
                  SwitchListTile(value: ativos.contains(g[0]), activeColor: ouro, title: Text(g[1], style: const TextStyle(fontSize: 16.5)), onChanged: falhou ? null : (v) => _mudar(g[0], v)),
                  const Divider(height: 1, color: linha),
                ],
              ]),
      );
}

// ---------------------------------------------------------------- Exceções (lista branca)
class TelaExcecoes extends StatefulWidget {
  const TelaExcecoes({super.key});
  @override
  State<TelaExcecoes> createState() => _TelaExcecoesState();
}

class _TelaExcecoesState extends State<TelaExcecoes> {
  List<Map<String, dynamic>> lista = [];
  bool carregando = true;

  @override
  void initState() { super.initState(); _ler(); }

  Future<void> _ler() async {
    try { lista = (await sb.rpc('excecoes_lista') as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('EXCEÇÕES (LISTA BRANCA)', style: _titulo)),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(children: [
                const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 8), child: Text('Perfis liberados aqui continuam podendo ver e falar com você, mesmo que o grupo deles esteja bloqueado.', style: TextStyle(color: suave, fontSize: 13))),
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: FilledButton(onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaBuscarPerfil(modo: 'liberar'))); _ler(); }, child: const Text('Liberar um perfil'))),
                const Divider(height: 1, color: linha),
                if (lista.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Nenhuma exceção.', textAlign: TextAlign.center, style: TextStyle(color: suave))),
                for (final p in lista) ...[
                  ListTile(
                    leading: Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}', tam: 42, emoji: p['tipo'] == 'casal' ? '💑' : p['tipo'] == 'solteira' ? '👩' : '👨'),
                    title: Text('${p['apelido']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: TextButton(onPressed: () async { try { await sb.rpc('excecao_del', params: {'p_membro': p['membro']}); } catch (_) {} _ler(); }, child: const Text('Remover')),
                  ),
                  const Divider(height: 1, color: linha),
                ],
              ]),
      );
}
