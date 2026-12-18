// Porta do app: só quem está "aprovado" entra. Pendente faz a verificação (código + selfie + documento),
// em análise espera, suspenso/banido vê o aviso. Igual ao site (verificacao.html).
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;
import 'casca.dart';
import 'comum.dart';
import 'regras.dart';

class Portaria extends StatefulWidget {
  const Portaria({super.key});
  @override
  State<Portaria> createState() => _PortariaState();
}

class _PortariaState extends State<Portaria> {
  String? status;
  Map<String, dynamic> perfil = {};
  bool falhou = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    ler();
    _t = Timer.periodic(const Duration(seconds: 30), (_) { if (status != 'aprovado') ler(); });
  }

  @override
  void dispose() { _t?.cancel(); super.dispose(); }

  Future<void> ler() async {
    try {
      final q = await sb.from('perfis').select('status, tipo, apelido').eq('id', sb.auth.currentUser!.id).maybeSingle();
      perfil = q == null ? {} : Map<String, dynamic>.from(q);
      status = q == null ? 'pendente' : '${q['status']}';
      falhou = false;
    } catch (_) { falhou = true; }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (status == 'aprovado') return const Regras(child: Casca());
    if (status == null) {
      return Scaffold(body: Center(child: falhou
          ? Column(mainAxisSize: MainAxisSize.min, children: [const Text('Não foi possível conectar.', style: TextStyle(color: suave)), TextButton(onPressed: ler, child: const Text('Tentar de novo'))])
          : const CircularProgressIndicator(color: ouro)));
    }
    if (status == 'pausado') return _Pausado(aoReativar: ler);
    if (status == 'suspenso' || status == 'banido') {
      return _Aviso(
        titulo: status == 'banido' ? 'Conta encerrada' : 'Conta suspensa',
        texto: status == 'banido' ? 'Esta conta foi encerrada por violar as regras da comunidade.' : 'Sua conta está suspensa enquanto a administração analisa uma denúncia.',
        aoAtualizar: ler,
      );
    }
    if (status == 'em_analise') {
      return _Aviso(titulo: '⏳ Verificação em análise', texto: 'Recebemos suas fotos. A administração vai analisar e, quando for aprovado, o app libera sozinho. Você não precisa enviar de novo.', aoAtualizar: ler);
    }
    return TelaVerificar(perfil: perfil, aoEnviar: ler);
  }
}

class _Aviso extends StatelessWidget {
  final String titulo, texto;
  final Future<void> Function() aoAtualizar;
  const _Aviso({required this.titulo, required this.texto, required this.aoAtualizar});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: Center(child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(titulo, style: const TextStyle(fontSize: 22, color: ouro, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: suave)),
            const SizedBox(height: 20),
            FilledButton(onPressed: aoAtualizar, child: const Text('Atualizar')),
            TextButton(onPressed: () => sb.auth.signOut(), child: const Text('Sair', style: TextStyle(color: suave))),
          ]),
        ))),
      );
}

class TelaVerificar extends StatefulWidget {
  final Map<String, dynamic> perfil;
  final Future<void> Function() aoEnviar;
  const TelaVerificar({super.key, required this.perfil, required this.aoEnviar});
  @override
  State<TelaVerificar> createState() => _TelaVerificarState();
}

class _TelaVerificarState extends State<TelaVerificar> {
  String? codigo, recusa, msg;
  final fotos = <String, Uint8List>{};
  bool enviando = false, gerando = false;
  bool get casal => widget.perfil['tipo'] == 'casal';

  @override
  void initState() { super.initState(); iniciar(); }

  Future<void> iniciar() async {
    final eu = sb.auth.currentUser!.id;
    try {
      final u = await sb.from('verificacoes').select('status, motivo_recusa').eq('perfil', eu).order('criado_em', ascending: false).limit(1).maybeSingle();
      if (u != null && u['status'] == 'recusada') recusa = 'Sua verificação anterior não foi aprovada${(u['motivo_recusa'] ?? '').toString().isNotEmpty ? ': ${u['motivo_recusa']}' : '.'} Faça de novo com um código novo.';
    } catch (_) {}
    try {
      final a = await sb.from('verificacoes').select('codigo').eq('perfil', eu).eq('status', 'aguardando_fotos').order('criado_em', ascending: false).limit(1).maybeSingle();
      if (a != null) codigo = '${a['codigo']}';
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> gerar() async {
    setState(() { gerando = true; msg = null; });
    try { final r = await sb.rpc('iniciar_verificacao'); codigo = '$r'; }
    catch (e) { msg = 'Não foi possível gerar o código agora.'; }
    if (mounted) setState(() => gerando = false);
  }

  Future<void> escolher(String chave, {bool camera = false}) async {
    try {
      final x = await ImagePicker().pickImage(source: camera ? ImageSource.camera : ImageSource.gallery, maxWidth: 1800, imageQuality: 85);
      if (x == null) return;
      final b = await x.readAsBytes();
      if (mounted) setState(() { fotos[chave] = b; msg = null; });
    } catch (_) { if (mounted) setState(() => msg = 'Não consegui abrir a foto.'); }
  }

  Future<void> enviar() async {
    final precisa = casal ? ['selfie', 'doc1', 'doc2'] : ['selfie', 'doc1'];
    if (precisa.any((k) => fotos[k] == null)) { setState(() => msg = casal ? 'Envie a selfie e os documentos dos dois.' : 'Envie a selfie e o documento.'); return; }
    setState(() { enviando = true; msg = 'Enviando com segurança… não feche o app.'; });
    final eu = sb.auth.currentUser!.id;
    final marca = DateTime.now().millisecondsSinceEpoch;
    final nomes = {'selfie': 'selfie', 'doc1': 'documento1', 'doc2': 'documento2'};
    final caminhos = <String>[];
    try {
      for (final k in precisa) {
        final c = '$eu/$marca-${nomes[k]}.jpg';
        await sb.storage.from('verificacoes').uploadBinary(c, fotos[k]!, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false));
        caminhos.add(c);
      }
      await sb.rpc('enviar_verificacao', params: {'p_fotos': caminhos});
      await widget.aoEnviar();
      return;
    } catch (e) {
      msg = 'Não foi possível concluir. Verifique a internet e tente de novo.';
    }
    if (mounted) setState(() => enviando = false);
  }

  Widget _slot(String chave, String rotulo, {bool camera = false}) => Container(
        margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(rotulo, style: const TextStyle(fontWeight: FontWeight.w700)),
          if (fotos[chave] != null) Padding(padding: const EdgeInsets.only(top: 8), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: reinv(Image.memory(fotos[chave]!, height: 150, fit: BoxFit.cover)))),
          Row(children: [
            TextButton.icon(onPressed: enviando ? null : () => escolher(chave, camera: true), icon: const Icon(Icons.photo_camera_outlined, size: 18), label: const Text('Tirar foto')),
            TextButton.icon(onPressed: enviando ? null : () => escolher(chave), icon: const Icon(Icons.photo_library_outlined, size: 18), label: const Text('Galeria')),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Verificação do perfil'), actions: [TextButton(onPressed: () => sb.auth.signOut(), child: const Text('Sair', style: TextStyle(color: suave)))]),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Text('Olá, ${widget.perfil['apelido'] ?? ''}! Para entrar na comunidade, precisamos confirmar que ${casal ? 'vocês têm' : 'você tem'} 18 anos ou mais e que o perfil é real.', style: const TextStyle(color: suave)),
          if (recusa != null) Container(margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: erro.withOpacity(.12), borderRadius: BorderRadius.circular(10)), child: Text(recusa!, style: const TextStyle(color: erro))),
          const SizedBox(height: 12),
          if (codigo == null) ...[
            const Text('1. Gere o seu código de verificação.', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            FilledButton(onPressed: gerando ? null : gerar, child: Text(gerando ? 'Gerando…' : 'Gerar meu código')),
          ] else ...[
            Container(
              width: double.infinity, padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: ouro)),
              child: Column(children: [
                const Text('Seu código', style: TextStyle(color: suave)),
                Text(codigo!, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: ouro, letterSpacing: 4)),
              ]),
            ),
            const SizedBox(height: 10),
            const Text('Como fazer', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(casal
                ? '• Escreva o código acima num papel, à mão.\n• Tirem uma selfie os dois juntos, com o rosto aparecendo e segurando o papel.\n• Fotografe o documento com foto de cada um, com os dados legíveis.'
                : '• Escreva o código acima num papel, à mão.\n• Tire uma selfie com o rosto aparecendo, segurando o papel.\n• Fotografe seu documento com foto, com os dados legíveis.', style: const TextStyle(color: suave, height: 1.4)),
            _slot('selfie', casal ? 'Selfie dos DOIS juntos segurando o papel com o código' : 'Selfie segurando o papel com o código', camera: true),
            _slot('doc1', casal ? 'Documento com foto da 1ª pessoa' : 'Documento com foto'),
            if (casal) _slot('doc2', 'Documento com foto da 2ª pessoa'),
            const SizedBox(height: 6),
            const Text('🔒 As fotos vão por conexão segura, só a administração vê e elas são apagadas depois da análise.', style: TextStyle(color: suave, fontSize: 12)),
            const SizedBox(height: 10),
            FilledButton(onPressed: enviando ? null : enviar, child: Text(enviando ? 'Enviando…' : 'Enviar para análise')),
          ],
          if (msg != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(msg!, style: const TextStyle(color: suave))),
        ]),
      );
}

/// Perfil pausado: a pessoa entrou de novo e pode reativar.
class _Pausado extends StatefulWidget {
  final Future<void> Function() aoReativar;
  const _Pausado({required this.aoReativar});
  @override
  State<_Pausado> createState() => _PausadoState();
}

class _PausadoState extends State<_Pausado> {
  bool indo = false;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: Center(child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.pause_circle_outline, size: 84, color: Color(0xFFD98A1F)),
            const SizedBox(height: 10),
            const Text('Seu perfil está pausado', style: TextStyle(fontSize: 22, color: ouro, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
            const SizedBox(height: 10),
            const Text('Ninguém consegue ver o seu perfil e as suas fotos enquanto ele estiver pausado. Quando quiser voltar, é só reativar.', textAlign: TextAlign.center, style: TextStyle(color: suave)),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: indo ? null : () async {
                setState(() => indo = true);
                try { await sb.rpc('reativar_perfil'); await widget.aoReativar(); } catch (_) { if (mounted) aviso(context, 'Não foi possível reativar agora.'); }
                if (mounted) setState(() => indo = false);
              },
              child: Text(indo ? 'Reativando…' : 'Reativar meu perfil'),
            ),
            TextButton(onPressed: () => sb.auth.signOut(), child: const Text('Sair', style: TextStyle(color: suave))),
          ]),
        ))),
      );
}
