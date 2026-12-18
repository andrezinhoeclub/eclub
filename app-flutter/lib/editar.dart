import 'package:flutter/material.dart';
import 'comum.dart';
import 'campos.dart';
import 'postar.dart';
import 'conta.dart' show TelaSeguranca, TelaSuporte;
import 'seguranca.dart' show TelaSegurancaMenu;

/// Seção de edição: 'basicas' | 'parceiros' | 'proposta'.
class EditarSecao extends StatefulWidget {
  final String secao;
  const EditarSecao({super.key, required this.secao});
  @override
  State<EditarSecao> createState() => _EditarSecaoState();
}

class _EditarSecaoState extends State<EditarSecao> {
  String get _s => widget.secao;
  static const _titulos = {'basicas': 'INFORMAÇÕES BÁSICAS', 'parceiros': 'DESCRIÇÃO DOS PARCEIROS', 'proposta': 'PROPOSTA E PREFERÊNCIAS'};
  static const ufs = ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'];
  final bio = TextEditingController(), cidade = TextEditingController();
  String? uf;
  final procura = <String>{};
  bool carregando = true, salvando = false;
  String tipo = 'solteiro';
  String? sexo1, sexo2;
  Map<String, dynamic> det = {};

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final p = await sb.from('perfis').select('bio, cidade, uf, procura, tipo, sexo_1, sexo_2, detalhes').eq('id', sb.auth.currentUser!.id).maybeSingle();
      if (p != null) {
        bio.text = '${p['bio'] ?? ''}';
        cidade.text = '${p['cidade'] ?? ''}';
        uf = ufs.contains(p['uf']) ? p['uf'] as String : null;
        procura.addAll(((p['procura'] ?? []) as List).map((e) => '$e'));
        tipo = '${p['tipo'] ?? 'solteiro'}';
        sexo1 = p['sexo_1'] as String?;
        sexo2 = p['sexo_2'] as String?;
        if (p['detalhes'] is Map) det = Map<String, dynamic>.from(p['detalhes'] as Map);
      }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> trocarFoto() async {
    final b = await escolherFoto(context);
    if (b == null || !mounted) return;
    try {
      final caminho = await subirFoto(b, album: 'publico');
      await sb.from('perfis').update({'foto_perfil': caminho}).eq('id', sb.auth.currentUser!.id);
      if (mounted) aviso(context, 'Foto de perfil trocada ✓');
    } catch (_) { if (mounted) aviso(context, 'Não foi possível trocar a foto.'); }
  }

  Map<String, dynamic> _limpo() {
    final m = <String, dynamic>{};
    det.forEach((k, v) {
      if (v == null || v == '' || (v is List && v.isEmpty)) return;
      if (v is Map) { final x = Map<String, dynamic>.from(v)..removeWhere((a, b) => b == null || b == ''); if (x.isEmpty) return; m[k] = x; return; }
      m[k] = v;
    });
    return m;
  }

  Map<String, dynamic> _pessoa(int n) { det['p$n'] = det['p$n'] is Map ? Map<String, dynamic>.from(det['p$n'] as Map) : <String, dynamic>{}; return det['p$n'] as Map<String, dynamic>; }

  Widget _rot(String t) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 4), child: Text(t, style: const TextStyle(color: suave, fontSize: 13)));

  Widget _seletor(String? valor, List ops, void Function(String?) aoMudar) => DropdownButtonFormField<String?>(
        value: ops.contains(valor) ? valor : null, dropdownColor: cartao, isExpanded: true, decoration: const InputDecoration(isDense: true),
        items: [const DropdownMenuItem<String?>(value: null, child: Text('—')), for (final o in ops) DropdownMenuItem<String?>(value: '$o', child: Text('$o'))],
        onChanged: (v) => setState(() => aoMudar(v)),
      );

  Widget _blocoPessoa(int n, String? sx) {
    final info = _pessoa(n);
    final casal = tipo == 'casal';
    final titulo = casal ? '${sx == 'M' ? 'Ele' : 'Ela'}${sexo1 == sexo2 ? ' $n' : ''}' : 'Sobre mim';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: const TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: 16)),
        if (casal && _s == 'basicas') ...[
          _rot('Como chamar ${sx == 'M' ? 'o Ele' : 'a Ela'} no perfil'),
          TextFormField(initialValue: '${info['nome'] ?? ''}', maxLength: 24, decoration: InputDecoration(hintText: sx == 'M' ? 'Ex.: Sr. Safado, Marido, Léo…' : 'Ex.: Sra. Equalize, Esposa, Mari…', counterText: ''), onChanged: (v) => info['nome'] = v.replaceAll(RegExp(r'[<>]'), '').trim()),
          const Text('Não use nome verdadeiro.', style: TextStyle(color: suave, fontSize: 11.5)),
        ],
        for (final c in camposPessoa) if ((c[0] == 'orientacao') == (_s == 'basicas')) ...[
          _rot('${c[1]}'),
          if (c[2] == 'numero')
            TextFormField(
              initialValue: '${info[c[0]] ?? ''}', keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true),
              onChanged: (v) { final x = int.tryParse(v); final min = c[0] == 'altura' ? 120 : 35, max = c[0] == 'altura' ? 230 : 250; info[c[0] as String] = (x != null && x >= min && x <= max) ? x : null; },
            )
          else
            _seletor(info[c[0]] as String?, c[2] as List, (v) => info[c[0] as String] = v),
        ],
      ]),
    );
  }

  Future<void> salvar() async {
    if (_s == 'basicas' && (cidade.text.trim().length < 2 || uf == null)) { aviso(context, 'Informe cidade e UF.'); return; }
    if (_s == 'proposta' && procura.isEmpty) { aviso(context, 'Marque quem vocês procuram.'); return; }
    setState(() => salvando = true);
    try {
      await sb.from('perfis').update({'bio': bio.text.trim().isEmpty ? null : bio.text.trim(), 'cidade': cidade.text.trim(), 'uf': uf, 'procura': procura.toList(), 'detalhes': _limpo()}).eq('id', sb.auth.currentUser!.id);
      if (mounted) { aviso(context, 'Salvo ✓'); Navigator.pop(context); }
    } catch (_) { if (mounted) { aviso(context, 'Não foi possível salvar.'); setState(() => salvando = false); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: Text(_titulos[_s] ?? 'EDITAR PERFIL', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (_s == 'basicas') ...[
                OutlinedButton.icon(onPressed: trocarFoto, icon: const Icon(Icons.add_a_photo_outlined), label: const Text('Trocar foto do perfil')),
                const SizedBox(height: 14),
                const Text('Sobre vocês', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(controller: bio, minLines: 4, maxLines: 8, maxLength: 600, decoration: const InputDecoration(hintText: 'Conte um pouco sobre vocês')),
                const SizedBox(height: 8),
                TextField(controller: cidade, decoration: const InputDecoration(hintText: 'Cidade')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(value: uf, dropdownColor: cartao, hint: const Text('UF'), items: [for (final u in ufs) DropdownMenuItem(value: u, child: Text(u))], onChanged: (v) => setState(() => uf = v)),
                const SizedBox(height: 16),
                ],
                if (_s == 'proposta') ...[
                const Text('Quem vocês procuram', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                Wrap(spacing: 8, children: [
                  for (final o in const {'casal': 'Casais', 'solteira': 'Solteiras', 'solteiro': 'Solteiros'}.entries)
                    FilterChip(label: Text(o.value), selected: procura.contains(o.key), selectedColor: ouro, checkmarkColor: const Color(0xFF1B1408), onSelected: (s) => setState(() => s ? procura.add(o.key) : procura.remove(o.key))),
                ]),
                const SizedBox(height: 16),
                const Text('Interesse em', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                Wrap(spacing: 8, children: [
                  for (final o in interesses)
                    FilterChip(label: Text(o), selected: ((det['interesse'] as List?) ?? []).contains(o), selectedColor: ouro, checkmarkColor: const Color(0xFF1B1408), onSelected: (v) => setState(() { final l = List<String>.from(((det['interesse'] as List?) ?? []).map((e) => '$e')); v ? l.add(o) : l.remove(o); det['interesse'] = l; })),
                ]),
                ],
                if (_s == 'basicas') for (final c in camposGeral) ...[_rot('${c[1]}'), _seletor(det[c[0]] as String?, c[2] as List, (v) => det[c[0] as String] = v)],
                if (tipo == 'casal' && _s == 'proposta') ...[
                  _rot('Liberado para sair sozinho'),
                  for (final n in [1, 2])
                    CheckboxListTile(
                      dense: true, contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, activeColor: ouro,
                      value: det['sai_sozinho_$n'] == true,
                      title: Text(((n == 1 ? sexo1 : sexo2) == 'M' ? 'Ele é liberado para sair sozinho' : 'Ela é liberada para sair sozinha')),
                      onChanged: (v) => setState(() => det['sai_sozinho_$n'] = v == true ? true : null),
                    ),
                ],
                if (_s != 'proposta') _blocoPessoa(1, sexo1),
                if (_s != 'proposta' && tipo == 'casal') _blocoPessoa(2, sexo2),
                if (_s == 'proposta') ...[
                const SizedBox(height: 16),
                const Text('O que curtem', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                for (final pr in praticas)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      Expanded(child: Text(pr, style: const TextStyle(fontSize: 14))),
                      DropdownButton<String?>(
                        value: ((det['praticas'] as Map?) ?? {})[pr] as String?, dropdownColor: cartao, underline: const SizedBox(), isDense: true,
                        items: [const DropdownMenuItem<String?>(value: null, child: Text('—')), for (final e in praticaNiveis.entries) DropdownMenuItem<String?>(value: e.key, child: Text(e.value, style: const TextStyle(fontSize: 13)))],
                        onChanged: (v) => setState(() { final m = Map<String, dynamic>.from((det['praticas'] as Map?) ?? {}); if (v == null) { m.remove(pr); } else { m[pr] = v; } det['praticas'] = m; }),
                      ),
                    ]),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(onPressed: salvando ? null : salvar, child: Text(salvando ? 'Salvando…' : 'Salvar')),
                const SizedBox(height: 10),
                const Text('Toda foto passa pela proteção de rostos antes de ser enviada. Apelido, tipo de perfil e data de nascimento só a administração altera. Todos os campos são opcionais.', style: TextStyle(color: suave, fontSize: 12)),
              ]),
      );
}

/// Menu "Edição de Perfil": cada linha abre uma parte do perfil.
class EditarPerfil extends StatefulWidget {
  const EditarPerfil({super.key});
  @override
  State<EditarPerfil> createState() => _EditarPerfilHubState();
}

class _EditarPerfilHubState extends State<EditarPerfil> {
  Map<String, dynamic>? p;
  bool coroa = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final r = await sb.from('perfis_publicos').select('numero, apelido, tipo, sexo_1, sexo_2, foto_perfil').eq('id', sb.auth.currentUser!.id).maybeSingle();
      if (mounted) setState(() => p = r == null ? null : Map<String, dynamic>.from(r));
    } catch (_) {}
    try {
      final r = await sb.rpc('minha_assinatura');
      final l = (r is List && r.isNotEmpty) ? r.first : r;
      if (mounted && l is Map) setState(() => coroa = l['ativa'] == true && l['isento'] != true && l['admin'] != true);
    } catch (_) {}
  }

  Future<void> _abrir(Widget t) async { await Navigator.push(context, MaterialPageRoute(builder: (_) => t)); _carregar(); }

  Future<void> _trocarAvatar() async {
    final b = await escolherFoto(context);
    if (b == null || !mounted) return;
    try {
      final caminho = await subirFoto(b, album: 'publico');
      await sb.from('perfis').update({'foto_perfil': caminho}).eq('id', sb.auth.currentUser!.id);
      if (mounted) aviso(context, 'Foto de perfil trocada ✓');
      _carregar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível trocar a foto.'); }
  }

  static String _signo(DateTime d) {
    final v = d.month * 100 + d.day;
    const t = [[120, 'Capricórnio'], [219, 'Aquário'], [320, 'Peixes'], [420, 'Áries'], [520, 'Touro'], [620, 'Gêmeos'], [722, 'Câncer'], [822, 'Leão'], [922, 'Virgem'], [1022, 'Libra'], [1121, 'Escorpião'], [1221, 'Sagitário'], [1231, 'Capricórnio']];
    for (final e in t) { if (v <= (e[0] as int)) return e[1] as String; }
    return '';
  }

  static const _meses = ['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'];

  Future<void> _nascimento() async {
    Map<String, dynamic>? n;
    try { final r = await sb.from('perfis').select('nascimento_1, nascimento_2').eq('id', sb.auth.currentUser!.id).maybeSingle(); if (r != null) n = Map<String, dynamic>.from(r); } catch (_) {}
    if (!mounted) return;
    final casal = p?['tipo'] == 'casal';
    final linhas = <String>[];
    for (final k in [1, if (casal) 2]) {
      final d = DateTime.tryParse('${n?['nascimento_$k'] ?? ''}');
      if (d == null) continue;
      final hoje = DateTime.now();
      var idade = hoje.year - d.year;
      if (hoje.month < d.month || (hoje.month == d.month && hoje.day < d.day)) idade--;
      final sx = p?['sexo_$k'];
      linhas.add('${casal ? '${sx == 'M' ? '♂ Ele' : '♀ Ela'}${p?['sexo_1'] == p?['sexo_2'] ? ' $k' : ''}\n' : ''}$idade anos\nAniversário em ${_meses[d.month - 1]}\nSigno de ${_signo(d)}');
    }
    showDialog(context: context, builder: (c) => AlertDialog(
      title: const Text('Data de Nascimento'),
      content: Text('${linhas.isEmpty ? 'Data de nascimento não informada.' : linhas.join('\n\n')}\n\nPor segurança, a data de nascimento só pode ser alterada pela administração.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fechar')),
        TextButton(onPressed: () { Navigator.pop(c); _abrir(const TelaSuporte()); }, child: const Text('Falar com a administração')),
      ],
    ));
  }

  Widget _linha(IconData ic, String t, String sub, VoidCallback f, {Color? cor}) => Column(children: [
        InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Icon(ic, size: 28, color: cor ?? suave), const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: TextStyle(fontSize: 16.5, color: cor)),
                Text(sub, style: const TextStyle(color: suave, fontSize: 12.5)),
              ])),
              const Icon(Icons.chevron_right, color: suave),
            ]),
          ),
        ),
        const Divider(height: 1, color: linha),
      ]);

  @override
  Widget build(BuildContext context) {
    final nome = '${p?['apelido'] ?? ''}';
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('EDIÇÃO DE PERFIL', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
      body: ListView(children: [
        ListTile(
          leading: Avatar(caminho: p?['foto_perfil'] as String?, apelido: nome, tam: 46, emoji: p?['tipo'] == 'casal' ? '💑' : p?['tipo'] == 'solteira' ? '👩' : '👨'),
          title: Text.rich(TextSpan(children: [
            for (final sx in [p?['sexo_1'], if (p?['tipo'] == 'casal') p?['sexo_2']]) if (sx != null) TextSpan(text: '${sx == 'M' ? '♂' : '♀'} ', style: TextStyle(color: sx == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w700)),
            TextSpan(text: nome, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text('${p?['numero'] != null ? 'CL ${p!['numero']}' : ''}${coroa ? ' 👑' : ''}', style: const TextStyle(color: suave, fontSize: 13)),
        ),
        const Divider(height: 1, color: linha),
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: FilledButton(onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 46)), child: const Text('Acessar o CL (clique aqui)'))),
        const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 6), child: Text('SUAS INFORMAÇÕES', style: TextStyle(color: suave, fontSize: 12.5))),
        const Divider(height: 1, color: linha),
        _linha(Icons.contact_mail_outlined, 'E-mail e Celular de Cadastro', 'clique aqui para proteger seu perfil...', () => _abrir(const TelaSeguranca())),
        _linha(Icons.photo_camera_outlined, 'Avatar e Poster', 'clique para alterar seu avatar...', _trocarAvatar),
        _linha(Icons.person_outline, 'Informações Básicas', 'nome, cidade, orientação sexual...', () => _abrir(const EditarSecao(secao: 'basicas'))),
        _linha(Icons.event_outlined, 'Data de Nascimento', 'idade, mês de aniversário e signo...', _nascimento),
        _linha(Icons.list_alt_outlined, 'Descrição dos Parceiros', 'altura, peso, tipo físico, olhos, cabelos...', () => _abrir(const EditarSecao(secao: 'parceiros'))),
        _linha(Icons.edit_note_outlined, 'Proposta e Preferências', 'curto sempre, às vezes, não curto...', () => _abrir(const EditarSecao(secao: 'proposta'))),
        _linha(Icons.verified_user_outlined, 'Privacidade e Segurança', 'com quem você deseja se relacionar...', () => _abrir(const TelaSegurancaMenu())),
        _linha(Icons.auto_awesome_outlined, 'Fetiches', 'exibicionismo, fantasias, lingeries...', () => _abrir(const TelaFetiches())),
        _linha(Icons.pause_circle_outline, 'Pausar Meu Perfil', 'seu perfil ficará inacessível', () => _abrir(const TelaPausar())),
        _linha(Icons.close, 'Excluir Perfil', 'clique para excluir seu perfil do CL', () => _abrir(const TelaSeguranca()), cor: erro),
        const SizedBox(height: 24),
      ]),
    );
  }
}

/// "Meus Fetiches": marque as opções desejadas (guardado em detalhes.fetiches).
class TelaFetiches extends StatefulWidget {
  const TelaFetiches({super.key});
  @override
  State<TelaFetiches> createState() => _TelaFetichesState();
}

class _TelaFetichesState extends State<TelaFetiches> {
  static const opcoes = ['Exibicionismo', 'Sexo em locais públicos', 'Sadomasoquismo', 'Dominação', 'Submissão', 'Bondage', 'Voyeurismo', 'Podolatria', 'Fantasias', 'Fotos / Filmagens', 'Lingeries', 'Sexo às escuras'];
  final marcados = <String>{};
  Map<String, dynamic> det = {};
  bool carregando = true, salvando = false;

  @override
  void initState() { super.initState(); _ler(); }

  Future<void> _ler() async {
    try {
      final p = await sb.from('perfis').select('detalhes').eq('id', sb.auth.currentUser!.id).maybeSingle();
      if (p != null && p['detalhes'] is Map) det = Map<String, dynamic>.from(p['detalhes'] as Map);
      marcados..clear()..addAll(((det['fetiches'] as List?) ?? []).map((e) => '$e'));
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> _salvar() async {
    setState(() => salvando = true);
    try {
      final novo = Map<String, dynamic>.from(det);
      if (marcados.isEmpty) { novo.remove('fetiches'); } else { novo['fetiches'] = [for (final o in opcoes) if (marcados.contains(o)) o]; }
      await sb.from('perfis').update({'detalhes': novo}).eq('id', sb.auth.currentUser!.id);
      if (mounted) { aviso(context, 'Salvo ✓'); Navigator.pop(context); }
    } catch (_) { if (mounted) { aviso(context, 'Não foi possível salvar.'); setState(() => salvando = false); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('MEUS FETICHES', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(children: [
                const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 8), child: Text('MARQUE AS OPÇÕES DESEJADAS', style: TextStyle(color: suave, fontSize: 12.5))),
                const Divider(height: 1, color: linha),
                for (final o in opcoes) ...[
                  CheckboxListTile(
                    value: marcados.contains(o), activeColor: ouro, checkColor: const Color(0xFF1B1408), controlAffinity: ListTileControlAffinity.leading,
                    title: Text(o, style: const TextStyle(fontSize: 16.5)),
                    onChanged: (v) => setState(() => v == true ? marcados.add(o) : marcados.remove(o)),
                  ),
                  const Divider(height: 1, color: linha),
                ],
                Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 6), child: FilledButton(onPressed: salvando ? null : _salvar, style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 48)), child: Text(salvando ? 'Salvando…' : 'Salvar Alterações'))),
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: OutlinedButton(onPressed: () => Navigator.pop(context), style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 48)), child: const Text('descartar alterações'))),
              ]),
      );
}

/// "Pausar Perfil": o perfil some para todos e a pessoa não entra até reativar.
class TelaPausar extends StatefulWidget {
  const TelaPausar({super.key});
  @override
  State<TelaPausar> createState() => _TelaPausarState();
}

class _TelaPausarState extends State<TelaPausar> {
  bool pausando = false;
  String? login;

  @override
  void initState() {
    super.initState();
    login = sb.auth.currentUser?.email;
    WidgetsBinding.instance.addPostFrameCallback((_) => _creditos());
  }

  Future<void> _creditos() async {
    String? txt;
    try {
      final r = await sb.rpc('minha_assinatura');
      final a = (r is List && r.isNotEmpty) ? r.first : r;
      if (a is Map && a['ativa'] == true && a['isento'] != true && a['admin'] != true) txt = 'Você tem ${a['dias_restantes'] ?? 0} dias de créditos restantes.';
    } catch (_) {}
    if (txt == null || !mounted) return;
    await showDialog(context: context, builder: (c) => AlertDialog(
      title: const Text('Créditos Restantes', textAlign: TextAlign.center),
      content: Text('$txt\n\nSua assinatura não é reembolsável.\n\nAo pausar o seu perfil, não haverá reembolso dos créditos não utilizados, que continuarão sendo descontados em dias corridos, mesmo durante o período de pausa.', textAlign: TextAlign.center),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
    ));
  }

  Future<void> _pausar() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Pausar o perfil agora?'),
      content: const Text('Você será desconectado e ninguém verá seu perfil até você entrar de novo e reativar.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Pausar'))],
    ));
    if (ok != true) return;
    setState(() => pausando = true);
    try {
      await sb.rpc('pausar_perfil');
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      await sb.auth.signOut();
    } catch (_) { if (mounted) { aviso(context, 'Não foi possível pausar agora.'); setState(() => pausando = false); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('PAUSAR PERFIL', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
        body: ListView(padding: const EdgeInsets.fromLTRB(22, 24, 22, 24), children: [
          const Center(child: Icon(Icons.pause_circle_outline, size: 92, color: Color(0xFFD98A1F))),
          const SizedBox(height: 8),
          const Text('PAUSAR PERFIL', textAlign: TextAlign.center, style: TextStyle(fontSize: 32, color: Color(0xFFD98A1F), fontWeight: FontWeight.w500)),
          const SizedBox(height: 10),
          const Text('Ao pausar seu perfil, você não conseguirá acessar o app e ninguém conseguirá acessar o seu perfil. Seu perfil e suas fotos ficarão protegidos, bloqueados e inacessíveis.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 15, height: 1.35)),
          const SizedBox(height: 16),
          const Text('Caso você esteja com assinatura ativa, seus créditos continuarão sendo descontados em dias corridos, mesmo com o perfil pausado.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, height: 1.35)),
          const SizedBox(height: 16),
          const Text('Você poderá reativar o seu perfil quando quiser. Basta entrar normalmente no app, com seu e-mail e senha, e tocar em "Reativar meu perfil".', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 15, height: 1.35)),
          const SizedBox(height: 18),
          const Text('Confirme os dados abaixo:', textAlign: TextAlign.center),
          const SizedBox(height: 10),
          const Text('O seu usuário (login) é', textAlign: TextAlign.center, style: TextStyle(color: suave)),
          Text(login ?? '—', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 16),
          const Text('Deseja pausar o seu perfil agora?', textAlign: TextAlign.center, style: TextStyle(color: suave)),
          const SizedBox(height: 14),
          FilledButton(onPressed: pausando ? null : _pausar, style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 50)), child: Text(pausando ? 'Pausando…' : 'Pausar Perfil Agora')),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => Navigator.pop(context), style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 50)), child: const Text('voltar')),
        ]),
      );
}
