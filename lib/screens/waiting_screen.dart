// پرستار من — تکه ۹: صفحه انتظار — وایرفریم U7
// مهلت ۱۵ دقیقه سفارش فوری (مصوب) · لغو رایگان پیش از پذیرش · polling هر ۸ ثانیه · افزایش فوریت

import 'dart:async';
import 'package:flutter/material.dart';
import '../api_client.dart';
import '../theme.dart';
import 'home_screen.dart';

class WaitingScreen extends StatefulWidget {
  const WaitingScreen({
    super.key,
    required this.api,
    required this.orderId,
    required this.code,
    required this.initialTotal,
    required this.isImmediate,
  });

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
  late int _currentTotal;
  int _urgencyAmount = 0;
  bool _updatingUrgency = false;

  @override
  void initState() {
    super.initState();
    _currentTotal = widget.initialTotal;
    WidgetsBinding.instance.addObserver(this);
    _deadline = DateTime.now().add(const Duration(minutes: 15));
    _syncRemaining();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _syncRemaining());
    _poll = Timer.periodic(const Duration(seconds: 8), (_) => _check());
    _check();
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

  int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  void _goHomeKeepOrder() {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => HomeScreen(api: widget.api)),
      (_) => false,
    );
  }

    void _applyOrderPayload(Map<String, dynamic> payload) {
    final orderMap = payload['order'] is Map
        ? Map<String, dynamic>.from(payload['order'] as Map)
        : (payload['data'] is Map
            ? Map<String, dynamic>.from(payload['data'] as Map)
            : payload);

    final urgency = _asInt(
          payload['urgency_amount'] ??
              orderMap['urgency_amount'] ??
              orderMap['urgency'],
        ) ??
        _urgencyAmount;

    final base = _asInt(payload['base_price'] ?? orderMap['base_price']);
    final travel = _asInt(payload['travel_fee'] ?? orderMap['travel_fee']);
    final computedFromParts = (base != null || travel != null)
        ? (base ?? 0) + (travel ?? 0) + urgency
        : null;

    final serverTotal = _asInt(
      payload['total_price'] ?? orderMap['total_price'] ?? orderMap['total'],
    );

    final status = (orderMap['status'] ?? payload['status'] ?? '').toString();

    setState(() {
      _order = orderMap;
      _urgencyAmount = urgency;
      final resolvedTotal = serverTotal ?? computedFromParts;
      if (resolvedTotal != null && resolvedTotal > 0) {
        _currentTotal = resolvedTotal;
      } else if (_currentTotal <= 0 && widget.initialTotal > 0) {
        _currentTotal = widget.initialTotal;
      }
      if (status.isNotEmpty) {
        _status = status;
      }
    });
  }


  Future<void> _check() async {
    try {
      final o = await widget.api.orderDetails(widget.orderId);
      if (!mounted) return;
      _applyOrderPayload(o);
      final st = (o['status'] ?? '').toString();
      if (st.isNotEmpty && st != 'awaiting_acceptance') {
        _tick?.cancel();
        _poll?.cancel();
      }
    } on ApiException {
      /* تیک بعدی دوباره تلاش می‌کند */
    }
  }

  Future<void> _increaseUrgency(int delta) async {
    if (_updatingUrgency || delta <= 0) return;
    setState(() => _updatingUrgency = true);
    try {
      final res = await widget.api.updateUrgency(widget.orderId, delta);
      if (!mounted) return;
      _applyOrderPayload(res);
      await _check();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          'مبلغ فوریت سفارش به ${_money(_urgencyAmount)} تومان افزایش یافت.',
          style: const TextStyle(fontSize: 13),
        ),
        behavior: SnackBarBehavior.floating,
      ));
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString(), style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _updatingUrgency = false);
    }
  }

  Future<void> _openCustomUrgencyDialog() async {
    final ctrl = TextEditingController(text: '300000');
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مبلغ دلخواه افزایش فوریت', style: TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'مبلغ فوریت فعلی: ${_money(_urgencyAmount)} تومان',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'مبلغ افزایش (تومان)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () {
              final cleaned = ctrl.text.replaceAll(RegExp(r'[^0-9]'), '');
              final val = int.tryParse(cleaned);
              Navigator.pop(ctx, val);
            },
            child: const Text('ثبت افزایش'),
          ),
        ],
      ),
    );

    if (chosen != null && chosen > 0 && mounted) {
      await _increaseUrgency(chosen);
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('لغو درخواست؟', style: TextStyle(fontSize: 16)),
        content: const Text(
          'لغو در این مرحله رایگان است و سفارش حذف می‌شود.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ادامه انتظار'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('بله، لغو کن'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.api.cancelOrder(widget.orderId);
      if (!mounted) return;
      _goHomeKeepOrder();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString(), style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
      ));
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

  Widget _presetAddOnButton(int amount, Color borderColor, Color textColor, Color bgColor) {
    return Expanded(
      child: OutlinedButton(
        onPressed: _updatingUrgency ? null : () => _increaseUrgency(amount),
        style: OutlinedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: textColor,
          side: BorderSide(color: borderColor),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(
          '${_money(amount)}+',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ),
    );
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

    final addonBg = isDark ? const Color(0xFF3A290D) : const Color(0xFFFFF8E6);
    final addonBorder = isDark ? const Color(0xFFF59E0B) : const Color(0xFFFDBA74);
    final addonText = isDark ? const Color(0xFFFDE68A) : const Color(0xFF9A3412);
    final chipBg = isDark ? const Color(0xFF1E2226) : Colors.white;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _goHomeKeepOrder();
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('درخواست شما ثبت شد', style: TextStyle(fontSize: 15)),
            leading: IconButton(
              icon: const Icon(Icons.arrow_forward),
              tooltip: 'بازگشت به خانه',
              onPressed: _goHomeKeepOrder,
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const SizedBox(height: 12),
              if (_status == 'awaiting_acceptance') ...[
                const Center(
                  child: SizedBox(
                    width: 68,
                    height: 68,
                    child: CircularProgressIndicator(strokeWidth: 5),
                  ),
                ),
                const SizedBox(height: 16),
                const Center(
                  child: Text(
                    'در جستجوی پرستار...',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    _mmss,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: AppColors.teal,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    '⏳ مهلت پذیرش: ۱۵ دقیقه از زمان ثبت — حتی با بستن اپ، شمارش سرور ادامه دارد',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: subColor, height: 1.7),
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: statusBorder),
                  ),
                  child: Column(
                    children: [
                      Text(
                        accepted ? '✓ درخواست شما پذیرفته شد' : 'سفارش پذیرفته نشد',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: statusBorder,
                        ),
                      ),
                      if (accepted && nurseName.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('پرستار: $nurseName', style: const TextStyle(fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(
                          'صفحه پیگیری زنده در مرحله بعدی اضافه می‌شود',
                          style: TextStyle(fontSize: 11, color: subColor),
                        ),
                      ],
                      if (!accepted) ...[
                        const SizedBox(height: 6),
                        const Text(
                          'می‌توانید مبلغ فوریت را افزایش دهید یا سفارش را تکرار کنید.',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (_status == 'awaiting_acceptance') ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: addonBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: addonBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '⚡ درخواست شما هنوز پذیرفته نشده؟',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: addonText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'با افزایش قیمت، احتمال پذیرش سریع‌تر بالاتر می‌رود.',
                        style: TextStyle(fontSize: 11.5, color: addonText, height: 1.6),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _presetAddOnButton(100000, addonBorder, addonText, chipBg),
                          const SizedBox(width: 8),
                          _presetAddOnButton(200000, addonBorder, addonText, chipBg),
                          const SizedBox(width: 8),
                          _presetAddOnButton(300000, addonBorder, addonText, chipBg),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                          onPressed: _updatingUrgency ? null : _openCustomUrgencyDialog,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: chipBg,
                            foregroundColor: addonText,
                            side: BorderSide(color: addonBorder),
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 18),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(
                            _updatingUrgency ? 'در حال ثبت...' : 'مبلغ دلخواه',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('کد سفارش', style: TextStyle(fontSize: 12.5, color: subColor)),
                          Text(
                            widget.code,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('مبلغ فوریت فعلی', style: TextStyle(fontSize: 12.5, color: subColor)),
                          Text(
                            '${_money(_urgencyAmount)} تومان',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'مبلغ اولیه (وسایل بعداً اضافه می‌شود)',
                            style: TextStyle(fontSize: 12.5, color: subColor),
                          ),
                          Text(
                            '${_money(_currentTotal)} تومان',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.teal,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (_status == 'awaiting_acceptance' && widget.isImmediate) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: addonBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: addonBorder),
                  ),
                   child: Text(
                    '⏱️ اگر تا ۱۵ دقیقه پذیرفته نشود، می‌توانید مبلغ فوریت را افزایش دهید یا سفارش را تکرار کنید.',
                              style: TextStyle(
                   fontSize: 11.5,
                   color: addonText,
                   height: 1.9,
                    ),
                   ),
                ),
              ],
              const SizedBox(height: 18),
              if (_status == 'awaiting_acceptance')
                OutlinedButton.icon(
                  onPressed: _cancel,
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('لغو درخواست (رایگان)'),
                )
              else
                FilledButton(
                  onPressed: _goHomeKeepOrder,
                  child: const Text('بازگشت به خانه'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
