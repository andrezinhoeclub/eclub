// Buscar membros (igual ao APK): apelido, tipo, estado e online agora.
import 'package:flutter/material.dart';
import 'comum.dart';
import 'social.dart';

const _ufs = ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'];

class TelaBusca extends StatefulWidget {
  const TelaBusca({super.key});
  @override
  State<TelaBusca> createState() => _TelaBuscaState();
}

class _TelaBuscaState extends State<TelaBusca> {
  final campo = TextEditingController();
  String tipo = '';
  String? uf;
  bool online = false, carregando = false, acabou = false;
  final itens = <Map<String, dynamic>>[];
  static const _pag = 40;

  @override
  void initState() { super.initState(); buscar(true); }

  Future<void> buscar(bool reiniciar) async {
    if (carregando) return;
    setState(() => carregando = true);
    if (reiniciar) { itens.clear(); acabou = false; }
    try {
      var q = sb.from('perfis_publicos').select('id, apelido, tipo, sexo_1, sexo_2, idade_1, idade_2, cidade, uf, foto_perfil, ultimo_acesso');
      if (tipo.isNotEmpty) q = q.eq('tipo', tipo);
      if (uf != null) q = q.eq('uf', uf!);
      if (online) q = q.gte('ultimo_acesso', DateTime.now().toUtc().subtract(const Duration(minutes: 15)).toIso8601String());
      final t = campo.text.trim().replaceAll(RegExp(r'[%,()]'), '');
      if (t.isNotEmpty) q = q.ilike('apelido', '%$t%');
      final r = await q.order('ultimo_acesso', ascending: false, nullsFirst: false).range(itens.length, itens.length + _pag - 1);
      final l = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final fotos = await linksFotos(l.map((e) => e['foto_perfil'] as String?));
      for (final e in l) { e['_url'] = fotos[e['foto_perfil']]; }
      itens.addAll(l);
      acabou = l.length < _pag;
    } catch (_) { if (mounted) aviso(context, 'Não foi possível buscar agora.'); }
    if (mounted) setState(() => carregando = false);
  }

  bool _on(Map<String, dynamic> e) {
    final u = DateTime.tryParse('${e['ultimo_acesso'] ?? ''}');
    return u != null && DateTime.now().toUtc().difference(u.toUtc()).inMinutes < 15;
  }

  Widget _filtro(String t, bool sel, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(t), selected: sel, onSelected: (_) { f(); buscar(true); }, selectedColor: const Color(0x33D6B26E), side: BorderSide(color: sel ? ouro : linha), backgroundColor: cartao),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Buscar membros')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
            child: TextField(controller: campo, textInputAction: TextInputAction.search, onSubmitted: (_) => buscar(true), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Apelido…', suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward, color: ouro), onPressed: () => buscar(true)))),
          ),
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
              _filtro('Todos', tipo.isEmpty, () => setState(() => tipo = '')),
              _filtro('Casais', tipo == 'casal', () => setState(() => tipo = 'casal')),
              _filtro('Mulheres', tipo == 'solteira', () => setState(() => tipo = 'solteira')),
              _filtro('Homens', tipo == 'solteiro', () => setState(() => tipo = 'solteiro')),
              _filtro('🟢 Online', online, () => setState(() => online = !online)),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: DropdownButton<String?>(
                  value: uf, hint: const Text('Estado'), dropdownColor: cartao2, underline: const SizedBox(),
                  items: [const DropdownMenuItem<String?>(value: null, child: Text('Todos estados')), for (final u in _ufs) DropdownMenuItem<String?>(value: u, child: Text(u))],
                  onChanged: (v) { setState(() => uf = v); buscar(true); },
                ),
              ),
            ]),
          ),
          Expanded(
            child: itens.isEmpty
                ? Center(child: carregando ? const CircularProgressIndicator(color: ouro) : const Text('Nenhum membro encontrado.', style: TextStyle(color: suave)))
                : GridView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: itens.length + (acabou ? 0 : 1),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.78),
                    itemBuilder: (c, i) {
                      if (i == itens.length) {
                        if (!carregando) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) buscar(false); });
                        return const Center(child: CircularProgressIndicator(color: ouro));
                      }
                      final e = itens[i];
                      final url = e['_url'] as String?;
                      return InkWell(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PerfilMembro(id: '${e['id']}'))),
                        child: Container(
                          decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(10), border: Border.all(color: linha)),
                          padding: const EdgeInsets.all(6),
                          child: Column(children: [
                            Expanded(
                              child: Stack(children: [
                                Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: url == null ? Container(color: cartao2, alignment: Alignment.center, child: Text(e['tipo'] == 'casal' ? '💑' : (e['tipo'] == 'solteira' ? '👩' : '👨'), style: const TextStyle(fontSize: 28))) : reinv(Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: cartao2))))),
                                if (_on(e)) Positioned(right: 5, top: 5, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: const Color(0xFF51B36A), shape: BoxShape.circle, border: Border.all(color: cartao, width: 1.5)))),
                              ]),
                            ),
                            const SizedBox(height: 4),
                            Text('${e['apelido']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                            Text([e['cidade'], e['uf']].where((x) => x != null && '$x'.isNotEmpty).join('/'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: suave, fontSize: 10.5)),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      );
}
