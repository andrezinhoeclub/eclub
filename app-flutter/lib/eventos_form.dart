// Criar / editar Evento, Agenda e Viagem (mesmas regras do site/APK).
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;
import 'comum.dart';

const _ufsF = ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'];

/// Escolha do tipo (respeitando a regra dos seguidores). Devolve o id criado, se criou.
Future<int?> criarEvento(BuildContext context) async {
  if (!await liberadoParaCriar(context)) return null;
  Map<String, dynamic> r = {'pode': false, 'seguidores': 0, 'minimo': 10};
  try { final x = await sb.rpc('posso_criar_evento'); final l = (x is List && x.isNotEmpty) ? x.first : x; if (l is Map) r = Map<String, dynamic>.from(l); } catch (_) {}
  if (!context.mounted) return null;
  final pode = r['pode'] == true;
  final tipo = await showModalBottomSheet<String>(
    context: context, backgroundColor: cartao,
    builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(
        title: const Text('🎉 Evento', style: TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(pode ? 'Festa, encontro, show. Os membros confirmam presença.' : '🔒 Para criar eventos é preciso ter mais de ${r['minimo']} seguidores (você tem ${r['seguidores']}). Agenda e Viagem estão liberadas.', style: TextStyle(color: pode ? suave : erro)),
        onTap: pode ? () => Navigator.pop(c, 'evento') : null,
      ),
      ListTile(title: const Text('📍 Agenda', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Avise onde e quando vocês vão estar.', style: TextStyle(color: suave)), onTap: () => Navigator.pop(c, 'agenda')),
      ListTile(title: const Text('✈️ Viagem', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Destino, data de ida e de volta.', style: TextStyle(color: suave)), onTap: () => Navigator.pop(c, 'viagem')),
    ])),
  );
  if (tipo == null || !context.mounted) return null;
  return Navigator.push<int>(context, MaterialPageRoute(builder: (_) => TelaFormEvento(tipo: tipo)));
}

class TelaFormEvento extends StatefulWidget {
  final String tipo;
  final Map<String, dynamic>? ev; // editar
  const TelaFormEvento({super.key, required this.tipo, this.ev});
  @override
  State<TelaFormEvento> createState() => _TelaFormEventoState();
}

class _TelaFormEventoState extends State<TelaFormEvento> {
  late final String tipo = widget.ev != null ? '${widget.ev!['tipo']}' : widget.tipo;
  final nome = TextEditingController(), chamada = TextEditingController(), descricao = TextEditingController();
  final local = TextEditingController(), endereco = TextEditingController(), cidade = TextEditingController(), link = TextEditingController();
  String uf = 'PR', hora = '22:00', lista = 'aberta', publico = 'liberal', divulgacao = 'comunidade';
  bool exclusivo = true, salvando = false;
  DateTime? data, volta;
  Uint8List? imagemNova;
  String? capa, erroMsg;
  final eu = sb.auth.currentUser!.id;
  bool get editando => widget.ev != null;

  static const _tx = {
    'evento': ['Evento', 'NOME DO EVENTO', 'Data de início *', 'Preencha todos os campos. Os membros poderão confirmar presença.'],
    'agenda': ['Agenda', 'NOME (ex.: Sexta no Bar X)', 'Data *', 'Preencha abaixo qual é o local, data e hora em que vocês vão chegar, para adicionar na sua Agenda.'],
    'viagem': ['Viagem', 'NOME (ex.: Férias em Floripa)', 'Data de ida *', 'Preencha abaixo qual é seu destino e as datas de ida e volta, para adicionar na sua Agenda.'],
  };

  @override
  void initState() {
    super.initState();
    final e = widget.ev;
    if (e != null) {
      nome.text = '${e['titulo'] ?? ''}'; chamada.text = '${e['chamada'] ?? ''}'; descricao.text = '${e['descricao'] ?? ''}';
      local.text = '${e['local'] ?? ''}'; endereco.text = '${e['endereco'] ?? ''}'; cidade.text = '${e['cidade'] ?? ''}'; link.text = '${e['link'] ?? ''}';
      uf = '${e['uf'] ?? 'PR'}';
      final d = DateTime.tryParse('${e['inicio']}')?.toLocal();
      if (d != null) { data = DateTime(d.year, d.month, d.day); hora = '${d.hour.toString().padLeft(2, '0')}:00'; }
      final v = DateTime.tryParse('${e['fim'] ?? ''}')?.toLocal();
      if (v != null) volta = DateTime(v.year, v.month, v.day);
      lista = '${e['lista'] ?? 'aberta'}'; publico = '${e['publico'] ?? 'liberal'}'; exclusivo = e['exclusivo'] != false; divulgacao = '${e['divulgacao'] ?? 'comunidade'}';
      capa = e['capa'] as String?;
    } else {
      sb.from('perfis').select('cidade, uf').eq('id', eu).maybeSingle().then((r) { if (mounted && r != null) setState(() { cidade.text = '${r['cidade'] ?? ''}'; uf = '${r['uf'] ?? 'PR'}'; }); }, onError: (_) {});
    }
  }

  String _f(DateTime? d) => d == null ? 'Escolher…' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<DateTime?> _data(DateTime? atual) => showDatePicker(context: context, initialDate: atual ?? DateTime.now(), firstDate: DateTime.now().subtract(Duration(days: editando ? 3650 : 0)), lastDate: DateTime.now().add(const Duration(days: 365 * 3)));

  Future<void> escolherImagem() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (x == null) return;
      final b = await x.readAsBytes();
      if (mounted) setState(() => imagemNova = b);
    } catch (_) {}
  }

  Future<void> salvar() async {
    final t = nome.text.trim();
    String? m;
    if (t.length < 3) m = 'Preencha o nome.';
    else if (local.text.trim().isEmpty) m = tipo == 'viagem' ? 'Informe o destino.' : 'Informe o local.';
    else if (data == null) m = 'Informe a data.';
    DateTime? inicio, fim;
    if (m == null) {
      final h = tipo == 'viagem' ? 12 : int.parse(hora.substring(0, 2));
      inicio = DateTime(data!.year, data!.month, data!.day, h);
      if (tipo == 'viagem') {
        if (volta == null) m = 'Informe a data de volta.';
        else { fim = DateTime(volta!.year, volta!.month, volta!.day, 23); if (!fim.isAfter(inicio)) m = 'A volta precisa ser depois da ida.'; }
      }
      if (m == null && !editando && inicio.isBefore(DateTime.now().subtract(const Duration(hours: 1)))) m = 'A data já passou.';
    }
    final lk = link.text.trim();
    if (m == null && lk.isNotEmpty && !lk.startsWith('https://')) m = 'O link precisa começar com https://';
    if (m != null) { setState(() => erroMsg = m); return; }
    setState(() { salvando = true; erroMsg = null; });
    try {
      var c = capa;
      if (imagemNova != null) {
        final caminho = '$eu/evento-${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(1 << 30).toRadixString(36)}.jpg';
        await sb.storage.from('eventos').uploadBinary(caminho, imagemNova!, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false));
        if (c != null && c.startsWith('$eu/')) { try { await sb.storage.from('eventos').remove([c]); } catch (_) {} }
        c = caminho;
      }
      String? nz(TextEditingController x) => x.text.trim().isEmpty ? null : x.text.trim();
      final dados = <String, dynamic>{
        'titulo': t, 'chamada': nz(chamada), 'descricao': nz(descricao), 'local': local.text.trim(), 'endereco': nz(endereco), 'cidade': nz(cidade), 'uf': uf,
        'inicio': inicio!.toUtc().toIso8601String(), 'fim': fim?.toUtc().toIso8601String(), 'capa': c,
      };
      if (tipo == 'evento' && (!editando || widget.ev!.containsKey('link') || link.text.trim().isNotEmpty)) dados['link'] = nz(link);
      int id;
      if (editando) {
        await sb.from('eventos').update(dados).eq('id', widget.ev!['id']);
        id = (widget.ev!['id'] as num).toInt();
      } else {
        dados.addAll({'tipo': tipo, 'criado_por': eu, 'lista': lista, 'publico': tipo == 'evento' ? publico : 'liberal', 'exclusivo': tipo == 'evento' ? exclusivo : true, 'divulgacao': tipo == 'evento' ? divulgacao : 'comunidade'});
        final r = await sb.from('eventos').insert(dados).select('id').single();
        id = (r['id'] as num).toInt();
      }
      if (!mounted) return;
      aviso(context, editando ? 'Alterações salvas ✓' : 'Criado ✓ Você já está na lista de confirmados.');
      Navigator.pop(context, id);
    } catch (e) {
      if (mounted) setState(() { salvando = false; erroMsg = '$e'.contains('row-level security') ? 'Não foi possível salvar (sem permissão). Saia e entre de novo.' : 'Não foi possível salvar. Confira os dados e tente de novo.'; });
    }
  }

  Widget _campo(String rot, TextEditingController c, {int linhas = 1, String? dica, int? max}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, minLines: linhas, maxLines: linhas, maxLength: max, decoration: InputDecoration(labelText: rot, hintText: dica, counterText: '')),
      );

  Widget _op(String t, String sub, bool sel, VoidCallback? f) => InkWell(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(8), border: Border.all(color: sel ? ouro : linha, width: sel ? 1.6 : 1)),
          child: Row(children: [
            Icon(sel ? Icons.radio_button_checked : Icons.radio_button_off, color: sel ? ouro : suave, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)), Text(sub, style: const TextStyle(color: suave, fontSize: 12))])),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tx = _tx[tipo]!;
    final trava = editando;
    final capaUrl = capa == null ? null : sb.storage.from('eventos').getPublicUrl(capa!);
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: Text('${editando ? 'Editar ' : ''}${tx[0]}')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Text(tx[3], style: const TextStyle(color: suave, fontSize: 13)),
        const SizedBox(height: 12),
        _campo('${tx[1]} *', nome, max: 120),
        if (tipo == 'evento') _campo('Chamada curta (opcional)', chamada, max: 140),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () async { final d = await _data(data); if (d != null) setState(() => data = d); }, child: Text('${tx[2].replaceAll(' *', '')}: ${_f(data)}'))),
          if (tipo != 'viagem') ...[
            const SizedBox(width: 8),
            DropdownButton<String>(value: hora, dropdownColor: cartao, items: [for (var h = 0; h < 24; h++) DropdownMenuItem(value: '${h.toString().padLeft(2, '0')}:00', child: Text('${h.toString().padLeft(2, '0')}:00h'))], onChanged: (v) => setState(() => hora = v ?? hora)),
          ],
        ]),
        if (tipo == 'viagem') Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton(onPressed: () async { final d = await _data(volta ?? data); if (d != null) setState(() => volta = d); }, child: Text('Data de volta: ${_f(volta)}'))),
        const SizedBox(height: 14),
        _campo(tipo == 'viagem' ? 'Destino *' : 'Local do evento *', local, max: 120),
        _campo('Endereço (opcional)', endereco, max: 160),
        Row(children: [
          Expanded(flex: 3, child: TextField(controller: cidade, decoration: const InputDecoration(labelText: 'Cidade'))),
          const SizedBox(width: 8),
          Expanded(child: DropdownButtonFormField<String>(value: _ufsF.contains(uf) ? uf : 'PR', dropdownColor: cartao, decoration: const InputDecoration(labelText: 'UF'), items: [for (final u in _ufsF) DropdownMenuItem(value: u, child: Text(u))], onChanged: (v) => setState(() => uf = v ?? uf))),
        ]),
        const SizedBox(height: 12),
        if (tipo == 'evento') _campo('Descrição', descricao, linhas: 4, max: 4000),
        if (tipo == 'evento') _campo('Link (https://…)', link, max: 300),
        if (tipo == 'evento') ...[
          const Text('Imagem de capa (opcional)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          if (imagemNova != null) ClipRRect(borderRadius: BorderRadius.circular(8), child: reinv(Image.memory(imagemNova!, height: 160, fit: BoxFit.cover)))
          else if (capaUrl != null) ClipRRect(borderRadius: BorderRadius.circular(8), child: reinv(Image.network(capaUrl, height: 160, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()))),
          TextButton.icon(onPressed: escolherImagem, icon: const Icon(Icons.image_outlined, color: ouro), label: const Text('Escolher imagem')),
        ],
        const SizedBox(height: 8),
        Container(padding: const EdgeInsets.all(10), color: cartao, child: Text(trava ? 'Estas opções não podem ser alteradas.' : 'Atenção: depois de criado, as opções abaixo não podem ser alteradas.', style: const TextStyle(color: suave, fontSize: 12.5, fontWeight: FontWeight.w600))),
        const SizedBox(height: 8),
        _op('LISTA ABERTA', 'Qualquer perfil pode confirmar presença.', lista == 'aberta', trava ? null : () => setState(() => lista = 'aberta')),
        _op('LISTA FECHADA', 'Apenas eu insiro perfis na lista (quem pedir fica em Pendentes).', lista == 'fechada', trava ? null : () => setState(() => lista = 'fechada')),
        _op('EVENTO SECRETO', 'Apenas eu insiro perfis na lista e somente os participantes têm acesso ao evento.', lista == 'secreta', trava ? null : () => setState(() => lista = 'secreta')),
        if (tipo == 'evento') ...[
          const SizedBox(height: 8),
          _op('EVENTO NÃO-LIBERAL', 'Público misto, liberal e não-liberal.', publico == 'misto', trava ? null : () => setState(() => publico = 'misto')),
          _op('EVENTO LIBERAL', 'Apenas público liberal.', publico == 'liberal', trava ? null : () => setState(() => publico = 'liberal')),
          const SizedBox(height: 8),
          _op('ABERTO AO PÚBLICO', 'Membros e pessoas de fora podem ir.', !exclusivo, trava ? null : () => setState(() => exclusivo = false)),
          _op('EXCLUSIVO PARA MEMBROS', 'Apenas membros da comunidade podem ir.', exclusivo, trava ? null : () => setState(() => exclusivo = true)),
          const SizedBox(height: 8),
          _op('EM OUTRAS MÍDIAS', 'O evento é divulgado aqui e em outras redes sociais.', divulgacao == 'midias', trava ? null : () => setState(() => divulgacao = 'midias')),
          _op('APENAS NA COMUNIDADE', 'O evento é divulgado só aqui dentro.', divulgacao == 'comunidade', trava ? null : () => setState(() => divulgacao = 'comunidade')),
        ],
        if (erroMsg != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(erroMsg!, style: const TextStyle(color: erro))),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ouro, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
          onPressed: salvando ? null : salvar,
          child: Text(salvando ? 'Salvando…' : editando ? 'Salvar alterações' : 'Criar ${tx[0].toLowerCase()}', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 30),
      ]),
    );
  }
}
