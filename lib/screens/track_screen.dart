// پرستار من — تکه ۱۰: پیگیری زنده — وایرفریم U9
// تایم‌لاین مصوب + پرستار + دکمه‌های چت/پرداخت/امتیاز + به‌روزرسانی هر ۸ ثانیه

import 'dart:async';
import 'package:flutter/material.dart';
import '../api_client.dart';
import '../money.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'home_screen.dart';
import 'payment_screen.dart';
import 'rating_screen.dart';
import 'waiting_screen.dart';

const _steps = [
  ('accepted', 'پذیرفته شد'),
  ('on_the_way', 'پرستار در مسیر'),
  ('arrived', 'حاضر در محل'),
  ('verifying_doctor_order', 'بررسی دستور پزشک'),
  ('awaiting_payment', 'در انتظار پرداخت'),
  ('in_progress', 'در حال انجام'),
  ('completed', 'انجام شد'),
];

class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key, required this.api, required this.orderId});
  final ApiClient api;
  final int orderId;

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  Map<String, dynamic>? _order;
  String? _error;
  Timer? _poll;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(
        const Duration(seconds: 8), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Map<String, dynamic> _unwrapOrder(Map<String, dynamic> raw) {
    if (raw['order'] is Map) {
      return Map<String, dynamic>.from(raw['order'] as Map);
    }
    if (raw['data'] is Map) {
      final data = Map<String, dynamic>.from(raw['data'] as Map);
      if (data['order'] is Map) {
        return Map<String, dynamic>.from(data['order'] as Map);
      }
      return data;
    }
    return raw;
  }

  int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final raw = await widget.api.orderDetails(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = _unwrapOrder(raw);
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _error = e.toString());
    }
  }

  Future<void> _cancelAwaiting() async {
    if (_cancelling) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('لغو درخواست؟', style: TextStyle(fontSize: 16)),
        content: const Text(
          'لغو پیش از پذیرش رایگان است و سفارش لغو می‌شود.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ادامه'),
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
    setState(() => _cancelling = true);
    try {
      await widget.api.cancelOrder(widget.orderId);
      if (!mounted) return;
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString(), style: const TextStyle(fontSize: 13)),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          title: Text(
            'پیگیری سفارش ${o?['code'] ?? ''}',
            style: const TextStyle(fontSize: 15),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'به‌روزرسانی',
              onPressed: () => _load(),
            ),
          ],
        ),
        body: o == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => _load(),
                              child: const Text('تلاش مجدد'),
                            ),
                          ],
                        ),
                      ),
              )
            : RefreshIndicator(
                onRefresh: () => _load(),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: _body(context, o),
                ),
              ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, Map<String, dynamic> o) {
    final status = (o['status'] ?? '').toString();
    final nurse = o['nurse'] is Map
        ? Map<String, dynamic>.from(o['nurse'] as Map)
        : null;
    final invoice = o['invoice'] is Map
        ? Map<String, dynamic>.from(o['invoice'] as Map)
        : null;
    final reviewed = o['review_submitted'] == true;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final subColor = isDark ? Colors.white70 : AppColors.subLight;
    final lineColor = isDark ? AppColors.lineDark : AppColors.lineLight;
    final activeTeal = isDark ? const Color(0xFF5EEAD4) : AppColors.teal;
    final doneTextColor = isDark ? Colors.white : AppColors.textLight;
    final avatarBg = isDark ? const Color(0xFF11403A) : AppColors.tealSoft;
    final ratingColor =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B);
    final successColor = isDark ? const Color(0xFF34D399) : AppColors.success;

    final widgets = <Widget>[];

    // کارت خلاصه وضعیت و مبلغ
    final total = _asInt(invoice?['total']) ??
        _asInt(o['total_price']) ??
        _asInt(o['total']);
    widgets.add(
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('وضعیت فعلی', style: TextStyle(fontSize: 12.5, color: subColor)),
                  Text(
                    (o['status_label'] ?? (status.isEmpty ? 'نامشخص' : status))
                        .toString(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: activeTeal,
                    ),
                  ),
                ],
              ),
              if (total != null) ...[
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('مبلغ سفارش', style: TextStyle(fontSize: 12.5, color: subColor)),
                    Text(
                      '${money(total)} تومان',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
    widgets.add(const SizedBox(height: 12));

    // اگر هنوز در انتظار پذیرش است، امکان بازگشت به صفحه انتظار و لغو
    if (status == 'awaiting_acceptance' || status == 'pending') {
      widgets.add(
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => WaitingScreen(
                api: widget.api,
                orderId: widget.orderId,
                code: (o['code'] ?? '').toString(),
                initialTotal: total ?? 0,
                isImmediate: (o['is_immediate'] == 1 || o['is_immediate'] == true),
              ),
            ),
          ),
          icon: const Icon(Icons.hourglass_top),
          label: const Text('بازگشت به صفحه انتظار و افزایش فوریت'),
        ),
      );
      widgets.add(const SizedBox(height: 10));
      widgets.add(
        OutlinedButton.icon(
          onPressed: _cancelling ? null : _cancelAwaiting,
          icon: const Icon(Icons.close),
          label: Text(_cancelling ? 'در حال لغو…' : 'لغو درخواست (رایگان)'),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }

    // پرستار — مثل U8/U9
    if (nurse != null) {
      widgets.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: avatarBg,
                  child: const Text('👩‍⚕️', style: TextStyle(fontSize: 24)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (nurse['name'] ?? '').toString(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '★ ${nurse['rating_avg'] ?? '—'}',
                        style: TextStyle(fontSize: 12, color: ratingColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }

    // تایم‌لاین — U9
    final idx = _steps.indexWhere((s) => s.$1 == status);
    if (idx >= 0) {
      widgets.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: List.generate(_steps.length * 2 - 1, (i) {
                if (i.isOdd) {
                  return Container(
                    width: 2,
                    height: 14,
                    color: (i ~/ 2) < idx ? activeTeal : lineColor,
                  );
                }
                final s = _steps[i ~/ 2];
                final done = (i ~/ 2) < idx;
                final current = (i ~/ 2) == idx;
                return Row(
                  children: [
                    Icon(
                      done
                          ? Icons.check_circle
                          : (current
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off),
                      size: 18,
                      color: done || current ? activeTeal : lineColor,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      s.$2,
                      style: TextStyle(
                        fontSize: current ? 13.5 : 12.5,
                        fontWeight:
                            current ? FontWeight.bold : FontWeight.normal,
                        color: done || current ? doneTextColor : subColor,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }

    // وضعیت‌های خاص
    if (status == 'cancelled' || status == 'expired') {
      widgets.add(
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF3F161A) : const Color(0xFFFDEEEE),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
            ),
          ),
          child: Text(
            'این سفارش ${o['status_label'] ?? 'بسته شده است'}.',
            style: TextStyle(
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
              fontSize: 13,
            ),
          ),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }

    // دکمه پرداخت
    final cashPending = invoice != null &&
        invoice['status'] == 'awaiting' &&
        invoice['method'] == 'cash' &&
        invoice['cash_user_marked_at'] != null;
    if (status == 'awaiting_payment' && invoice != null && !cashPending) {
      widgets.add(
        FilledButton.icon(
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PaymentScreen(api: widget.api, order: o),
              ),
            );
            _load(silent: true);
          },
          icon: const Icon(Icons.payment),
          label: Text(
            'پرداخت فاکتور — ${money((invoice['total'] as num).toInt())} تومان',
          ),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }
    if (cashPending) {
      widgets.add(
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF3A290D) : const Color(0xFFFFF8E6),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? const Color(0xFFF59E0B) : const Color(0xFFFDBA74),
            ),
          ),
          child: Text(
            '💵 پرداخت نقدی ثبت شد — در انتظار تایید پرستار…',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF9A3412),
            ),
          ),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }

    // امتیاز — U12
    if (status == 'completed' && !reviewed) {
      widgets.add(
        FilledButton.icon(
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => RatingScreen(
                  api: widget.api,
                  orderId: widget.orderId,
                  nurseName: (nurse?['name'] ?? '').toString(),
                ),
              ),
            );
            _load(silent: true);
          },
          icon: const Icon(Icons.star),
          label: const Text('ثبت امتیاز و نظر'),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }
    if (status == 'completed' && reviewed) {
      widgets.add(
        Center(
          child: Text(
            'امتیاز شما ثبت شد ✓',
            style: TextStyle(fontSize: 12, color: successColor),
          ),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }

    // چت — تصمیم ۳۲
    if (nurse != null && status != 'cancelled' && status != 'expired') {
      widgets.add(
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  api: widget.api,
                  orderId: widget.orderId,
                  peerName: (nurse['name'] ?? 'پرستار').toString(),
                ),
              ),
            );
          },
          icon: const Icon(Icons.chat_bubble_outline),
          label: const Text('💬 گفتگو با پرستار'),
        ),
      );
      widgets.add(const SizedBox(height: 12));
    }

    widgets.add(
      OutlinedButton(
        onPressed: () => Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => HomeScreen(api: widget.api)),
          (_) => false,
        ),
        child: const Text('بازگشت به خانه'),
      ),
    );
    return widgets;
  }
}
