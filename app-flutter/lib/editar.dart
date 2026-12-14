import 'package:flutter/material.dart';
import 'comum.dart';
import 'campos.dart';
import 'postar.dart';

class EditarPerfil extends StatefulWidget {
  const EditarPerfil({super.key});
  @override
  State<EditarPerfil> createState() => _EditarPerfilState();
}

class _EditarPerfilState extends State<EditarPerfil> {
  static const ufs = ['AC','AL','AP','AM','BA','CE','DF','ES','GO','MA','MT','MS','MG','PA','PB','PR','PE','PI','RJ','RN','RS','RO','RR','SC','SP','SE','TO'];
  final bio = TextEditingController(), cidade = TextEditingController();
  String? uf;
  final procura = <String>{};
  bool carregando = true, salvando = false;
  String tipo = 'solteiro';
  String? sexo1, sexo2;
  Map<String, dynamic> det = {};

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final p = await sb.from('perfis').select('bio, cidade, uf, procura, tipo, sexo_1, sexo_2, detalhes').eq('id', sb.auth.currentUser!.id).maybeSingle();
      if (p != null) {
        bio.text = '${p['bio'] ?? ''}';
        cidade.text = '${p['cidade'] ?? ''}';
        uf = ufs.contains(p['uf']) ? p['uf'] as String : null;
        procura.addAll(((p['procura'] ?? []) as List).map((e) => '$e'));
        tipo = '${p['tipo'] ?? 'solteiro'}';
        sexo1 = p['sexo_1'] as String?;
        sexo2 = p['sexo_2'] as String?;
        if (p['detalhes'] is Map) det = Map<String, dynamic>.from(p['detalhes'] as Map);
      }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> trocarFoto() async {
    final b = await escolherFoto(context);
    if (b == null || !mounted) return;
    try {
      final caminho = await subirFoto(b, album: 'publico');
      await sb.from('perfis').update({'foto_perfil': caminho}).eq('id', sb.auth.currentUser!.id);
      if (mounted) aviso(context, 'Foto de perfil trocada ✓');
    } catch (_) { if (mounted) aviso(context, 'Não foi possível trocar a foto.'); }
  }

  Map<String, dynamic> _limpo() {
    final m = <String, dynamic>{};
    det.forEach((k, v) {
      if (v == null || v == '' || (v is List && v.isEmpty)) return;
      if (v is Map) { final x = Map<String, dynamic>.from(v)..removeWhere((a, b) => b == null || b == ''); if (x.isEmpty) return; m[k] = x; return; }
      m[k] = v;
    });
    return m;
  }

  Map<String, dynamic> _pessoa(int n) { det['p$n'] = det['p$n'] is Map ? Map<String, dynamic>.from(det['p$n'] as Map) : <String, dynamic>{}; return det['p$n'] as Map<String, dynamic>; }

  Widget _rot(String t) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 4), child: Text(t, style: const TextStyle(color: suave, fontSize: 13)));

  Widget _seletor(String? valor, List ops, void Function(String?) aoMudar) => DropdownButtonFormField<String?>(
        value: ops.contains(valor) ? valor : null, dropdownColor: cartao, isExpanded: true, decoration: const InputDecoration(isDense: true),
        items: [const DropdownMenuItem<String?>(value: null, child: Text('—')), for (final o in ops) DropdownMenuItem<String?>(value: '$o', child: Text('$o'))],
        onChanged: (v) => setState(() => aoMudar(v)),
      );

  Widget _blocoPessoa(int n, String? sx) {
    final info = _pessoa(n);
    final casal = tipo == 'casal';
    final titulo = casal ? '${sx == 'M' ? 'Ele' : 'Ela'}${sexo1 == sexo2 ? ' $n' : ''}' : 'Sobre mim';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(12), border: Border.all(color: linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: const TextStyle(color: ouro, fontWeight: FontWeight.w700, fontSize: 16)),
        if (casal) ...[
          _rot('Como chamar ${sx == 'M' ? 'o Ele' : 'a Ela'} no perfil'),
          TextFormField(initialValue: '${info['nome'] ?? ''}', maxLength: 24, decoration: InputDecoration(hintText: sx == 'M' ? 'Ex.: Sr. Safado, Marido, Léo…' : 'Ex.: Sra. Equalize, Esposa, Mari…', counterText: ''), onChanged: (v) => info['nome'] = v.replaceAll(RegExp(r'[<>]'), '').trim()),
          const Text('Não use nome verdadeiro.', style: TextStyle(color: suave, fontSize: 11.5)),
        ],
        for (final c in camposPessoa) ...[
          _rot('${c[1]}'),
          if (c[2] == 'numero')
            TextFormField(
              initialValue: '${info[c[0]] ?? ''}', keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true),
              onChanged: (v) { final x = int.tryParse(v); final min = c[0] == 'altura' ? 120 : 35, max = c[0] == 'altura' ? 230 : 250; info[c[0] as String] = (x != null && x >= min && x <= max) ? x : null; },
            )
          else
            _seletor(info[c[0]] as String?, c[2] as List, (v) => info[c[0] as String] = v),
        ],
      ]),
    );
  }

  Future<void> salvar() async {
    if (cidade.text.trim().length < 2 || uf == null) { aviso(context, 'Informe cidade e UF.'); return; }
    if (procura.isEmpty) { aviso(context, 'Marque quem vocês procuram.'); return; }
    setState(() => salvando = true);
    try {
      await sb.from('perfis').update({'bio': bio.text.trim().isEmpty ? null : bio.text.trim(), 'cidade': cidade.text.trim(), 'uf': uf, 'procura': procura.toList(), 'detalhes': _limpo()}).eq('id', sb.auth.currentUser!.id);
      if (mounted) { aviso(context, 'Salvo ✓'); Navigator.pop(context); }
    } catch (_) { if (mounted) { aviso(context, 'Não foi possível salvar.'); setState(() => salvando = false); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Editar perfil')),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(padding: const EdgeInsets.all(16), children: [
                OutlinedButton.icon(onPressed: trocarFoto, icon: const Icon(Icons.add_a_photo_outlined), label: const Text('Trocar foto do perfil')),
                const SizedBox(height: 14),
                const Text('Sobre vocês', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(controller: bio, minLines: 4, maxLines: 8, maxLength: 600, decoration: const InputDecoration(hintText: 'Conte um pouco sobre vocês')),
                const SizedBox(height: 8),
                TextField(controller: cidade, decoration: const InputDecoration(hintText: 'Cidade')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(value: uf, dropdownColor: cartao, hint: const Text('UF'), items: [for (final u in ufs) DropdownMenuItem(value: u, child: Text(u))], onChanged: (v) => setState(() => uf = v)),
                const SizedBox(height: 16),
                const Text('Quem vocês procuram', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                Wrap(spacing: 8, children: [
                  for (final o in const {'casal': 'Casais', 'solteira': 'Solteiras', 'solteiro': 'Solteiros'}.entries)
                    FilterChip(label: Text(o.value), selected: procura.contains(o.key), selectedColor: ouro, checkmarkColor: const Color(0xFF1B1408), onSelected: (s) => setState(() => s ? procura.add(o.key) : procura.remove(o.key))),
                ]),
                const SizedBox(height: 16),
                const Text('Interesse em', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                Wrap(spacing: 8, children: [
                  for (final o in interesses)
                    FilterChip(label: Text(o), selected: ((det['interesse'] as List?) ?? []).contains(o), selectedColor: ouro, checkmarkColor: const Color(0xFF1B1408), onSelected: (v) => setState(() { final l = List<String>.from(((det['interesse'] as List?) ?? []).map((e) => '$e')); v ? l.add(o) : l.remove(o); det['interesse'] = l; })),
                ]),
                for (final c in camposGeral) ...[_rot('${c[1]}'), _seletor(det[c[0]] as String?, c[2] as List, (v) => det[c[0] as String] = v)],
                if (tipo == 'casal') ...[
                  _rot('Liberado para sair sozinho'),
                  for (final n in [1, 2])
                    CheckboxListTile(
                      dense: true, contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, activeColor: ouro,
                      value: det['sai_sozinho_$n'] == true,
                      title: Text(((n == 1 ? sexo1 : sexo2) == 'M' ? 'Ele é liberado para sair sozinho' : 'Ela é liberada para sair sozinha')),
                      onChanged: (v) => setState(() => det['sai_sozinho_$n'] = v == true ? true : null),
                    ),
                ],
                _blocoPessoa(1, sexo1),
                if (tipo == 'casal') _blocoPessoa(2, sexo2),
                const SizedBox(height: 16),
                const Text('O que curtem', style: TextStyle(color: ouro, fontWeight: FontWeight.w700)),
                for (final pr in praticas)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      Expanded(child: Text(pr, style: const TextStyle(fontSize: 14))),
                      DropdownButton<String?>(
                        value: ((det['praticas'] as Map?) ?? {})[pr] as String?, dropdownColor: cartao, underline: const SizedBox(), isDense: true,
                        items: [const DropdownMenuItem<String?>(value: null, child: Text('—')), for (final e in praticaNiveis.entries) DropdownMenuItem<String?>(value: e.key, child: Text(e.value, style: const TextStyle(fontSize: 13)))],
                        onChanged: (v) => setState(() { final m = Map<String, dynamic>.from((det['praticas'] as Map?) ?? {}); if (v == null) { m.remove(pr); } else { m[pr] = v; } det['praticas'] = m; }),
                      ),
                    ]),
                  ),
                const SizedBox(height: 16),
                FilledButton(onPressed: salvando ? null : salvar, child: Text(salvando ? 'Salvando…' : 'Salvar')),
                const SizedBox(height: 10),
                const Text('Toda foto passa pela proteção de rostos antes de ser enviada. Apelido, tipo de perfil e data de nascimento só a administração altera. Todos os campos são opcionais.', style: TextStyle(color: suave, fontSize: 12)),
              ]),
      );
}
