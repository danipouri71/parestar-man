// پرستار من — تکه ۱۰: تاریخچه و جزئیات — وایرفریم‌های U13 و U14
// فیلتر + نشان رنگی وضعیت + فاکتور گذشته + سفارش مجدد

import 'package:flutter/material.dart';
import '../api_client.dart';
import '../money.dart';
import '../theme.dart';
import 'order_wizard.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.api, this.embedded = false});
  final ApiClient api;
  final bool embedded; // وقتی داخل تب خانه است، Scaffold خودش را ندارد

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List _all = [];
  int _filter = 0; // 0 همه / 1 جاری / 2 انجام‌شده
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final h = await widget.api.orderHistory();
      if (!mounted) return;
      setState(() { _all = h; _loading = false; });
    } on ApiException {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _isActive(String s) => !['completed', 'cancelled', 'expired'].contains(s);

  List get _filtered => _all.where((o) {
    final s = (o['status'] ?? '').toString();
    if (_filter == 1) return _isActive(s);
    if (_filter == 2) return s == 'completed';
    return true;
  }).toList();

  Color _badgeColor(String s, bool isDark) => s == 'completed'
      ? (isDark ? const Color(0xFF34D399
