// Barra de cima (marca + 7 ícones com bolinhas) e barra de baixo, iguais às do APK/site.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'comum.dart';

class BolinhaIcone extends StatelessWidget {
  final IconData icone;
  final String dica;
  final String? chave; // chave do contador em `notif`
  final String? fixo; // texto fixo (ex.: '!')
  final VoidCallback aoTocar;
  final bool ativo;
  const BolinhaIcone({super.key, required this.icone, required this.dica, this.chave, this.fixo, required this.aoTocar, this.ativo = false});
  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: aoTocar,
          child: Container(
            height: 46,
            color: ativo ? const Color(0x24D6B26E) : null,
            alignment: Alignment.center,
            child: Semantics(
              label: dica,
              child: ValueListenableBuilder<Map<String, int>>(
                valueListenable: notif,
                builder: (_, n, __) {
                  final t = fixo ?? (chave == 'menu_total' && (n['suporte'] ?? 0) > 0 ? '!' : (chave == null ? '' : bolinhaTxt(n[chave])));
                  return Stack(clipBehavior: Clip.none, children: [
                    Icon(icone, color: ouro, size: 24),
                    if (t.isNotEmpty) Positioned(left: 14, top: -8, child: Selo(t)),
                  ]);
                },
              ),
            ),
          ),
        ),
      );
}

class Selo extends StatelessWidget {
  final String t;
  const Selo(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: erro, borderRadius: BorderRadius.circular(9)),
        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, height: 1.2)),
      );
}

class BarraTopo extends StatelessWidget {
  final List<Widget> icones;
  final VoidCallback aoTocarMarca;
  const BarraTopo({super.key, required this.icones, required this.aoTocarMarca});
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A140C), Color(0xFF0D0A07)]),
          border: Border(bottom: BorderSide(color: Color(0x47D6B26E))),
          boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 12, offset: Offset(0, 2))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(
            onTap: aoTocarMarca,
            child: SizedBox(
              height: 40,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
                Image.asset('assets/logo.png', height: 26),
                const SizedBox(width: 10),
                Text('COMUNIDADE', style: GoogleFonts.cormorantGaramond(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 3.6, color: texto)),
                const SizedBox(width: 6),
                Text('Liberal', style: GoogleFonts.greatVibes(fontSize: 24, color: ouro)),
              ]),
            ),
          ),
          Row(children: icones),
        ]),
      );
}

class ItemBaixo {
  final IconData icone;
  final String nome;
  final String chave;
  const ItemBaixo(this.icone, this.nome, this.chave);
}

class BarraBaixo extends StatelessWidget {
  final List<ItemBaixo> itens;
  final int ativo;
  final void Function(int) aoEscolher;
  const BarraBaixo({super.key, required this.itens, required this.ativo, required this.aoEscolher});
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
        decoration: const BoxDecoration(color: cartao, border: Border(top: BorderSide(color: linha))),
        child: Row(children: [
          for (var i = 0; i < itens.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => aoEscolher(i),
                child: SizedBox(
                  height: 58,
                  child: ValueListenableBuilder<Map<String, int>>(
                    valueListenable: notif,
                    builder: (_, n, __) {
                      final cor = i == ativo ? ouro : texto;
                      final t = bolinhaTxt(n[itens[i].chave]);
                      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Stack(clipBehavior: Clip.none, children: [
                          Icon(itens[i].icone, color: cor, size: 23),
                          if (t.isNotEmpty) Positioned(left: 13, top: -7, child: Selo(t)),
                        ]),
                        const SizedBox(height: 3),
                        Text(itens[i].nome, style: TextStyle(color: cor, fontSize: 11.5, fontWeight: i == ativo ? FontWeight.w700 : FontWeight.w500)),
                      ]);
                    },
                  ),
                ),
              ),
            ),
        ]),
      );
}
