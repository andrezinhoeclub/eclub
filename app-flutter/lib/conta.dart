// Conta: Segurança (código de 4 dígitos, aparelhos, senha, excluir conta), Perfis bloqueados, Suporte e Convites.
import 'package:flutter/material.dart';
import 'comum.dart';

const _siteConta = 'https://comunidadeliberal.com.br/';

Future<List<Map<String, dynamic>>> _rows(String nome, [Map<String, dynamic>? p]) async {
  final r = await sb.rpc(nome, params: p);
  return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

Widget _secao(String t) => Padding(padding: const EdgeInsets.only(top: 22, bottom: 6), child: Text(t, style: const TextStyle(color: ouro, fontSize: 15, fontWeight: FontWeight.w700)));

// ------------------------------------------------------------ Segurança
class TelaSeguranca extends StatefulWidget {
  const TelaSeguranca({super.key});
  @override
  State<TelaSeguranca> createState() => _TelaSegurancaState();
}

class _TelaSegurancaState extends State<TelaSeguranca> {
  bool temCodigo = false, carregando = true;
  List<Map<String, dynamic>> aparelhos = [];
  final cod1 = TextEditingController(), cod2 = TextEditingController();

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final r = await sb.rpc('estado_sessao');
      final l = (r is List && r.isNotEmpty) ? r.first : r;
      temCodigo = l is Map && l['tem_codigo'] == true;
    } catch (_) {}
    try { aparelhos = await _rows('meus_aparelhos'); } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> salvarCodigo() async {
    final a = cod1.text.trim(), b = cod2.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(a)) { aviso(context, 'Digite 4 números.'); return; }
    if (a != b) { aviso(context, 'Os dois códigos estão diferentes.'); return; }
    try { await sb.rpc('definir_codigo', params: {'p_codigo': a}); cod1.clear(); cod2.clear(); if (mounted) aviso(context, 'Código salvo ✓'); carregar(); }
    catch (_) { if (mounted) aviso(context, 'Não foi possível salvar o código.'); }
  }

  Future<void> removerCodigo() async {
    try { await sb.rpc('remover_codigo'); if (mounted) aviso(context, 'Código removido.'); carregar(); }
    catch (_) { if (mounted) aviso(context, 'Não foi possível remover.'); }
  }

  Future<void> trocarSenha() async {
    final email = sb.auth.currentUser?.email;
    if (email == null) return;
    try { await sb.auth.resetPasswordForEmail(email, redirectTo: '${_siteConta}entrar.html'); if (mounted) aviso(context, 'Enviamos um e-mail para você criar uma senha nova ✓'); }
    catch (_) { if (mounted) aviso(context, 'Não foi possível enviar agora.'); }
  }

  Future<void> excluirConta() async {
    final palavra = TextEditingController(), senha = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: cartao,
          title: const Text('Excluir minha conta'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Isso apaga tudo para sempre: perfil, fotos, mensagens e publicações. Não dá para desfazer.', style: TextStyle(color: suave, fontSize: 13)),
            const SizedBox(height: 10),
            TextField(controller: palavra, onChanged: (_) => set(() {}), decoration: const InputDecoration(hintText: 'Escreva EXCLUIR')),
            const SizedBox(height: 8),
            TextField(controller: senha, obscureText: true, onChanged: (_) => set(() {}), decoration: const InputDecoration(hintText: 'Sua senha')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            TextButton(onPressed: palavra.text.trim().toUpperCase() == 'EXCLUIR' && senha.text.length >= 6 ? () => Navigator.pop(c, true) : null, child: const Text('Excluir tudo para sempre', style: TextStyle(color: erro))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final r = await sb.functions.invoke('excluir-conta', body: {'senha': senha.text});
      final d = r.data;
      if (d is Map && d['erro'] != null) { if (mounted) aviso(context, '${d['erro']}'); return; }
      if (mounted) { aviso(context, 'Sua conta foi excluída. Até mais!'); Navigator.of(context).popUntil((r) => r.isFirst); }
      await sb.auth.signOut();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível excluir agora. Confira a senha e tente de novo.'); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Segurança e conta')),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(padding: const EdgeInsets.all(16), children: [
                _secao('Código de 4 dígitos'),
                Text(temCodigo ? 'Você tem um código. Ele destranca o app depois de um tempo sem uso.' : 'Crie um código para destrancar o app sem digitar e-mail e senha.', style: const TextStyle(color: suave, fontSize: 13)),
                const SizedBox(height: 8),
                TextField(controller: cod1, keyboardType: TextInputType.number, obscureText: true, maxLength: 4, decoration: InputDecoration(hintText: temCodigo ? 'Novo código' : 'Código (4 números)', counterText: '')),
                const SizedBox(height: 8),
                TextField(controller: cod2, keyboardType: TextInputType.number, obscureText: true, maxLength: 4, decoration: const InputDecoration(hintText: 'Repita o código', counterText: '')),
                const SizedBox(height: 8),
                FilledButton(onPressed: salvarCodigo, child: Text(temCodigo ? 'Trocar código' : 'Salvar código')),
                if (temCodigo) TextButton(onPressed: removerCodigo, child: const Text('Remover código', style: TextStyle(color: suave))),
                _secao('Senha'),
                OutlinedButton(onPressed: trocarSenha, child: const Text('Enviar e-mail para trocar a senha')),
                _secao('Aparelhos conectados'),
                if (aparelhos.isEmpty) const Text('Nenhum aparelho listado.', style: TextStyle(color: suave)),
                for (final a in aparelhos)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${a['este'] == true ? '📍 Este aparelho · ' : ''}${_nomeAparelho('${a['aparelho'] ?? ''}')}'),
                    subtitle: Text('usado ${tempo(a['ultimo_uso'] as String?)}', style: const TextStyle(color: suave, fontSize: 12)),
                    trailing: a['este'] == true ? null : TextButton(onPressed: () async { try { await sb.rpc('desconectar_aparelho', params: {'p_id': a['id']}); } catch (_) {} carregar(); }, child: const Text('Desconectar')),
                  ),
                if (aparelhos.any((a) => a['este'] != true)) TextButton(onPressed: () async { try { await sb.rpc('desconectar_aparelho', params: {'p_id': null}); } catch (_) {} carregar(); }, child: const Text('Desconectar todos os outros')),
                _secao('Excluir minha conta'),
                const Text('Apaga a conta e todos os seus dados para sempre.', style: TextStyle(color: suave, fontSize: 13)),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: excluirConta, style: OutlinedButton.styleFrom(side: const BorderSide(color: erro)), child: const Text('Quero excluir minha conta', style: TextStyle(color: erro))),
                const SizedBox(height: 30),
              ]),
      );

  String _nomeAparelho(String ua) {
    final tipo = RegExp('iPhone|Android.*Mobile|Mobile').hasMatch(ua) ? 'Celular' : RegExp('iPad|Tablet|Android').hasMatch(ua) ? 'Tablet' : 'Computador';
    final so = ua.contains('Android') ? 'Android' : ua.contains('iPhone') || ua.contains('iPad') ? 'iOS' : ua.contains('Windows') ? 'Windows' : ua.contains('Mac OS') ? 'Mac' : '';
    return [tipo, so].where((e) => e.isNotEmpty).join(' · ');
  }
}

// ------------------------------------------------------------ Perfis bloqueados
class TelaBloqueados extends StatefulWidget {
  const TelaBloqueados({super.key});
  @override
  State<TelaBloqueados> createState() => _TelaBloqueadosState();
}

class _TelaBloqueadosState extends State<TelaBloqueados> {
  List<Map<String, dynamic>> lista = [];
  bool carregando = true;
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final b = await sb.from('bloqueios').select('bloqueado').eq('quem', eu);
      final ids = (b as List).map((e) => '${e['bloqueado']}').toList();
      if (ids.isEmpty) { lista = []; }
      else {
        final p = await sb.from('perfis').select('id, apelido').inFilter('id', ids);
        lista = (p as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        final achados = lista.map((e) => '${e['id']}').toSet();
        for (final i in ids) { if (!achados.contains(i)) lista.add({'id': i, 'apelido': 'Perfil'}); }
      }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Perfis bloqueados')),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : lista.isEmpty
                ? const Center(child: Text('Você não bloqueou ninguém.', style: TextStyle(color: suave)))
                : ListView(children: [
                    for (final p in lista)
                      ListTile(
                        title: Text('${p['apelido']}'),
                        trailing: TextButton(
                          onPressed: () async { try { await sb.from('bloqueios').delete().eq('quem', eu).eq('bloqueado', p['id']); if (mounted) aviso(context, 'Desbloqueado ✓'); } catch (_) {} carregar(); },
                          child: const Text('Desbloquear'),
                        ),
                      ),
                  ]),
      );
}

// ------------------------------------------------------------ Suporte
class TelaSuporte extends StatefulWidget {
  const TelaSuporte({super.key});
  @override
  State<TelaSuporte> createState() => _TelaSuporteState();
}

class _TelaSuporteState extends State<TelaSuporte> {
  List<Map<String, dynamic>> chamados = [];
  bool carregando = true;
  static const _rot = {'aberto': 'Aguardando resposta', 'respondido': 'Respondido', 'fechado': 'Encerrado'};

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try { chamados = await _rows('meus_chamados'); } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Suporte')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408), icon: const Icon(Icons.add), label: const Text('Novo atendimento'),
          onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const NovoChamado())); carregar(); },
        ),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : chamados.isEmpty
                ? const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('Nenhum atendimento ainda. Toque em "Novo atendimento" para falar com a administração.', textAlign: TextAlign.center, style: TextStyle(color: suave))))
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: chamados.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: linha),
                    itemBuilder: (c, i) {
                      final x = chamados[i];
                      return ListTile(
                        title: Text('${x['assunto']}${x['lido'] == false ? '  • resposta nova' : ''}', style: TextStyle(fontWeight: x['lido'] == false ? FontWeight.w800 : FontWeight.w600)),
                        subtitle: Text('${_rot['${x['status']}'] ?? x['status']} · ${x['ultima'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 12)),
                        onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => ConversaChamado(chamado: x))); carregar(); },
                      );
                    },
                  ),
      );
}

class NovoChamado extends StatefulWidget {
  const NovoChamado({super.key});
  @override
  State<NovoChamado> createState() => _NovoChamadoState();
}

class _NovoChamadoState extends State<NovoChamado> {
  static const assuntos = ['Denúncia de perfil ou golpe', 'Verificação do perfil', 'Assinatura e pagamento', 'Problema para entrar ou senha', 'Fotos e álbum', 'Eventos e lugares', 'Erro no app', 'Sugestão', 'Outro assunto'];
  String? assunto;
  final txt = TextEditingController();
  bool ocupado = false;

  Future<void> enviar() async {
    if (assunto == null) { aviso(context, 'Escolha o assunto.'); return; }
    if (txt.text.trim().length < 5) { aviso(context, 'Escreva a sua mensagem.'); return; }
    setState(() => ocupado = true);
    try {
      await sb.rpc('abrir_chamado', params: {'p_assunto': assunto, 'p_texto': txt.text.trim()});
      if (mounted) { aviso(context, 'Enviado ✓ A administração responde por aqui.'); Navigator.pop(context); }
    } catch (_) { if (mounted) { aviso(context, 'Não foi possível enviar agora.'); setState(() => ocupado = false); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Novo atendimento')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          DropdownButtonFormField<String>(
            value: assunto, dropdownColor: cartao, hint: const Text('Escolha o assunto'),
            items: [for (final a in assuntos) DropdownMenuItem(value: a, child: Text(a))],
            onChanged: (v) => setState(() => assunto = v),
          ),
          const SizedBox(height: 10),
          TextField(controller: txt, minLines: 5, maxLines: 10, decoration: const InputDecoration(hintText: 'Escreva a sua mensagem')),
          const SizedBox(height: 14),
          FilledButton(onPressed: ocupado ? null : enviar, child: Text(ocupado ? 'Enviando…' : 'Enviar')),
        ]),
      );
}

class ConversaChamado extends StatefulWidget {
  final Map<String, dynamic> chamado;
  const ConversaChamado({super.key, required this.chamado});
  @override
  State<ConversaChamado> createState() => _ConversaChamadoState();
}

class _ConversaChamadoState extends State<ConversaChamado> {
  List<Map<String, dynamic>> msgs = [];
  bool carregando = true;
  final txt = TextEditingController();

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try { msgs = await _rows('mensagens_chamado', {'p_chamado': widget.chamado['id']}); } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> enviar() async {
    final s = txt.text.trim();
    if (s.isEmpty) return;
    try { await sb.rpc('responder_chamado', params: {'p_chamado': widget.chamado['id'], 'p_texto': s}); txt.clear(); carregar(); }
    catch (_) { if (mounted) aviso(context, 'Não foi possível enviar.'); }
  }

  @override
  Widget build(BuildContext context) {
    final fechado = widget.chamado['status'] == 'fechado';
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text('${widget.chamado['assunto']}')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.all(12), children: [
                  for (final m in msgs)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: m['de_admin'] == true ? cartao2 : cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: m['de_admin'] == true ? ouro : linha)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${m['de_admin'] == true ? '👑 Administração' : (m['autor_apelido'] ?? 'Você')} · ${tempo(m['criado_em'] as String?)}', style: const TextStyle(color: suave, fontSize: 12)),
                        const SizedBox(height: 4),
                        Text('${m['texto']}'),
                      ]),
                    ),
                  if (fechado) const Text('Este atendimento foi encerrado.', style: TextStyle(color: suave)),
                ]),
              ),
              if (!fechado)
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                    child: Row(children: [
                      Expanded(child: TextField(controller: txt, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Responder', isDense: true))),
                      IconButton(onPressed: enviar, icon: const Icon(Icons.send, color: ouro)),
                    ]),
                  ),
                ),
            ]),
    );
  }
}

// ------------------------------------------------------------ Convites
/// Dados do convidado (como no CRS): quem convida declara o perfil e como conhece a pessoa.
class _DadosConv {
  String? tipo, uf, encontros, onde;
  bool get ok => tipo != null && uf != null && encontros != null && onde != null;
}

const _ufsConv = ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'];

Widget _faixaConv(String t) => Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), color: cartao2, child: Text(t, style: const TextStyle(color: suave, fontSize: 12.5)));

Widget _selectConv(String dica, String? valor, List<List<String>> itens, void Function(String) aoMudar) => Container(
      color: cartao, padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DropdownButtonFormField<String>(
        value: valor, isExpanded: true, dropdownColor: cartao, hint: Text(dica, style: const TextStyle(color: suave)),
        decoration: const InputDecoration(border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 14)),
        items: [for (final i in itens) DropdownMenuItem(value: i[0], child: Text(i[1]))],
        onChanged: (v) { if (v != null) aoMudar(v); },
      ),
    );

Widget _blocoDadosConv(_DadosConv d, VoidCallback refresh) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _faixaConv('DADOS DO SEU CONVIDADO'),
      _selectConv('Tipo de Perfil...', d.tipo, const [['casal', 'Casal'], ['solteira', 'Mulher solteira'], ['solteiro', 'Homem solteiro']], (v) { d.tipo = v; refresh(); }),
      const Divider(height: 1, color: linha),
      _selectConv('Estado que reside...', d.uf, [for (final u in _ufsConv) [u, u]], (v) { d.uf = v; refresh(); }),
      _faixaConv('QUANTOS ENCONTROS REAIS VOCÊS TIVERAM?'),
      _selectConv('selecione aqui...', d.encontros, const [['nenhum', 'Nenhum, só nos falamos online'], ['1', '1 encontro'], ['2a5', '2 a 5 encontros'], ['6a10', '6 a 10 encontros'], ['mais10', 'Mais de 10 encontros']], (v) { d.encontros = v; refresh(); }),
      _faixaConv('ONDE VOCÊS SE CONHECERAM?'),
      _selectConv('selecione aqui...', d.onde, const [['evento', 'Em um evento ou balada'], ['amigos', 'Por amigos em comum'], ['trabalho', 'Trabalho ou faculdade'], ['familia', 'Família ou amizade antiga'], ['internet', 'Na internet'], ['outro', 'Outro lugar']], (v) { d.onde = v; refresh(); }),
    ]);

class _TelaConviteEmail extends StatefulWidget {
  const _TelaConviteEmail();
  @override
  State<_TelaConviteEmail> createState() => _TelaConvitesState();
}

class _TelaConvitesState extends State<_TelaConviteEmail> {
  List<Map<String, dynamic>> lista = [];
  bool carregando = true, enviando = false;
  final email = TextEditingController();
  final eu = sb.auth.currentUser!.id;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final r = await sb.from('convites').select('id, email, status, criado_em').eq('padrinho', eu).neq('status', 'cancelado').order('criado_em', ascending: false).limit(100);
      lista = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  final dados = _DadosConv();
  final email2 = TextEditingController();

  Future<void> convidar() async {
    final e = email.text.trim().toLowerCase();
    if (!dados.ok) { aviso(context, 'Preencha os dados do seu convidado.'); return; }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(e)) { aviso(context, 'Digite um e-mail válido.'); return; }
    if (e != email2.text.trim().toLowerCase()) { aviso(context, 'Os e-mails não são iguais.'); return; }
    setState(() => enviando = true);
    try {
      final r = await sb.functions.invoke('convidar', body: {'email': e, 'site': _siteConta});
      final d = r.data;
      if (d is Map && d['erro'] != null) { if (mounted) aviso(context, '${d['erro']}'); }
      else {
        try { await sb.rpc('convite_dados', params: {'p_email': e, 'p_tipo': dados.tipo, 'p_uf': dados.uf, 'p_encontros': dados.encontros, 'p_onde': dados.onde}); } catch (_) {}
        email.clear(); email2.clear();
        if (mounted) aviso(context, (d is Map && d['aviso'] != null) ? '${d['aviso']}' : 'Convite enviado para $e ✓');
      }
    } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar o convite.'); }
    if (mounted) setState(() => enviando = false);
    carregar();
  }

  Future<void> cancelar(dynamic id) async {
    try { await sb.rpc('cancelar_convite', params: {'p_id': id}); if (mounted) aviso(context, 'Convite excluído ✓'); } catch (_) { if (mounted) aviso(context, 'Não foi possível excluir.'); }
    carregar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('CONVITE POR E-MAIL', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
        body: ListView(children: [
          _blocoDadosConv(dados, () => setState(() {})),
          _faixaConv('E-MAIL'),
          Container(color: cartao, padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'E-mail...', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none))),
          const Divider(height: 1, color: linha),
          Container(color: cartao, padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(controller: email2, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'Redigite o e-mail...', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none))),
          Padding(padding: const EdgeInsets.all(16), child: FilledButton(style: FilledButton.styleFrom(shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 14)), onPressed: enviando ? null : convidar, child: Text(enviando ? 'Enviando…' : 'Enviar Convite por E-mail'))),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: _secao('Meus convites (${lista.length})')),
          if (carregando) const Center(child: CircularProgressIndicator(color: ouro)),
          if (!carregando && lista.isEmpty) const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: Text('Você ainda não convidou ninguém.', style: TextStyle(color: suave))),
          for (final c in lista)
            ListTile(
              title: Text('${c['email']}'),
              subtitle: Text('${c['status'] == 'aceito' ? '✅ entrou' : '⏳ aguardando'} · ${tempo(c['criado_em'] as String?)}', style: const TextStyle(color: suave, fontSize: 12)),
              trailing: c['status'] == 'enviado' ? TextButton(onPressed: () => cancelar(c['id']), child: const Text('Excluir')) : null,
            ),
          const SizedBox(height: 20),
        ]),
      );
}

// ---- Convidar amigo: modos de envio (estilo CRS) ----
class TelaConvites extends StatelessWidget {
  const TelaConvites({super.key});
  @override
  Widget build(BuildContext context) {
    Widget modo(IconData ic, String t, String sub, VoidCallback f, {String? selo}) => InkWell(
          onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: const BoxDecoration(color: cartao, border: Border(bottom: BorderSide(color: linha))),
            child: Row(children: [
              Icon(ic, size: 30, color: suave),
              const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(t, style: const TextStyle(fontSize: 17))),
                  if (selo != null) Container(margin: const EdgeInsets.only(left: 8), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFF2F9E44), borderRadius: BorderRadius.circular(4)), child: Text(selo, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
                ]),
                Text(sub, style: const TextStyle(color: suave, fontSize: 13)),
              ])),
              const Icon(Icons.chevron_right, color: suave),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('CONVIDAR AMIGO', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: .5))),
      body: ListView(children: [
        Container(width: double.infinity, padding: const EdgeInsets.all(16), child: const Text('Você é responsável por quem convida!\nSÓ CONVIDE PESSOAS QUE VOCÊ CONHECE PESSOALMENTE!', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 13, height: 1.5))),
        Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), color: cartao2, child: const Text('MODOS DE ENVIO DE CONVITE', style: TextStyle(color: suave, fontSize: 12.5))),
        modo(Icons.mail_outline, 'Convidar por E-mail', 'o convite será enviado por e-mail', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _TelaConviteEmail()))),
      ]),
    );
  }
}
