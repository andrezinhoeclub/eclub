// Cartão do check-in no feed: mapinha + casa + quem esteve lá.
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'comum.dart';
import 'radar.dart' show TelaLugar;
import 'social.dart' show PerfilMembro;

class CartaoCheckin extends StatefulWidget {
  final int postId;
  const CartaoCheckin({super.key, required this.postId});
  @override
  State<CartaoCheckin> createState() => _CartaoCheckinState();
}

class _CartaoCheckinState extends State<CartaoCheckin> {
  Map<String, dynamic>? k;

  @override
  void initState() { super.initState(); _carregar(); }

  Future<void> _carregar() async {
    try {
      final r = await sb.rpc('cartoes_checkin', params: {'p_posts': [widget.postId]});
      if (r is List && r.isNotEmpty && mounted) setState(() => k = Map<String, dynamic>.from(r.first as Map));
    } catch (_) {}
  }

  Widget _mapa(double lat, double lng) {
    const z = 16;
    final n = m.pow(2, z).toDouble();
    final r = lat * m.pi / 180;
    final xt = (lng + 180) / 360 * n;
    final yt = (1 - m.log(m.tan(r) + 1 / m.cos(r)) / m.pi) / 2 * n;
    final tx = xt.floor(), ty = yt.floor();
    final px = (xt - tx) * 256, py = (yt - ty) * 256;
    return SizedBox(
      height: 130,
      child: LayoutBuilder(builder: (c, box) {
        final w = box.maxWidth;
        return ClipRect(
          child: Stack(children: [
            Container(color: const Color(0xFFD9D3C7)),
            Positioned(
              left: w / 2 - (256 + px),
              top: 65 - 256 - py,
              width: 768,
              height: 768,
              child: Column(children: [
                for (var j = -1; j <= 1; j++)
                  Row(children: [
                    for (var i = -1; i <= 1; i++)
                      SizedBox(width: 256, height: 256, child: Image.network('https://tile.openstreetmap.org/$z/${tx + i}/${ty + j}.png', headers: const {'User-Agent': 'ComunidadeLiberal/3 (app)'}, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())),
                  ]),
              ]),
            ),
            Positioned(left: w / 2 - 16, top: 65 - 36, child: const Text('📍', style: TextStyle(fontSize: 30))),
            Positioned(right: 4, bottom: 2, child: Container(padding: const EdgeInsets.symmetric(horizontal: 3), color: const Color(0x99FFFFFF), child: const Text('© OpenStreetMap', style: TextStyle(fontSize: 9, color: Color(0xFF333333))))),
          ]),
        );
      }),
    );
  }

  String _hora(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    String z(int x) => x.toString().padLeft(2, '0');
    final h = DateTime.now();
    final hoje = d.year == h.year && d.month == h.month && d.day == h.day;
    const mes = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
    return '${hoje ? 'Hoje' : '${d.day} de ${mes[d.month - 1]}'}, às ${z(d.hour)}:${z(d.minute)}h';
  }

  Widget _glifos(Map<String, dynamic> p) {
    final t = '${p['tipo'] ?? ''}';
    final s1 = p['sexo_1'] ?? (t == 'solteira' ? 'F' : (t == 'casal' || t == 'solteiro') ? 'M' : null);
    final s2 = t == 'casal' ? (p['sexo_2'] ?? 'F') : null;
    Widget g(dynamic x) => Text(x == 'M' ? '♂' : '♀', style: TextStyle(color: x == 'M' ? const Color(0xFF4A8FD8) : const Color(0xFFE0457B), fontWeight: FontWeight.w800, fontSize: 14));
    return Row(mainAxisSize: MainAxisSize.min, children: [if (s1 != null) g(s1), if (s2 != null) g(s2)]);
  }

  @override
  Widget build(BuildContext context) {
    final c = k;
    if (c == null) return const SizedBox.shrink();
    final lat = (c['lat'] as num?)?.toDouble(), lng = (c['lng'] as num?)?.toDouble();
    final media = (c['media'] as num?)?.toDouble();
    final foto = c['foto'] as String?;
    final capa = (foto == null || foto.isEmpty) ? null : sb.storage.from('eventos').getPublicUrl(foto);
    final end = [c['endereco'], (c['cidade'] != null && '${c['cidade']}'.isNotEmpty) ? '${c['cidade']}${c['uf'] != null ? ' - ${c['uf']}' : ''}' : null].where((e) => e != null && '$e'.isNotEmpty).join(', ');
    final est = (c['estiveram'] as num?)?.toInt() ?? 0;
    final pessoas = ((c['pessoas'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: BoxDecoration(color: cartao2, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (lat != null && lng != null) reinv(_mapa(lat, lng)),
        InkWell(
          onTap: c['lugar'] == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaLugar(id: '${c['lugar']}'))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${c['nome'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                if (media != null && media > 0) Text('${'★' * media.round()}${'☆' * (5 - media.round())} ${media.toStringAsFixed(1).replaceAll('.', ',')}', style: const TextStyle(color: ouro, fontSize: 13)),
                if (end.isNotEmpty) Text(end, style: const TextStyle(color: suave, fontSize: 12.5)),
              ])),
              if (capa != null) ...[const SizedBox(width: 10), ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 62, height: 62, child: reinv(Image.network(capa, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao)))))],
            ]),
          ),
        ),
        if (est > 0) Container(color: const Color(0xFF2F9E44), padding: const EdgeInsets.symmetric(vertical: 5), child: Text('$est ${est == 1 ? 'PESSOA ESTEVE AQUI' : 'PESSOAS ESTIVERAM AQUI'}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11.5, letterSpacing: .6))),
        for (final q in pessoas)
          InkWell(
            onTap: q['membro'] == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${q['membro']}'))),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: linha))),
              child: Row(children: [
                Avatar(caminho: q['foto_perfil'] as String?, apelido: '${q['apelido'] ?? ''}', tam: 30, emoji: q['tipo'] == 'casal' ? '💑' : q['tipo'] == 'solteira' ? '👩' : '👨'),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [_glifos(q), const SizedBox(width: 4), Flexible(child: Text('${q['apelido'] ?? ''}${q['uf'] != null ? ' . ${q['uf']}' : ''}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)))]),
                  Text(_hora(q['quando']), style: const TextStyle(color: suave, fontSize: 11.5)),
                ])),
              ]),
            ),
          ),
      ]),
    );
  }
}
