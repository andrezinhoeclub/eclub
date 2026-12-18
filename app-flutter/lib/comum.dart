// Peças usadas por várias telas: cores, fotos protegidas (desfocadas) e utilidades.
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const ouro = Color(0xFFD6B26E), fundo = Color(0xFF0B0A09), cartao = Color(0xFF15120E);
const cartao2 = Color(0xFF1E1A14), linha = Color(0xFF2B251C), suave = Color(0xFFA8998A);
const texto = Color(0xFFF3ECE0), erro = Color(0xFFE5484D);
/// Modo escuro: 'liga' (padrão, visual atual), 'desliga' (claro) ou 'noite' (escuro só das 18h às 6h).
final ValueNotifier<String> modoEscuro = ValueNotifier<String>('liga');
bool get claroAgora {
  final m = modoEscuro.value;
  if (m == 'desliga') return true;
  if (m == 'noite') { final h = DateTime.now().hour; return h >= 6 && h < 18; }
  return false;
}
const ColorFilter filtroClaro = ColorFilter.matrix(<double>[
  0.574, -1.430, -0.144, 0, 255,
  -0.426, -0.430, -0.144, 0, 255,
  -0.426, -1.430, 0.856, 0, 255,
  0, 0, 0, 1, 0,
]);
/// Fotos voltam ao normal quando o app está no modo claro (o filtro geral inverte as cores).
Widget reinv(Widget w) => ValueListenableBuilder<String>(valueListenable: modoEscuro, builder: (_, __, ___) => claroAgora ? ColorFiltered(colorFilter: filtroClaro, child: w) : w);
final ValueNotifier<double> escalaTexto = ValueNotifier<double>(1.0);

/// Navegação Discreta: ligada = fotos desfocadas até 2 toques (padrão da loja); desligada exige confirmação de 18 anos.
final ValueNotifier<bool> discreta = ValueNotifier<bool>(true);

/// Contadores das bolinhas vermelhas (rpc minhas_notificacoes), iguais ao site.
final ValueNotifier<Map<String, int>> notif = ValueNotifier<Map<String, int>>({});
Future<void> carregarNotif() async {
  try {
    final r = await sb.rpc('minhas_notificacoes');
    final m = <String, int>{};
    if (r is Map) { r.forEach((k, v) { if (v is num) m['$k'] = v.toInt(); }); }
    try { final a = await sb.rpc('album_avisos'); if (a is num) m['album_liberado'] = a.toInt(); } catch (_) {}
    m['menu_total'] = (m['privado'] ?? 0) + (m['depoimentos'] ?? 0) + (m['paqueras'] ?? 0) + (m['admin'] ?? 0);
    notif.value = m;
  } catch (_) {}
}
/// Conversa aberta agora (para não avisar de mensagem de quem já está na tela).
String? conversaAberta;
String bolinhaTxt(int? v) => (v == null || v <= 0) ? '' : (v > 99 ? '99+' : '$v');


SupabaseClient get sb => Supabase.instance.client;

final Map<String, String> _cacheLinks = {};

/// Links temporários (1 hora) da pasta privada "fotos".
Future<Map<String, String>> linksFotos(Iterable<String?> caminhos) async {
  final faltam = caminhos.whereType<String>().where((c) => c.isNotEmpty && !_cacheLinks.containsKey(c)).toSet().toList();
  if (faltam.isNotEmpty) {
    try {
      final r = await sb.storage.from('fotos').createSignedUrls(faltam, 3600);
      for (final d in r) { if (d.signedUrl.isNotEmpty) _cacheLinks[d.path] = d.signedUrl; }
    } catch (_) {}
  }
  return {for (final c in caminhos.whereType<String>()) if (_cacheLinks[c] != null) c: _cacheLinks[c]!};
}

/// Foto que fica desfocada até o toque (regra da loja). `nitida` = foto de perfil.
class FotoProtegida extends StatefulWidget {
  final String caminho;
  final bool nitida;
  final BoxFit fit;
  final double? altura;
  final VoidCallback? aoAbrir; // toque na foto já revelada (abre a galeria)
  const FotoProtegida({super.key, required this.caminho, this.nitida = false, this.fit = BoxFit.cover, this.altura, this.aoAbrir});
  @override
  State<FotoProtegida> createState() => _FotoProtegidaState();
}

class _FotoProtegidaState extends State<FotoProtegida> {
  String? url, marca;
  int toques = 0; // loja: 2 toques para revelar

  @override
  void initState() {
    super.initState();
    linksFotos([widget.caminho]).then((m) { if (mounted) setState(() => url = m[widget.caminho]); });
    // Marca d'água do DONO da foto (nº + apelido), igual ao site/APK. Miniaturas pequenas ficam sem.
    final dono = widget.caminho.split('/').first;
    final pequena = widget.altura != null && widget.altura! <= 120;
    if (!pequena && RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(dono)) {
      marcaDe(dono).then((t) { if (mounted && t.isNotEmpty) setState(() => marca = t); });
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(valueListenable: discreta, builder: (_, __, ___) => _corpo(context));

  Widget _corpo(BuildContext context) {
    if (url == null) return Container(height: widget.altura, color: cartao2);
    final revelada = widget.nitida || toques >= 2 || !discreta.value;
    final base = reinv(Image.network(url!, fit: widget.fit, height: widget.altura, width: double.infinity,
        errorBuilder: (_, __, ___) => Container(height: widget.altura, color: cartao2)));
    final img = marca == null ? base : Stack(children: [base, Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _MarcaPainter(marca!))))]);
    if (revelada) return widget.aoAbrir == null ? img : GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.aoAbrir, child: img);
    return GestureDetector(
      onTap: () => setState(() => toques++),
      child: Stack(alignment: Alignment.center, children: [
        ClipRect(child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: img)),
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
            child: Text(toques == 0 ? 'Toque para ver' : 'Toque de novo para ver', style: const TextStyle(fontSize: 12))),
      ]),
    );
  }
}

/// Bolinha com a foto de perfil (nítida) ou a inicial do apelido.
class Avatar extends StatelessWidget {
  final String? caminho;
  final String apelido;
  final double tam;
  final String? emoji;
  const Avatar({super.key, this.caminho, required this.apelido, this.tam = 40, this.emoji});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: tam, height: tam,
        child: ClipOval(
          child: (caminho == null || caminho!.isEmpty)
              ? Container(color: cartao2, alignment: Alignment.center, child: Text(emoji ?? (apelido.isEmpty ? '?' : apelido[0].toUpperCase()), style: TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: emoji != null ? tam * .5 : null)))
              : FotoProtegida(caminho: caminho!, nitida: true, altura: tam),
        ),
      );
}

String tempo(String? iso) {
  if (iso == null) return '';
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final dif = DateTime.now().difference(d);
  if (dif.inMinutes < 1) return 'agora';
  if (dif.inMinutes < 60) return '${dif.inMinutes} min';
  if (dif.inHours < 24) return '${dif.inHours} h';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

/// Certificação: sem o mínimo de certificadores o membro não cria eventos, círculos nem tópicos.
/// Se a função do servidor ainda não existir, deixa passar (não trava o app).
Future<bool> liberadoParaCriar(BuildContext c) async {
  try {
    final x = await Supabase.instance.client.rpc('minha_liberacao');
    final l = (x is List && x.isNotEmpty) ? x.first : x;
    if (l is Map && l['liberado'] == false) {
      if (c.mounted) {
        await showDialog<void>(
          context: c,
          builder: (d) => AlertDialog(
            backgroundColor: cartao,
            title: const Text('Perfil ainda não certificado'),
            content: Text('Para criar eventos, círculos e tópicos, ${l['minimo'] ?? 5} membros precisam certificar que você é real (o padrinho conta). Você tem ${l['certificadores'] ?? 0}.\n\nPeça a seus amigos que certifiquem seu perfil.', style: const TextStyle(color: suave)),
            actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Entendi'))],
          ),
        );
      }
      return false;
    }
  } catch (_) {}
  return true;
}

void aviso(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

Future<bool?> confirmarBloqueio(BuildContext context, String nome) => showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: cartao,
        title: Text('Bloquear $nome?'),
        content: const Text('Vocês deixam de ver as publicações e de trocar mensagens. Você pode desbloquear depois em Meu perfil, Perfis bloqueados (no site).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Bloquear', style: TextStyle(color: erro))),
        ],
      ),
    );

final Map<String, Future<String>> _marcas = {};
Future<String> marcaDe(String id) => _marcas.putIfAbsent(id, () async {
      try {
        final r = await sb.from('perfis_publicos').select('numero, apelido').eq('id', id).maybeSingle();
        if (r == null) return '';
        return 'nº ${r['numero']} · ${r['apelido']}';
      } catch (_) { return ''; }
    });

/// Marca d'água repetida na diagonal (mesmo desenho do site).
class _MarcaPainter extends CustomPainter {
  final String texto;
  _MarcaPainter(this.texto);
  @override
  void paint(Canvas canvas, Size size) {
    final fonte = (size.width / 26).clamp(11.0, 40.0);
    final tp = TextPainter(
      text: TextSpan(text: texto, style: TextStyle(fontSize: fonte, fontWeight: FontWeight.w600, color: const Color(0x38FFFFFF), shadows: const [Shadow(color: Color(0x30000000), blurRadius: 1)])),
      textDirection: TextDirection.ltr,
    )..layout();
    final passoX = tp.width + fonte * 3, passoY = fonte * 4;
    final lim = math.sqrt(size.width * size.width + size.height * size.height);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-math.pi / 6);
    var linha = 0;
    for (double y = -lim; y < lim; y += passoY, linha++) {
      for (double x = -lim + (linha.isOdd ? passoX / 2 : 0); x < lim; x += passoX) { tp.paint(canvas, Offset(x, y)); }
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(_MarcaPainter o) => o.texto != texto;
}
