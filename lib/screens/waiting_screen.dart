// پرستار من — تکه ۹: صفحه انتظار — وایرفریم U7
// مهلت ۱۵ دقیقه سفارش فوری (مصوب) · لغو رایگان پیش از پذیرش · polling هر ۸ ثانیه

import 'dart:async';
import 'package:flutter/material.dart';
import '../api_client.dart';
import '../theme.dart';
import 'home_screen.dart';

class WaitingScreen extends StatefulWidget {
  const WaitingScreen({super.key, required this.api, required this.orderId,
    required this.code, required this.initialTotal, required this.isImmediate});
  final ApiClient api;
  final int orderId;
  final String code;
  final int initialTotal;
  final bool isImmediate;

  @override
  State<WaitingScreen> createState() => _WaitingState();
}

class _WaitingState extends State<WaitingScreen> with WidgetsBindingObserver {
   Timer? _tick, _poll;
  DateTime? _deadline;
  int _remaining = 15 * 60;
  String _status = 'awaiting_acceptance';
  Map<String, dynamic>? _order;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _deadline = DateTime.now().add(const Duration(minutes: 15));
    _syncRemaining();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _syncRemaining());
    _poll = Timer.periodic(const Duration(seconds: 8), (_) => _check());
  }

  void _syncRemaining() {
    final dl = _deadline;
    if (dl == null) return;
    final diff = dl.difference(DateTime.now()).inSeconds;
    final next = diff > 0 ? diff : 0;
    if (mounted && next != _remaining) {
      setState(() => _remaining = next);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncRemaining();
      _check();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final o = await widget.api.orderDetails(widget.orderId);
      if (!mounted) return;
      final st = (o['status'] ?? '').toString();
      if (st != 'awaiting_acceptance') {
        _tick?.cancel(); _poll?.cancel();
        setState(() { _status = st; _order = o; });
      }
    } on ApiException {
      /* تیک بعدی دوباره تلاش می‌کند */
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('لغو درخواست؟', style: TextStyle(fontSize: 16)),
      content: const Text('لغو در این مرحله رایگان است و سفارش حذف می‌شود.',
          style: TextStyle(fontSize: 13)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ادامه انتظار')),
        FilledButton(onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('بله، لغو کن')),
      ]));
    if (ok != true || !mounted) return;
    try {
      await widget.api.cancelOrder(widget.orderId);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => HomeScreen(api: widget.api)), (_) => false);
    } on ApiException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString(), style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.danger, behavior: SnackBarBehavior.floating));
    }
  }

  String get _mmss =>
      '${(_remaining ~/ 60).toString().padLeft(2, '0')}:${(_remaining % 60).toString().padLeft(2, '0')}';

  String _money(int n) {
    final s = n.abs().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return n < 0 ? '-$b' : b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final accepted = _status == 'accepted';
    final nurseName = (_order?['nurse']?['name'] ?? '').toString();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? Colors.white70 : AppColors.subLight;
    final statusBg = accepted
        ? (isDark ? const Color(0xFF0E3A2C) : const Color(0xFFE8F7F0))
        : (isDark ? const Color(0xFF3F161A) : const Color(0xFFFDEEEE));
    final statusBorder = accepted
        ? (isDark ? const Color(0xFF34D399) : const Color(0xFF0F9D6A))
        : (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626));

    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(title: const Text('درخواست شما ثبت شد', style: TextStyle(fontSize: 15))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const SizedBox(height: 24),
        if (_status == 'awaiting_acceptance') ...[
          const Center(child: SizedBox(width: 64, height: 64,
            child: CircularProgressIndicator(strokeWidth: 5))),
          const SizedBox(height: 20),
          const Center(child: Text('در جستجوی پرستار…',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold))),
          const SizedBox(height: 8),
          Center(child: Text(_mmss, style: const TextStyle(
              fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.teal))),
          const SizedBox(height: 8),
          Center(child: Text('به‌محض پذیرش، اطلاع می‌گیرید',
              style: Theme.of(context).textTheme.bodySmall)),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: statusBorder),
            ),
            child: Column(children: [
              Text(accepted ? '✓ درخواست شما پذیرفته شد' : 'سفارش پذیرفته نشد',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold,
                      color: statusBorder)),
              if (accepted && nurseName.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('پرستار: $nurseName', style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 4),
                Text('صفحه پیگیری زنده در مرحله بعدی اضافه می‌شود',
                    style: TextStyle(fontSize: 11, color: subColor)),
              ],
              if (!accepted) ...[
                const SizedBox(height: 6),
                const Text('می‌توانید فوریت را افزایش دهید یا سفارش را تکرار کنید.',
                    style: TextStyle(fontSize: 12.5)),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 20),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('کد سفارش', style: TextStyle(fontSize: 12.5, color: subColor)),
            Text(widget.code, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          ]),
          const Divider(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('مبلغ اولیه (وسایل بعداً اضافه می‌شود)',
                style: TextStyle(fontSize: 12.5, color: subColor)),
            Text('${_money(widget.initialTotal)} تومان',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.teal)),
          ]),
        ]))),
        if (_status == 'awaiting_acceptance' && widget.isImmediate) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF3A290D) : const Color(0xFFFFF8E6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isDark ? const Color(0xFFF59E0B) : const Color(0xFFFDBA74)),
            ),
            child: Text(
              '⏱️ اگر تا ۱۵ دقیقه پذیرفته نشود، می‌توانید فوریت را افزایش دهید یا سفارش را تکرار کنید.',
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF9A3412),
                height: 1.9,
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (_status == 'awaiting_acceptance')
          OutlinedButton.icon(onPressed: _cancel,
            icon: const Icon(Icons.close, size: 18),
            label: const Text('لغو درخواست (رایگان)'))
        else
          FilledButton(onPressed: () => Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => HomeScreen(api: widget.api)), (_) => false),
            child: const Text('بازگشت به خانه')),
      ]),
    ));
  }
}
