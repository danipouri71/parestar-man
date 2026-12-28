// پرستار من — تکه ۱۰: پیگیری زنده — وایرفریم U9
// تایم‌لاین مصوب + پرستار + دکمه‌های چت/پرداخت/امتیاز + به‌روزرسانی هر ۸ ثانیه

import 'dart:async';
import 'package:flutter/material.dart';
import '../api_client.dart';
import '../money.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'payment_screen.dart';
import 'rating_screen.dart';
import 'home_screen.dart';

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

  Future<void> _load({bool silent = false}) async {
    try {
      final o = await widget.api.orderDetails(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = o;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _error = e.toString());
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
        ),
        body: o == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(_error!, textAlign: TextAlign.center),
                      ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: _body(context, o),
              ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, Map<String, dynamic> o) {
    final status = (o['status'] ?? '').toString();
    final nurse = o['nurse'] as Map<String, dynamic>?;
    final invoice = o['invoice'] as Map<String, dynamic>?;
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
                  child: const Text('👨‍⚕️', style: TextStyle(fontSize: 24)),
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
                      size: 
