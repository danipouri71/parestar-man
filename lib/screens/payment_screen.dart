// پرستار من — تکه ۱۱: صفحه پرداخت (بازسازی‌شده)
import 'package:flutter/material.dart';
import '../api_client.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.api, required this.order});
  final ApiClient api;
  final Map<String, dynamic> order;
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  int _tip = 0;
  bool _busy = false;

  Map<String, dynamic>? get _inv =>
      widget.order['invoice'] as Map<String, dynamic>?;

  int _num(Object? v) => (v as num?)?.toInt() ?? 0;

  String _money(int n) =>
      n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

  int get _total => _num(_inv?['total'] ?? widget.order['total']);

  Future<void> _pay(bool online) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final id = _num(widget.order['id']);
      if (online) {
        await widget.api.payOnline(id, _tip);
      } else {
        await widget.api.payCash(id, _tip);
      }
      messenger.showSnackBar(const SnackBar(
          content: Text('پرداخت با موفقیت ثبت شد ✓'),
          backgroundColor: Colors.green));
      navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('ApiException: ', '')),
          backgroundColor: Colors.red));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        title: const Text('پرداخت سفارش', style: TextStyle(fontSize: 15)),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            const Text('مبلغ قابل پرداخت',
                style: TextStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 8),
            Text('${_money(_total)} تومان',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          ]),
        )),
        const SizedBox(height: 12),
        if (_inv != null) ...[
          _amountRow('هزینه خدمت', _num(_inv?['base_price'])),
          _amountRow('رفت‌وآمد', _num(_inv?['travel_fee'])),
          if (_num(_inv?['urgency_amount']) > 0)
            _amountRow('فوریت', _num(_inv?['urgency_amount'])),
          if (_num(_inv?['consumables_total']) > 0)
            _amountRow('وسایل مصرفی', _num(_inv?['consumables_total'])),
        ],
        const SizedBox(height: 12),
        const Text('انعام پرستار (تومان):', style: TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [0, 30, 50, 100].map((t) => ChoiceChip(
          label: Text(t == 0 ? 'بدون انعام' : _money(t)),
          selected: _tip == t,
          onSelected: (_) => setState(() => _tip = t),
        )).toList()),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy ? null : () => _pay(true),
          icon: const Icon(Icons.credit_card),
          label: const Text('پرداخت آنلاین')),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _pay(false),
          icon: const Icon(Icons.payments_outlined),
          label: const Text('پرداخت نقدی در محل')),
        if (_busy) const Padding(
          padding: EdgeInsets.only(top: 16),
          child: Center(child: CircularProgressIndicator())),
      ]),
    ));
  }

  Widget _amountRow(String title, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(title, style: const TextStyle(fontSize: 13)),
      Text('${_money(value)} تومان', style: const TextStyle(fontSize: 13)),
    ]),
  );
}