// Álbuns privados: meus álbuns, pedidos (liberar / não liberar), álbuns dos outros. Acesso liberado dura 24 h (regra do servidor).
import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'comum.dart';
import 'galeria.dart';
import 'postar.dart';
import 'social.dart';

/// Confirmação de maioridade antes de abrir qualquer álbum privado (uma vez por aparelho).
Future<bool> confirmar18Albuns(BuildContext context) async => true;

final _desfoque = ImageFilter.blur(sigmaX: 7, sigmaY: 7);

String _ate(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return 'sem limite';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class TelaMeusAlbuns extends StatefulWidget {
  const TelaMeusAlbuns({super.key});
  @override
  State<TelaMeusAlbuns> createState() => _TelaMeusAlbunsState();
}

class _TelaMeusAlbunsState extends State<TelaMeusAlbuns> {
  List<Map<String, dynamic>> albuns = [];
  List<Map<String, dynamic>> acessos = [];
  Map<int, List<Map<String, dynamic>>> fotos = {};
  bool carregando = true, liberado = false;
  final nome = TextEditingController();

  @override
  void initState() {
    super.initState();
    confirmar18Albuns(context).then((ok) { if (!ok) { if (mounted) Navigator.pop(context); } else { liberado = true; carregar(); } });
  }

  Future<List<Map<String, dynamic>>> _l(String f, [Map<String, dynamic>? p]) async => ((await sb.rpc(f, params: p)) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<void> carregar() async {
    try {
      albuns = await _l('meus_albuns');
      acessos = await _l('meus_albuns_acessos');
      final r = await sb.from('fotos').select('id, caminho, album_id').eq('dono', sb.auth.currentUser!.id).eq('album', 'privado').order('criado_em', ascending: false);
      fotos = {};
      for (final f in (r as List)) { (fotos[(f['album_id'] as num).toInt()] ??= []).add(Map<String, dynamic>.from(f as Map)); }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
    carregarNotif();
  }

  Future<void> criar() async {
    final n = nome.text.trim();
    if (n.isEmpty) { aviso(context, 'Escreva o nome do álbum.'); return; }
    try { await sb.rpc('criar_album', params: {'p_nome': n}); nome.clear(); aviso(context, 'Álbum criado ✓'); carregar(); } catch (e) { aviso(context, 'Não foi possível criar (limite de 10 álbuns?).'); }
  }

  Future<void> addFoto(int id) async {
    final b = await escolherFoto(context);
    if (b == null || !mounted) return;
    try { await subirFoto(b, album: 'privado', prefixo: 'priv-', albumId: id); aviso(context, 'Foto adicionada ✓'); carregar(); } catch (_) { aviso(context, 'Não foi possível enviar a foto.'); }
  }

  Future<void> renomear(Map<String, dynamic> a) async {
    final c = TextEditingController(text: '${a['nome']}');
    final n = await showDialog<String>(context: context, builder: (d) => AlertDialog(backgroundColor: cartao, title: const Text('Renomear álbum'), content: TextField(controller: c, maxLength: 40), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Salvar'))]));
    if (n == null || n.isEmpty) return;
    try { await sb.rpc('renomear_album', params: {'p_album': a['id'], 'p_nome': n}); carregar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível renomear.'); }
  }

  Future<void> apagar(Map<String, dynamic> a) async {
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(backgroundColor: cartao, title: const Text('Apagar álbum?'), content: Text('O álbum "${a['nome']}" e suas fotos serão apagados.', style: const TextStyle(color: suave)), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Apagar', style: TextStyle(color: erro)))]));
    if (ok != true) return;
    try { await sb.rpc('apagar_album', params: {'p_album': a['id']}); carregar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível apagar.'); }
  }

  final prazos = <String, String>{};
  static const _opPrazo = [['', 'Sem limite'], ['24', '24 horas'], ['72', '3 dias'], ['168', '7 dias']];

  Future<void> tirarAcesso(Map<String, dynamic> p) async {
    try { await sb.rpc('tirar_acesso_album', params: {'p_album': p['album_id'], 'p_membro': p['membro']}); if (mounted) aviso(context, 'Acesso removido.'); carregar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível.'); }
  }

  Future<void> responder(Map<String, dynamic> p, bool sim) async {
    final h = prazos['${p['album_id']}-${p['membro']}'] ?? '';
    try { await sb.rpc('responder_pedido_album', params: {'p_album': p['album_id'], 'p_solicitante': p['membro'], 'p_aceitar': sim, 'p_horas': sim && h.isNotEmpty ? int.parse(h) : null}); carregar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível responder.'); }
  }

  Future<void> fotoOpc(Map<String, dynamic> f) async {
    final atual = (f['album_id'] as num?)?.toInt();
    final op = await showModalBottomSheet<String>(context: context, backgroundColor: cartao, builder: (c) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Padding(padding: EdgeInsets.all(12), child: Text('Mover esta foto para', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
      for (final al in albuns) if ((al['id'] as num).toInt() != atual) ListTile(leading: const Text('🔒'), title: Text('${al['nome']}'), onTap: () => Navigator.pop(c, 'a${al['id']}')),
      ListTile(leading: const Text('📸'), title: const Text('Fotolog (público)'), onTap: () => Navigator.pop(c, 'publico')),
      ListTile(leading: const Icon(Icons.delete_outline, color: erro), title: const Text('Apagar foto', style: TextStyle(color: erro)), onTap: () => Navigator.pop(c, 'apagar')),
    ]))));
    if (op == null) return;
    try {
      if (op == 'apagar') {
        await sb.from('fotos').delete().eq('id', f['id']); try { await sb.storage.from('fotos').remove(['${f['caminho']}']); } catch (_) {}
      } else if (op == 'publico') {
        final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(backgroundColor: cartao, title: const Text('Mover para o Fotolog?'), content: const Text('🚫 No Fotolog é proibido rosto à mostra. Se esta foto mostra rosto, não mova: envie de novo pelo Fotolog para o app esconder o rosto.', style: TextStyle(color: suave)), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Mover'))]));
        if (ok != true) return;
        await sb.from('fotos').update({'album': 'publico'}).eq('id', f['id']);
      } else {
        await sb.rpc('mover_foto_album', params: {'p_foto': f['id'], 'p_album': int.parse(op.substring(1))});
      }
      if (mounted) aviso(context, op == 'apagar' ? 'Foto apagada.' : 'Foto movida ✓');
      carregar();
    } catch (_) { if (mounted) aviso(context, 'Não foi possível.'); }
  }

  @override
  Widget build(BuildContext context) {
    final pedidos = acessos.where((a) => a['status'] == 'pendente').toList();
    final ativos = acessos.where((a) => a['status'] == 'aceito').toList();
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('Álbuns privados')),
      body: !liberado || carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : ListView(padding: const EdgeInsets.all(12), children: [
              const Text('Só quem você liberar vê estes álbuns. Toda foto passa pela proteção de rostos antes de ser enviada.', style: TextStyle(color: suave, fontSize: 12.5)),
              if (pedidos.isNotEmpty) ...[
                const Padding(padding: EdgeInsets.only(top: 14, bottom: 4), child: Text('Pedidos de acesso', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
                for (final p in pedidos)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
                    child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['membro']}'))), child: Text('${p['apelido']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      Text('quer ver o álbum "${p['album']}"', style: const TextStyle(color: suave, fontSize: 12)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        const Text('Liberar por:', style: TextStyle(color: suave, fontSize: 12.5)),
                        DropdownButton<String>(
                          value: prazos['${p['album_id']}-${p['membro']}'] ?? '', dropdownColor: cartao2, isDense: true,
                          items: [for (final o in _opPrazo) DropdownMenuItem(value: o[0], child: Text(o[1]))],
                          onChanged: (v) => setState(() => prazos['${p['album_id']}-${p['membro']}'] = v ?? ''),
                        ),
                        FilledButton(onPressed: () => responder(p, true), style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408)), child: const Text('Liberar')),
                        TextButton(onPressed: () => responder(p, false), child: const Text('Recusar', style: TextStyle(color: suave))),
                      ]),
                    ])),
                  ),
              ],
              const Padding(padding: EdgeInsets.only(top: 14, bottom: 4), child: Text('Meus álbuns', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
              if (albuns.isEmpty) const Text('Você ainda não tem álbum privado. Crie um abaixo.', style: TextStyle(color: suave)),
              for (final a in albuns)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('🔒 ${a['nome']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => renomear(a)),
                      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 20, color: erro), onPressed: () => apagar(a)),
                    ]),
                    Text('${(fotos[(a['id'] as num).toInt()] ?? []).length} foto(s)', style: const TextStyle(color: suave, fontSize: 12)),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
                      itemCount: (fotos[(a['id'] as num).toInt()] ?? []).length + 1,
                      itemBuilder: (c, i) {
                        final l = fotos[(a['id'] as num).toInt()] ?? [];
                        if (i == l.length) return InkWell(onTap: () => addFoto((a['id'] as num).toInt()), child: Container(decoration: BoxDecoration(color: cartao2, borderRadius: BorderRadius.circular(8), border: Border.all(color: linha)), child: const Icon(Icons.add_a_photo_outlined, color: ouro)));
                        return GestureDetector(onLongPress: () => fotoOpc(l[i]), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoProtegida(caminho: '${l[i]['caminho']}', aoAbrir: () => abrirGaleria(context, [for (final g in l) ItemGaleria('${g['caminho']}')], i))));
                      },
                    ),
                    const Text('Segure uma foto para mover para outro álbum, para o Fotolog ou apagar.', style: TextStyle(color: suave, fontSize: 11)),
                  ]),
                ),
              Row(children: [
                Expanded(child: TextField(controller: nome, maxLength: 40, decoration: const InputDecoration(hintText: 'Nome do novo álbum', counterText: ''))),
                const SizedBox(width: 8),
                FilledButton(onPressed: criar, style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408)), child: const Text('Criar')),
              ]),
              if (ativos.isNotEmpty) ...[
                const Padding(padding: EdgeInsets.only(top: 18, bottom: 4), child: Text('Quem está vendo agora', style: TextStyle(color: ouro, fontWeight: FontWeight.w700))),
                for (final p in ativos)
                  ListTile(
                    dense: true,
                    title: Text('${p['apelido']}'),
                    subtitle: Text('álbum "${p['album']}" · acesso ${p['expira_em'] == null ? 'sem limite de tempo' : 'até ${_ate(p['expira_em'] as String?)}'}', style: const TextStyle(color: suave, fontSize: 12)),
                    trailing: TextButton(onPressed: () => tirarAcesso(p), child: const Text('Tirar acesso', style: TextStyle(color: suave))),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${p['membro']}'))),
                  ),
              ],
              const SizedBox(height: 30),
            ]),
    );
  }
}

/// Seção "Álbuns privados" no perfil de outro membro.
class AlbunsDe extends StatefulWidget {
  final String dono;
  const AlbunsDe({super.key, required this.dono});
  @override
  State<AlbunsDe> createState() => _AlbunsDeState();
}

class _AlbunsDeState extends State<AlbunsDe> {
  List<Map<String, dynamic>> lista = [];
  final Map<int, List<Map<String, dynamic>>> conteudo = {};
  bool carregando = true, ok18 = false;

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      lista = ((await sb.rpc('albuns_de', params: {'p_dono': widget.dono})) as List).map((e) => Map<String, dynamic>.from(e as Map)).where((e) => e['nome'] != 'Fotos de Rosto').toList();
      final sp = await SharedPreferences.getInstance();
      ok18 = sp.getBool('privado18') == true;
      if (ok18) {
        for (final a in lista) {
          final id = (a['id'] as num).toInt();
          if (a['acesso'] == true) {
            final r = await sb.from('fotos').select('caminho').eq('album_id', id).eq('album', 'privado').order('criado_em', ascending: false);
            conteudo[id] = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          } else {
            conteudo[id] = ((await sb.rpc('album_miniaturas', params: {'p_album': id})) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          }
        }
      }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> pedir(Map<String, dynamic> a) async {
    try { await sb.rpc('pedir_album', params: {'p_album': a['id']}); if (mounted) aviso(context, 'Pedido enviado.'); } catch (_) { if (mounted) aviso(context, 'Não foi possível enviar o pedido.'); }
    carregar();
  }

  Future<void> cancelar(Map<String, dynamic> a) async {
    try { await sb.rpc('cancelar_pedido_album', params: {'p_album': a['id']}); } catch (_) {}
    carregar();
  }

  @override
  Widget build(BuildContext context) {
    if (carregando || lista.isEmpty) return const SizedBox();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.fromLTRB(4, 18, 4, 8), child: Text('Álbuns privados', style: TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: 15))),
      if (!ok18)
        Container(
          width: double.infinity, padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
          child: Column(children: [
            Text('Este membro tem ${lista.length} álbum(ns) privado(s).', style: const TextStyle(color: suave)),
            TextButton(onPressed: () async { if (await confirmar18Albuns(context)) { setState(() => carregando = true); carregar(); } }, child: const Text('Ver álbuns (maiores de 18)', style: TextStyle(color: ouro))),
          ]),
        )
      else
        for (final a in lista)
          Container(
            width: double.infinity, margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('${a['acesso'] == true ? '🔓' : '🔒'} ${a['nome']}', style: const TextStyle(fontWeight: FontWeight.w700))), Text('${a['fotos']} foto(s)', style: const TextStyle(color: suave, fontSize: 12))]),
              const SizedBox(height: 8),
              if (a['acesso'] == true)
                GridView.builder(
                  shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
                  itemCount: (conteudo[(a['id'] as num).toInt()] ?? []).length,
                  itemBuilder: (c, i) => ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoProtegida(caminho: '${conteudo[(a['id'] as num).toInt()]![i]['caminho']}', aoAbrir: () => abrirGaleria(context, [for (final g in conteudo[(a['id'] as num).toInt()]!) ItemGaleria('${g['caminho']}')], i))),
                )
              else ...[
                GridView.builder(
                  shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
                  itemCount: (conteudo[(a['id'] as num).toInt()] ?? []).length,
                  itemBuilder: (c, i) {
                    final m = conteudo[(a['id'] as num).toInt()]![i]['miniatura'] as String?;
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(fit: StackFit.expand, children: [
                        Container(color: cartao2),
                        if (m != null && m.contains(','))
                          ImageFiltered(imageFilter: _desfoque, child: Transform.scale(scale: 1.25, child: reinv(Image.memory(base64Decode(m.split(',').last), fit: BoxFit.cover, gaplessPlayback: true)))),
                        const Center(child: Text('🔒', style: TextStyle(fontSize: 22))),
                      ]),
                    );
                  },
                ),
                const SizedBox(height: 8),
                if (a['status'] == 'pendente') ...[
                  const Text('Pedido enviado. Aguardando o membro responder.', style: TextStyle(color: suave, fontSize: 13)),
                  TextButton(onPressed: () => cancelar(a), child: const Text('Cancelar meu pedido', style: TextStyle(color: suave))),
                ] else ...[
                  const Text('Só quem o membro liberar consegue ver.', style: TextStyle(color: suave, fontSize: 13)),
                  const SizedBox(height: 4),
                  SizedBox(width: double.infinity, child: FilledButton(onPressed: () => pedir(a), style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: const Color(0xFF1B1408)), child: const Text('Pedir acesso a este álbum'))),
                ],
              ],
            ]),
          ),
    ]);
  }
}
