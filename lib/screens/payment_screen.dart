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
  static const List<int> _presetTips = [0, 100, 200, 300];

  int _tip = 0;
  bool _customMode = false;
  bool _busy = false;
  final TextEditingController _customTipCtrl = TextEditingController();

  @override
  void dispose() {
    _customTipCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic>? get _inv =>
      widget.order['invoice'] as Map<String, dynamic>?;

  int _num(Object? v) => (v as num?)?.toInt() ?? 0;

  String _money(int n) => n
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

  int get _baseTotal => _num(_inv?['total'] ?? widget.order['total']);

  int get _payableTotal => _baseTotal + _tip;

  void _selectPreset(int value) {
    setState(() {
      _customMode = false;
      _tip = value;
    });
  }

  void _enableCustomTip() {
    setState(() {
      _customMode = true;
      if (_customTipCtrl.text.trim().isEmpty && _tip > 0 && !_presetTips.contains(_tip)) {
        _customTipCtrl.text = _tip.toString();
      }
      final parsed = _parseTip(_customTipCtrl.text);
      _tip = parsed ?? 0;
    });
  }

  int? _parseTip(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  Future<void> _pay(bool online) async {
    if (_busy) return;
    if (_customMode) {
      final parsed = _parseTip(_customTipCtrl.text);
      if (parsed == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لطفاً مبلغ انعام دلخواه را وارد کنید.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      _tip = parsed;
    }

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
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          title: const Text('پرداخت سفارش', style: TextStyle(fontSize: 15)),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('مبلغ قابل پرداخت',
                        style: TextStyle(fontSize: 13, color: Colors.grey)),
                    const SizedBox(height: 8),
                    Text(
                      '${_money(_payableTotal)} تومان',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_tip > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        'شامل ${_money(_tip)} تومان انعام',
                        style: const TextStyle(fontSize: 12, color: Colors.teal),
                      ),
                    ],
                  ],
                ),
              ),
            ),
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
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _presetTips)
                  ChoiceChip(
                    label: Text(t == 0 ? 'بدون انعام' : _money(t)),
                    selected: !_customMode && _tip == t,
                    onSelected: (_) => _selectPreset(t),
                  ),
                ChoiceChip(
                  label: const Text('مبلغ دلخواه'),
                  selected: _customMode,
                  onSelected: (_) => _enableCustomTip(),
                ),
              ],
            ),
            if (_customMode) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _customTipCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'مبلغ انعام دلخواه (تومان)',
                  hintText: 'مثلاً 150 یا 500',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) {
                  setState(() => _tip = _parseTip(val) ?? 0);
                },
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _busy ? null : () => _pay(true),
              icon: const Icon(Icons.credit_card),
              label: const Text('پرداخت آنلاین'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _pay(false),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('پرداخت نقدی در محل'),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  Widget _amountRow(String title, int value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: const TextStyle(fontSize: 13)),
            Text('${_money(value)} تومان', style: const TextStyle(fontSize: 13)),
          ],
        ),
      );
}
