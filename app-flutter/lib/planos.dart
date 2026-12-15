// Planos e Pagamento pelo Google Play (compra dentro do app). Solteiras não veem esta tela.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'comum.dart';

class _Plano {
  final String id, nome;
  final int dias;
  final double valor; // valor de referência (o preço real vem do Google Play)
  const _Plano(this.id, this.nome, this.dias, this.valor);
}

const _planos = [
  _Plano('plano_30', 'Mensal', 30, 29.99),
  _Plano('plano_60', 'Bimestral', 60, 52.99),
  _Plano('plano_90', 'Trimestral', 90, 76.99),
  _Plano('plano_180', 'Semestral', 180, 149.99),
  _Plano('plano_360', 'Anual', 360, 299.99),
];

String _real(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

class TelaPlanos extends StatefulWidget {
  const TelaPlanos({super.key});
  @override
  State<TelaPlanos> createState() => _TelaPlanosState();
}

class _TelaPlanosState extends State<TelaPlanos> {
  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  final Map<String, ProductDetails> _prod = {};
  bool disponivel = false, carregando = true, comprando = false;
  String? acessoAte;

  @override
  void initState() {
    super.initState();
    _sub = _iap.purchaseStream.listen(_compras, onError: (_) {});
    _iniciar();
  }

  @override
  void dispose() { _sub?.cancel(); super.dispose(); }

  Future<void> _iniciar() async {
    try {
      final r = await sb.from('perfis').select('acesso_ate').eq('id', sb.auth.currentUser!.id).maybeSingle();
      acessoAte = r?['acesso_ate']?.toString();
    } catch (_) {}
    try {
      disponivel = await _iap.isAvailable();
      if (disponivel) {
        final r = await _iap.queryProductDetails(_planos.map((p) => p.id).toSet());
        for (final d in r.productDetails) { _prod[d.id] = d; }
      }
    } catch (_) {}
    if (mounted) setState(() => carregando = false);
  }

  Future<void> _compras(List<PurchaseDetails> lista) async {
    for (final c in lista) {
      if (c.status == PurchaseStatus.pending) { if (mounted) setState(() => comprando = true); continue; }
      if (c.status == PurchaseStatus.error) {
        if (mounted) { setState(() => comprando = false); aviso(context, 'A compra não foi concluída.'); }
        continue;
      }
      if (c.status == PurchaseStatus.canceled) { if (mounted) setState(() => comprando = false); continue; }
      if (c.status == PurchaseStatus.purchased || c.status == PurchaseStatus.restored) {
        var ok = false;
        try {
          final r = await sb.functions.invoke('validar-compra-google', body: {'produto': c.productID, 'token': c.verificationData.serverVerificationData});
          final d = r.data;
          ok = r.status == 200 && d is Map && d['ok'] == true;
        } catch (_) {}
        if (ok) {
          if (c.pendingCompletePurchase) { await _iap.completePurchase(c); }
          await _iniciar();
          if (mounted) { setState(() => comprando = false); aviso(context, 'Compra confirmada ✓ Seu acesso foi liberado.'); }
        } else if (mounted) {
          setState(() => comprando = false);
          aviso(context, 'Não conseguimos confirmar a compra agora. Se você foi cobrado, abra esta tela de novo em alguns minutos que o acesso é liberado.');
        }
      }
    }
  }

  Future<void> _comprar(_Plano p) async {
    final d = _prod[p.id];
    if (d == null) { aviso(context, 'Este plano ainda não está disponível na loja.'); return; }
    setState(() => comprando = true);
    try {
      await _iap.buyConsumable(purchaseParam: PurchaseParam(productDetails: d), autoConsume: false);
    } catch (_) {
      if (mounted) { setState(() => comprando = false); aviso(context, 'Não foi possível abrir o pagamento.'); }
    }
  }

  String _vence() {
    final d = DateTime.tryParse(acessoAte ?? '')?.toLocal();
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final mensal = _planos.first;
    return Scaffold(
      appBar: AppBar(backgroundColor: cartao, title: const Text('Pagamento')),
      body: carregando
          ? const Center(child: CircularProgressIndicator(color: ouro))
          : ListView(padding: const EdgeInsets.all(14), children: [
              const Center(child: Text('Escolha um plano abaixo:', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
              const SizedBox(height: 4),
              const Center(child: Text('Pagamento seguro pelo Google Play. Sem renovação automática.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 13))),
              if (_vence().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Center(child: Text('Seu acesso vale até ${_vence()}', style: const TextStyle(color: ouro)))),
              if (!disponivel) const Padding(padding: EdgeInsets.all(16), child: Text('O pagamento pelo Google Play não está disponível neste aparelho agora.', style: TextStyle(color: erro))),
              const SizedBox(height: 10),
              for (final p in _planos)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: cartao, borderRadius: BorderRadius.circular(14), border: Border.all(color: linha)),
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.nome, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)), Text('${p.dias} dias de uso', style: const TextStyle(color: suave, fontSize: 13))])),
                        Text(_prod[p.id]?.price ?? 'R\$ ${_real(p.valor)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ouro)),
                        const SizedBox(width: 12),
                        FilledButton(onPressed: (comprando || !disponivel) ? null : () => _comprar(p), child: const Text('Assinar')),
                      ]),
                    ),
                    if (p.dias > 30)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: const BoxDecoration(color: cartao2, borderRadius: BorderRadius.vertical(bottom: Radius.circular(14))),
                        child: Text('Economize R\$ ${_real(mensal.valor * p.dias / 30 - p.valor)}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF51B36A), fontSize: 13)),
                      ),
                  ]),
                ),
              if (comprando) const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator(color: ouro))),
              const Padding(padding: EdgeInsets.all(8), child: Text('Cada compra soma dias ao seu acesso. Você pode comprar de novo quando quiser.', textAlign: TextAlign.center, style: TextStyle(color: suave, fontSize: 12))),
            ]),
    );
  }
}
