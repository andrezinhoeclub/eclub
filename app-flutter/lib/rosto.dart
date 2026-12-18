// Fotos de Rosto: 6 vagas fixas (1 Casal, 2 Mulher, 3 Homem, 4 Casal, 5 Mulher, 6 Homem), privadas.
// Só vê quem o dono liberar, e só pode pedir quem também postou as suas (regra do servidor).
import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'albuns.dart' show TelaMeusAlbuns;
import 'comum.dart';
import 'galeria.dart';
import 'postar.dart';
import 'social.dart' show PerfilMembro;

final _desf = ImageFilter.blur(sigmaX: 7, sigmaY: 7);

class TelaFotosRosto extends StatefulWidget {
  final String? id; // null = as minhas
  const TelaFotosRosto({super.key, this.id});
  @override
  State<TelaFotosRosto> createState() => _TelaFotosRostoState();
}

class _TelaFotosRostoState extends State<TelaFotosRosto> {
  late final String eu = sb.auth.currentUser!.id;
  late final String dono = widget.id ?? eu;
  bool get meu => dono == eu;
  Map<String, dynamic>? perfil;
  Map<String, dynamic> info = {};
  List<Map<String, dynamic>> vagas = [];
  bool carregando = true, ocupado = false;
  List<Map<String, dynamic>> visitas = [];
  final rolagem = ScrollController();
  bool mostrarTopo = false;
  bool _visitaRegistrada = false;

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

  Future<List<Map<String, dynamic>>> _l(String f, Map<String, dynamic> p) async {
    final r = await sb.rpc(f, params: p);
    return (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> carregar() async {
    try { final q = await sb.from('perfis_publicos').select('apelido, tipo, sexo_1, sexo_2, cidade, uf, foto_perfil, procura, detalhes').eq('id', dono).maybeSingle(); perfil = q == null ? null : Map<String, dynamic>.from(q); } catch (_) {}
    try { final l = await _l('fotos_rosto_info', {'p_dono': dono}); info = l.isNotEmpty ? l.first : {}; } catch (_) { info = {}; }
    try { vagas = await _l('fotos_rosto_de', {'p_dono': dono}); } catch (_) { vagas = []; }
    if (meu) {
      try { visitas = await _l('rosto_visitas_minhas', {}); } catch (_) { visitas = []; }
    } else if (!_visitaRegistrada) {
      _visitaRegistrada = true;
      try { await sb.rpc('rosto_visita_registrar', params: {'p_dono': dono}); } catch (_) {}
    }
    if (mounted) setState(() => carregando = false);
  }

  String _tipo(int v) => (v == 1 || v == 4) ? 'Casal' : (v == 2 || v == 5) ? 'Mulher' : 'Homem';
  Color _cor(int v) => (v == 1 || v == 4) ? suave : (v == 2 || v == 5) ? const Color(0xFFE0457B) : const Color(0xFF4A8FD8);

  bool _permitida(int v) {
    final t = '${perfil?['tipo']}';
    if (t == 'solteira') return v == 2 || v == 5;
    if (t == 'solteiro') return v == 3 || v == 6;
    return true;
  }

  Map<String, dynamic>? _da(int v) {
    for (final x in vagas) { if ((x['vaga'] as num).toInt() == v) return x; }
    return null;
  }

  Future<void> _postar(int vaga) async {
    final b = await escolherFoto(context);
    if (b == null || !mounted) return;
    setState(() => ocupado = true);
    try {
      final caminho = await subirFoto(b, album: 'privado', prefixo: 'rosto-');
      final f = await sb.from('fotos').select('id').eq('caminho', caminho).single();
      final velho = await sb.rpc('fotos_rosto_definir', params: {'p_foto': f['id'], 'p_vaga': vaga});
      if (velho is String && velho.isNotEmpty) { try { await sb.storage.from('fotos').remove([velho]); } catch (_) {} }
      if (mounted) aviso(context, 'Foto de rosto salva ✓');
    } catch (_) { if (mounted) aviso(context, 'Não foi possível salvar a foto.'); }
    if (mounted) setState(() => ocupado = false);
    carregar();
  }

  Future<void> _postarNova() async {
    for (var v = 1; v <= 6; v++) {
      if (_permitida(v) && _da(v) == null) { await _postar(v); return; }
    }
    if (mounted) aviso(context, 'Todas as vagas já estão ocupadas. Toque numa foto para removê-la e postar outra.');
  }

  Future<void> _regras() => showDialog<void>(context: context, builder: (d) => AlertDialog(
        backgroundColor: cartao, title: const Text('Fotos de Rosto'),
        content: const SingleChildScrollView(child: Text('As Fotos de Rosto são privadas: só aparecem para quem você liberar, e só pode pedir acesso quem também postou as suas.\n\nÉ preciso rosto à mostra, nítido, claro e desimpedido. A troca só funciona com o álbum ativo.', style: TextStyle(color: suave))),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Ok'))],
      ));

  String _dataVisita(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '';
    String z(int n) => n.toString().padLeft(2, '0');
    return '${z(d.day)}/${z(d.month)}/${d.year} ${z(d.hour)}:${z(d.minute)}h';
  }

  Widget _statusMeu(int total) {
    final casal = perfil?['tipo'] == 'casal';
    final temCasal = vagas.any((x) => x['caminho'] != null && ((x['vaga'] as num).toInt() == 1 || (x['vaga'] as num).toInt() == 4));
    final ativo = total >= 3 && (!casal || temCasal);
    return Column(children: [
      const SizedBox(height: 6),
      const Icon(Icons.face_retouching_natural, size: 64, color: suave),
      const SizedBox(height: 10),
      Text(ativo ? 'SEU ÁLBUM DE FOTOS DE ROSTO ESTÁ ATIVO' : 'SEU ÁLBUM DE FOTOS DE ROSTO NÃO ESTÁ ATIVO', textAlign: TextAlign.center, style: TextStyle(color: ativo ? const Color(0xFF51B36A) : erro, fontWeight: FontWeight.w800, fontSize: 16)),
      const SizedBox(height: 6),
      if (!ativo) ...[
        const Text('Para ativar o seu álbum e poder trocar fotos com outros perfis, poste suas Fotos de Rosto seguindo as seguintes regras:', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 13)),
        const SizedBox(height: 10),
        for (final t in [
          'É obrigatório postar foto com rosto à mostra, no Álbum de Fotos de Rosto.',
          'Os rostos devem estar nítidos, claros e desimpedidos.',
          'É preciso ter no mínimo 3 (três) fotos de rosto para ativar o seu Álbum de Fotos de Rosto.',
          if (casal) 'É obrigatório ter no mínimo uma foto do homem e da mulher juntos, na mesma foto.',
        ]) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: suave, fontSize: 12.5))),
        InkWell(onTap: _regras, child: const Padding(padding: EdgeInsets.all(6), child: Text('Mais informações, clique aqui.', style: TextStyle(color: ouro, fontSize: 12.5)))),
      ] else
        const Text('Você já pode pedir e trocar Fotos de Rosto com outros perfis.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 13)),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: ocupado ? null : _postarNova, child: const Text('Postar Nova Foto de Rosto'))),
      const SizedBox(height: 14),
    ]);
  }

  Widget _visitasMeu() => Container(
        width: double.infinity, margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
        child: Column(children: [
          const Text('Visitas às Fotos de Rosto:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          if (visitas.isEmpty) const Text('Sem registro de visitas nos últimos 7 dias.', style: TextStyle(color: suave))
          else for (final v in visitas) InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${v['visitante']}'))),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
              Avatar(caminho: v['foto_perfil'] as String?, apelido: '${v['apelido']}', tam: 34),
              const SizedBox(width: 10),
              Expanded(child: Text('${v['apelido']}', style: const TextStyle(fontWeight: FontWeight.w600))),
              Text(_dataVisita(v['criado_em'] as String?), style: const TextStyle(color: suave, fontSize: 12)),
            ])),
          ),
        ]),
      );

  Widget _barraTopo() {
    final p = perfil;
    return Positioned(top: 0, left: 0, right: 0, child: Material(color: cartao, elevation: 4, child: InkWell(
      onTap: () => rolagem.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Row(children: [
        Avatar(caminho: p?['foto_perfil'] as String?, apelido: '${p?['apelido'] ?? ''}', tam: 34),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p?['apelido'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const Text('FOTOS DE ROSTO', style: TextStyle(color: suave, fontSize: 11, letterSpacing: .5)),
        ])),
        const Text('TOPO', style: TextStyle(color: ouro, fontWeight: FontWeight.w800, fontSize: 12)),
        const Icon(Icons.keyboard_arrow_up, color: ouro),
      ])),
    )));
  }

  Future<void> _remover(int vaga) async {
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      backgroundColor: cartao, title: const Text('Remover foto?'), content: Text('Remover a foto da vaga $vaga?', style: const TextStyle(color: suave)),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remover', style: TextStyle(color: erro)))],
    ));
    if (ok != true) return;
    try {
      final velho = await sb.rpc('fotos_rosto_remover', params: {'p_vaga': vaga});
      if (velho is String && velho.isNotEmpty) { try { await sb.storage.from('fotos').remove([velho]); } catch (_) {} }
    } catch (_) { if (mounted) aviso(context, 'Não foi possível remover.'); }
    carregar();
  }

  Future<void> _pedir() async {
    try { await sb.rpc('pedir_album', params: {'p_album': info['album_id']}); if (mounted) aviso(context, 'Pedido enviado.'); }
    catch (e) { if (mounted) aviso(context, '$e'.contains('primeiro você precisa') ? 'Primeiro poste as suas Fotos de Rosto.' : 'Não foi possível enviar o pedido.'); }
    carregar();
  }

  Future<void> _cancelar() async {
    try { await sb.rpc('cancelar_pedido_album', params: {'p_album': info['album_id']}); } catch (_) {}
    carregar();
  }

  Widget _faixa(String t, Color c) => Container(
        width: double.infinity, margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
        child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
      );

  Widget _cartaoMembro() {
    final p = perfil!;
    final casal = p['tipo'] == 'casal';
    return Container(
      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
      child: Row(children: [
        Avatar(caminho: p['foto_perfil'] as String?, apelido: '${p['apelido']}', tam: 52),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(children: [
            for (final s in [p['sexo_1'], if (casal) p['sexo_2']]) if (s != null) TextSpan(text: '${s == 'M' ? '♂' : '♀'} ', style: TextStyle(color: s == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B))),
            TextSpan(text: '${p['apelido']}'),
          ]), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          Text('${p['cidade'] ?? ''} . ${p['uf'] ?? ''}', style: const TextStyle(color: suave, fontSize: 12.5)),
        ])),
      ]),
    );
  }

  Widget _vagaLocked(Map<String, dynamic>? x) {
    final m = x?['miniatura'] as String?;
    return Stack(fit: StackFit.expand, children: [
      Container(color: cartao2),
      if (m != null && m.contains(','))
        ImageFiltered(imageFilter: _desf, child: Transform.scale(scale: 1.25, child: reinv(Image.memory(base64Decode(m.split(',').last), fit: BoxFit.cover, gaplessPlayback: true)))),
      Container(color: const Color(0x66000000)),
      const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.lock_outline, color: Colors.white70, size: 26), SizedBox(height: 4), Text('FOTO\nPRIVADA', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 13)), Text('ACESSO RESTRITO', style: TextStyle(color: Colors.white54, fontSize: 7.5))])),
    ]);
  }

  Widget _celula(int v) {
    final x = _da(v);
    final liberada = x != null && (meu || x['liberada'] == true) && x['caminho'] != null;
    final Widget quadro;
    if (meu) {
      quadro = InkWell(
        onTap: ocupado ? null : () => x == null ? _postar(v) : _remover(v),
        child: x == null
            ? Container(decoration: BoxDecoration(color: cartao2, border: Border.all(color: linha)), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: const [Icon(Icons.add_a_photo_outlined, color: suave), SizedBox(height: 4), Text('Postar', style: TextStyle(color: suave, fontSize: 12))])))
            : FotoProtegida(caminho: '${x['caminho']}', nitida: true),
      );
    } else if (liberada) {
      final comFoto = vagas.where((y) => y['caminho'] != null).toList();
      quadro = FotoProtegida(caminho: '${x!['caminho']}', aoAbrir: () => abrirGaleria(context, [for (final y in comFoto) ItemGaleria('${y['caminho']}', dono: dono)], comFoto.indexOf(x)));
    } else {
      quadro = _vagaLocked(x);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: SizedBox.expand(child: quadro))),
      const SizedBox(height: 4),
      Text('$v. ${_tipo(v)}', style: TextStyle(color: _cor(v), fontWeight: FontWeight.w700, fontSize: 13.5)),
      Text(meu ? (x == null ? 'vaga livre' : 'toque para remover') : liberada ? 'liberada' : 'sem validação', style: TextStyle(color: liberada ? const Color(0xFF51B36A) : suave, fontSize: 11.5)),
    ]);
  }

  Widget _rodape() {
    final tenho = ((info['eu_tenho'] ?? 0) as num) > 0;
    final status = '${info['status'] ?? ''}';
    if (meu || info['acesso'] == true || vagas.isEmpty) return const SizedBox();
    Widget caixa(List<Widget> f) => Container(
          width: double.infinity, margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
          child: Column(children: f),
        );
    if (!tenho) {
      return caixa([
        const Icon(Icons.lock, size: 70, color: linha),
        const SizedBox(height: 10),
        const Text('Para trocar Fotos de Rosto, primeiro você precisa postar as suas Fotos de Rosto.', textAlign: TextAlign.center, style: TextStyle(color: erro, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        FilledButton(onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaFotosRosto())); carregar(); }, child: const Text('Postar Foto de Rosto')),
      ]);
    }
    if (status == 'pendente') {
      return caixa([
        const Text('Pedido enviado. Aguardando o membro responder.', textAlign: TextAlign.center, style: TextStyle(color: suave)),
        TextButton(onPressed: _cancelar, child: const Text('Cancelar meu pedido', style: TextStyle(color: suave))),
      ]);
    }
    return caixa([
      const Text('Só quem o membro liberar consegue ver.', textAlign: TextAlign.center, style: TextStyle(color: suave)),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: _pedir, child: const Text('Pedir acesso às Fotos de Rosto'))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final sai = (perfil?['detalhes'] is Map) ? perfil!['detalhes'] as Map : const {};
    final casal = perfil?['tipo'] == 'casal';
    final total = ((info['total'] ?? 0) as num).toInt();
    final lista = meu ? [for (var v = 1; v <= 6; v++) if (_permitida(v)) v] : [for (final x in vagas) (x['vaga'] as num).toInt()];
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('FOTOS DE ROSTO')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : Stack(children: [ListView(controller: rolagem, padding: const EdgeInsets.fromLTRB(10, 10, 10, 30), children: [
              if (perfil != null) ...[
                if (perfil!['procura'] is List && (perfil!['procura'] as List).isNotEmpty) _faixa('Procura ${(perfil!['procura'] as List).join(', ')}.', const Color(0xFF8E3AAE)),
                if (sai['sai_sozinho_1'] == true) _faixa('${perfil!['sexo_1'] == 'F' ? 'Ela é liberada' : 'Ele é liberado'} para sair ${perfil!['sexo_1'] == 'F' ? 'sozinha' : 'sozinho'}.', perfil!['sexo_1'] == 'F' ? const Color(0xFFD63AB4) : const Color(0xFF2F94D8)),
                if (casal && sai['sai_sozinho_2'] == true) _faixa('${perfil!['sexo_2'] == 'M' ? 'Ele é liberado' : 'Ela é liberada'} para sair ${perfil!['sexo_2'] == 'M' ? 'sozinho' : 'sozinha'}.', perfil!['sexo_2'] == 'M' ? const Color(0xFF2F94D8) : const Color(0xFFD63AB4)),
                _cartaoMembro(),
              ],
              if (meu) _statusMeu(total),
              Container(
                width: double.infinity, padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [const Icon(Icons.lock, size: 16, color: suave), const SizedBox(width: 6), Text('$total ${total == 1 ? 'Foto de Rosto Ativa' : 'Fotos de Rosto Ativas'}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))]),
                  const SizedBox(height: 4),
                  Text(meu ? 'Estas fotos são Privadas e só podem ser visualizadas por perfis com permissão.' : 'Estas fotos são Privadas e só podem ser visualizadas por perfis com permissão.', style: const TextStyle(color: suave, fontSize: 12.5)),
                ]),
              ),
              if (lista.isEmpty)
                Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(meu ? 'Nenhuma vaga disponível.' : 'Este membro ainda não postou Fotos de Rosto.', style: const TextStyle(color: suave))))
              else
                GridView.count(
                  crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 10, mainAxisSpacing: 12, childAspectRatio: .78,
                  children: [for (final v in lista) _celula(v)],
                ),
              if (meu) Padding(padding: const EdgeInsets.only(top: 14), child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TelaMeusAlbuns())),
                icon: const Text('🔓'), label: const Text('Pedidos de acesso e álbuns privados'),
              )),
              _rodape(),
              if (meu) _visitasMeu(),
            ]), if (mostrarTopo) _barraTopo()]),
    );
  }
}
