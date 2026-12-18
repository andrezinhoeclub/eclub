// Fotos com rosto escondido: escolher foto, detectar rostos (ML Kit), borrar, confirmar e enviar.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'comum.dart';

/// Pergunta câmera/galeria, abre o editor de rostos e devolve o JPEG pronto (ou null se cancelou).
Future<Uint8List?> escolherFoto(BuildContext context) async {
  final fonte = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: cartao,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.photo_camera, color: ouro), title: const Text('Tirar foto'), onTap: () => Navigator.pop(c, ImageSource.camera)),
        ListTile(leading: const Icon(Icons.photo_library, color: ouro), title: const Text('Escolher da galeria'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
      ]),
    ),
  );
  if (fonte == null) return null;
  XFile? x;
  try { x = await ImagePicker().pickImage(source: fonte, maxWidth: 2400, imageQuality: 92); } catch (_) {}
  if (x == null || !context.mounted) return null;
  return Navigator.push<Uint8List>(context, MaterialPageRoute(builder: (_) => EditorRosto(caminho: x!.path)));
}

/// Envia a foto (já com rostos escondidos) ao armazenamento e registra em 'fotos'. Devolve o caminho.
Future<String> subirFoto(Uint8List bytes, {required String album, String prefixo = '', int? albumId}) async {
  final eu = sb.auth.currentUser!.id;
  final caminho = '$eu/$prefixo${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(1 << 30).toRadixString(36)}.jpg';
  await sb.storage.from('fotos').uploadBinary(caminho, bytes, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false));
  try {
    final linha = <String, dynamic>{'dono': eu, 'caminho': caminho, 'album': album};
    if (albumId != null) linha['album_id'] = albumId;
    final ins = await sb.from('fotos').insert(linha).select('id').single();
    if (album == 'privado') {
      try { await sb.rpc('salvar_miniatura', params: {'p_foto': ins['id'], 'p_mini': miniatura24(bytes)}); } catch (_) {}
    }
  } catch (e) {
    try { await sb.storage.from('fotos').remove([caminho]); } catch (_) {}
    rethrow;
  }
  return caminho;
}

/// Miniatura 24x24 (usada para mostrar o álbum fechado desfocado, sem enviar a foto original).
String miniatura24(Uint8List bytes) {
  final im = img.decodeImage(bytes)!;
  final m = math.min(im.width, im.height);
  final q = img.copyCrop(im, x: (im.width - m) ~/ 2, y: (im.height - m) ~/ 2, width: m, height: m);
  final r = img.copyResize(q, width: 24, height: 24);
  return 'data:image/jpeg;base64,${base64Encode(img.encodeJpg(r, quality: 50))}';
}

Future<void> apagarFotosEnviadas(List<String> caminhos) async {
  if (caminhos.isEmpty) return;
  try { await sb.from('fotos').delete().inFilter('caminho', caminhos); } catch (_) {}
  try { await sb.storage.from('fotos').remove(caminhos); } catch (_) {}
}

void _pixelar(img.Image im, Rect r) {
  final x0 = r.left.floor().clamp(0, im.width - 1).toInt(), y0 = r.top.floor().clamp(0, im.height - 1).toInt();
  final x1 = r.right.ceil().clamp(1, im.width).toInt(), y1 = r.bottom.ceil().clamp(1, im.height).toInt();
  final w = x1 - x0, h = y1 - y0;
  if (w < 2 || h < 2) return;
  final bloco = (math.max(w, h) / 5).ceil().clamp(2, 600).toInt();
  for (var by = y0; by < y1; by += bloco) {
    for (var bx = x0; bx < x1; bx += bloco) {
      final ex = math.min(bx + bloco, x1), ey = math.min(by + bloco, y1);
      num somaR = 0, somaG = 0, somaB = 0;
      var n = 0;
      for (var y = by; y < ey; y++) {
        for (var x = bx; x < ex; x++) {
          final p = im.getPixel(x, y);
          somaR += p.r; somaG += p.g; somaB += p.b; n++;
        }
      }
      if (n == 0) continue;
      final mr = (somaR / n).round(), mg = (somaG / n).round(), mb = (somaB / n).round();
      for (var y = by; y < ey; y++) {
        for (var x = bx; x < ex; x++) { im.setPixelRgb(x, y, mr, mg, mb); }
      }
    }
  }
}

class EditorRosto extends StatefulWidget {
  final String caminho;
  const EditorRosto({super.key, required this.caminho});
  @override
  State<EditorRosto> createState() => _EditorRostoState();
}

class _EditorRostoState extends State<EditorRosto> {
  img.Image? base;
  final auto = <Rect>[], manual = <Rect>[];
  Uint8List? previa;
  bool trabalhando = true, confirmou = false;
  String status = 'Procurando rostos…';
  String? erroFatal;
  double tamanho = 0.18; // fração do menor lado

  @override
  void initState() { super.initState(); preparar(); }

  Future<void> preparar() async {
    try {
      final bytes = await File(widget.caminho).readAsBytes();
      var im = img.decodeImage(bytes);
      if (im == null) { setState(() { erroFatal = 'Não foi possível abrir esta foto.'; trabalhando = false; }); return; }
      im = img.bakeOrientation(im);
      if (im.width > 1600 || im.height > 1600) {
        im = im.width >= im.height ? img.copyResize(im, width: 1600) : img.copyResize(im, height: 1600);
      }
      base = im;
      try {
        final det = FaceDetector(options: FaceDetectorOptions(performanceMode: FaceDetectorMode.accurate, minFaceSize: 0.02, enableTracking: false));
        Future<List<Rect>> achar(img.Image x) async {
          final tmp = File('${Directory.systemTemp.path}/cl-${DateTime.now().microsecondsSinceEpoch}.jpg');
          await tmp.writeAsBytes(img.encodeJpg(x, quality: 90));
          try {
            final fs = await det.processImage(InputImage.fromFilePath(tmp.path));
            return fs.map((f) => f.boundingBox).toList();
          } finally { try { await tmp.delete(); } catch (_) {} }
        }
        final w = im.width.toDouble(), h = im.height.toDouble();
        final achados = <Rect>[...await achar(im)];
        // Também procura com a foto girada (rostos deitados/de lado), como o detector do site faz.
        for (final ang in [90, 270]) {
          try {
            final r = img.copyRotate(im, angle: ang);
            for (final b in await achar(r)) {
              achados.add(ang == 90 ? Rect.fromLTRB(b.top, h - b.right, b.bottom, h - b.left) : Rect.fromLTRB(w - b.bottom, b.left, w - b.top, b.right));
            }
          } catch (_) {}
        }
        await det.close();
        final unicos = <Rect>[];
        for (final b in achados) {
          final repetido = unicos.any((u) { final i = u.intersect(b); if (i.width <= 0 || i.height <= 0) return false; final ia = i.width * i.height; final menor = (u.width * u.height) < (b.width * b.height) ? u.width * u.height : b.width * b.height; return ia / menor > 0.4; });
          if (!repetido) unicos.add(b);
        }
        for (final b in unicos) {
          final mx = b.width * 0.22, my = b.height * 0.3;
          auto.add(Rect.fromLTRB(b.left - mx, b.top - my * 1.4, b.right + mx, b.bottom + my * 1.1));
        }
        status = auto.isEmpty ? 'Nenhum rosto encontrado automaticamente. Passe o dedo sobre cada rosto para esconder e confirme.' : '${auto.length} rosto(s) escondido(s) automaticamente. Confira, borre mais se precisar e confirme.';
      } catch (e) {
        status = 'A detecção automática falhou (${e.toString().split('\n').first}). Borre os rostos à mão, tocando na foto.';
      }
      await desenhar();
    } catch (_) {
      if (mounted) setState(() { erroFatal = 'Não foi possível preparar esta foto.'; trabalhando = false; });
    }
  }

  Future<void> desenhar() async {
    if (mounted) setState(() => trabalhando = true);
    await Future.delayed(const Duration(milliseconds: 30));
    final c = base!.clone();
    for (final r in [...auto, ...manual]) { _pixelar(c, r); }
    final out = Uint8List.fromList(img.encodeJpg(c, quality: 85));
    if (mounted) setState(() { previa = out; trabalhando = false; });
  }

  void tocar(Offset p, double largura) {
    if (base == null || trabalhando) return;
    final escala = base!.width / largura;
    final lado = math.min(base!.width, base!.height) * tamanho;
    final cx = p.dx * escala, cy = p.dy * escala;
    manual.add(Rect.fromCenter(center: Offset(cx, cy), width: lado, height: lado * 1.25));
    confirmou = false;
    desenhar();
  }

  @override
  Widget build(BuildContext context) {
    final b = base;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('Esconder rostos')),
      body: erroFatal != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(erroFatal!, style: const TextStyle(color: suave))))
          : ListView(padding: const EdgeInsets.all(12), children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0x33E5484D), borderRadius: BorderRadius.circular(8)),
                child: const Text('Proibido rosto à mostra. Nenhum rosto pode aparecer reconhecível na foto.', style: TextStyle(fontSize: 13)),
              ),
              const SizedBox(height: 8),
              if (b != null && previa != null)
                LayoutBuilder(builder: (c, cons) => AspectRatio(
                  aspectRatio: b.width / b.height,
                  child: GestureDetector(
                    onTapDown: (d) => tocar(d.localPosition, cons.maxWidth),
                    child: Stack(fit: StackFit.expand, children: [
                      reinv(Image.memory(previa!, fit: BoxFit.fill, gaplessPlayback: true)),
                      if (trabalhando) const ColoredBox(color: Color(0x66000000), child: Center(child: CircularProgressIndicator(color: ouro))),
                    ]),
                  ),
                ))
              else
                const SizedBox(height: 240, child: Center(child: CircularProgressIndicator(color: ouro))),
              const SizedBox(height: 8),
              Text(status, style: const TextStyle(color: suave, fontSize: 13)),
              const SizedBox(height: 6),
              const Text('Toque na foto para borrar uma área. Ajuste o tamanho:', style: TextStyle(fontSize: 13)),
              Slider(value: tamanho, min: 0.06, max: 0.5, activeColor: ouro, onChanged: (v) => setState(() => tamanho = v)),
              Row(children: [
                OutlinedButton(onPressed: manual.isEmpty || trabalhando ? null : () { manual.removeLast(); confirmou = false; desenhar(); }, child: const Text('Desfazer borrão')),
              ]),
              CheckboxListTile(
                value: confirmou, activeColor: ouro, contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Confirmo que nenhum rosto aparece reconhecível nesta foto.', style: TextStyle(fontSize: 14)),
                onChanged: trabalhando ? null : (v) => setState(() => confirmou = v == true),
              ),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(onPressed: confirmou && !trabalhando && previa != null ? () => Navigator.pop(context, previa) : null, child: const Text('Usar esta foto'))),
              ]),
              const SizedBox(height: 20),
            ]),
    );
  }
}
