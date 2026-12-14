import 'package:flutter/material.dart';
import 'comum.dart';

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

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    try {
      final p = await sb.from('perfis').select('bio, cidade, uf, procura').eq('id', sb.auth.currentUser!.id).maybeSingle();
      if (p != null) {
        bio.text = '${p['bio'] ?? ''}';
        cidade.text = '${p['cidade'] ?? ''}';
        uf = ufs.contains(p['uf']) ? p['uf'] as String : null;
        procura.addAll(((p['procura'] ?? []) as List).map((e) => '$e'));
      }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> salvar() async {
    if (cidade.text.trim().length < 2 || uf == null) { aviso(context, 'Informe cidade e UF.'); return; }
    if (procura.isEmpty) { aviso(context, 'Marque quem vocês procuram.'); return; }
    setState(() => salvando = true);
    try {
      await sb.from('perfis').update({'bio': bio.text.trim().isEmpty ? null : bio.text.trim(), 'cidade': cidade.text.trim(), 'uf': uf, 'procura': procura.toList()}).eq('id', sb.auth.currentUser!.id);
      if (mounted) { aviso(context, 'Salvo ✓'); Navigator.pop(context); }
    } catch (_) { if (mounted) { aviso(context, 'Não foi possível salvar.'); setState(() => salvando = false); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: cartao, title: const Text('Editar perfil')),
        body: carregando
            ? const Center(child: CircularProgressIndicator(color: ouro))
            : ListView(padding: const EdgeInsets.all(16), children: [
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
                FilledButton(onPressed: salvando ? null : salvar, child: Text(salvando ? 'Salvando…' : 'Salvar')),
                const SizedBox(height: 10),
                const Text('Trocar a foto do perfil e do álbum é feito no site, onde a proteção de rostos é aplicada.', style: TextStyle(color: suave, fontSize: 12)),
              ]),
      );
}
