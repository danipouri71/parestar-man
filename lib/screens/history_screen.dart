// پرستار من — تکه ۱۰: تاریخچه و جزئیات — وایرفریم‌های U13 و U14
// فیلتر + نشان رنگی وضعیت + فاکتور گذشته + سفارش مجدد

import 'package:flutter/material.dart';
import '../api_client.dart';
import '../money.dart';
import '../theme.dart';
import 'order_wizard.dart';
import 'track_screen.dart';
import 'waiting_screen.dart';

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
  void initState() {
    super.initState();
    _load();
  }

  int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) {
      final cleaned = v.replaceAll(RegExp(r'[^0-9\-]'), '');
      return int.tryParse(cleaned);
    }
    return null;
  }

  Future<void> _load() async {
    try {
      final h = await widget.api.orderHistory();
      if (!mounted) return;
      setState(() {
        _all = h;
        _loading = false;
      });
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
      ? (isDark ? const Color(0xFF34D399) : const Color(0xFF0F9D6A))
      : (s == 'cancelled' || s == 'expired'
          ? (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626))
          : (isDark ? const Color(0xFFFDE68A) : const Color(0xFFB45309)));

  Color _badgeBg(String s, bool isDark) => s == 'completed'
      ? (isDark ? const Color(0xFF0E3A2C) : const Color(0xFFE8F7F0))
      : (s == 'cancelled' || s == 'expired'
          ? (isDark ? const Color(0xFF3F161A) : const Color(0xFFFDEEEE))
          : (isDark ? const Color(0xFF3A290D) : const Color(0xFFFFF8E6)));

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? Colors.white70 : AppColors.subLight;
    final chipSelectedBg = isDark ? const Color(0xFF11403A) : AppColors.tealSoft;
    final chipSelectedFg = isDark ? Colors.white : AppColors.textLight;

    final body = Column(
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, label) in const [
                    (0, 'همه'),
                    (1, 'جاری'),
                    (2, 'انجام‌شده'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            color: _filter == i ? chipSelectedFg : null,
                          ),
                        ),
                        selected: _filter == i,
                        onSelected: (_) => setState(() => _filter = i),
                        selectedColor: chipSelectedBg,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _filtered.isEmpty
                  ? Center(
                      child: Text(
                        'سفارشی در این دسته نیست',
                        style: TextStyle(fontSize: 12.5, color: subColor),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        itemCount: _filtered.length,
                        itemBuilder: (_, i) {
                          final o = _filtered[i] as Map<String, dynamic>;
                          final s = (o['status'] ?? '').toString();
                          final svc = o['service'] is Map
                              ? Map<String, dynamic>.from(o['service'] as Map)
                              : <String, dynamic>{};
                          final totalVal = _asInt(o['total'] ?? o['total_price']);
                          final nurseName = o['nurse_name']?.toString();
                          final createdLabel =
                              (o['created_at_label'] ?? '').toString();
                          final code = (o['code'] ?? '').toString();

                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${svc['icon'] ?? '💉'} ${svc['name'] ?? ''}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _badgeBg(s, isDark),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      (o['status_label'] ?? s).toString(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: _badgeColor(s, isDark),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (createdLabel.isNotEmpty || code.isNotEmpty)
                                      Text(
                                        [
                                          if (code.isNotEmpty) code,
                                          if (createdLabel.isNotEmpty)
                                            createdLabel,
                                        ].join(' • '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: subColor,
                                        ),
                                      ),
                                    if (nurseName != null && nurseName.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          'پرستار: $nurseName',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: subColor,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              trailing: totalVal != null
                                  ? Text(
                                      '${money(totalVal)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isDark
                                            ? const Color(0xFF5EEAD4)
                                            : AppColors.teal,
                                      ),
                                    )
                                  : null,
                              onTap: () async {
                                final oid = _asInt(o['id']);
                                if (oid == null) return;
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => _DetailScreen(
                                      api: widget.api,
                                      orderId: oid,
                                    ),
                                  ),
                                );
                                if (mounted) _load();
                              },
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );

    if (widget.embedded) return body;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          title: const Text('تاریخچه سفارش‌ها', style: TextStyle(fontSize: 15)),
        ),
        body: body,
      ),
    );
  }
}

/* ═══════════ U14 — جزئیات سفارش گذشته ═══════════ */

class _DetailScreen extends StatefulWidget {
  const _DetailScreen({required this.api, required this.orderId});
  final ApiClient api;
  final int orderId;

  @override
  State<_DetailScreen> createState() => _DetailState();
}

class _DetailState extends State<_DetailScreen> {
  Map<String, dynamic>? _o;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) {
      final cleaned = v.replaceAll(RegExp(r'[^0-9\-]'), '');
      return int.tryParse(cleaned);
    }
    return null;
  }

  Future<void> _load() async {
    try {
      final raw = await widget.api.orderDetails(widget.orderId);
      if (!mounted) return;
      final orderMap = raw['order'] is Map
          ? Map<String, dynamic>.from(raw['order'] as Map)
          : (raw['data'] is Map
              ? Map<String, dynamic>.from(raw['data'] as Map)
              : raw);
      setState(() => _o = orderMap);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString(), style: const TextStyle(fontSize: 13)),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Widget _row(String l, String v, {bool bold = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? Colors.white70 : AppColors.subLight;
    final totalColor = isDark ? const Color(0xFF5EEAD4) : AppColors.teal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(l, style: TextStyle(fontSize: 12.5, color: subColor)),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                color: bold ? totalColor : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _invoiceRows(Map<String, dynamic> inv) {
    int n(String k) => _asInt(inv[k]) ?? 0;
    return [
      _row('هزینه خدمت', '${money(n('base_price'))} تومان'),
      _row('رفت‌وآمد', '${money(n('travel_fee'))} تومان'),
      if (n('urgency_amount') > 0)
        _row('فوریت', '${money(n('urgency_amount'))} تومان'),
      if (n('consumables_total') > 0)
        _row('وسایل مصرفی', '${money(n('consumables_total'))} تومان'),
      if (n('tip') > 0) _row('انعام', '${money(n('tip'))} تومان'),
      _row(
        'جمع (${inv['method'] == 'cash' ? 'نقدی' : 'آنلاین'})',
        '${money(n('total'))} تومان',
        bold: true,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final successColor = isDark ? const Color(0xFF34D399) : AppColors.success;
    final status = (o?['status'] ?? '').toString();
    final isAwaiting = status == 'awaiting_acceptance' || status == 'pending';
    final isClosed = const {'completed', 'cancelled', 'expired'}.contains(status);
    final totalVal = _asInt(o?['total_price'] ?? o?['total']);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          title: Text(
            'جزئیات ${o?['code'] ?? ''}',
            style: const TextStyle(fontSize: 15),
          ),
        ),
        body: o == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _row(
                    'وضعیت',
                    (o['status_label'] ?? (status.isEmpty ? '—' : status))
                        .toString(),
                    bold: true,
                  ),
                  _row(
                    'خدمت',
                    ((o['service'] as Map<String, dynamic>?)?['name'] ?? '—')
                        .toString(),
                  ),
                  _row(
                    'پرستار',
                    ((o['nurse'] as Map<String, dynamic>?)?['name'] ?? '—')
                        .toString(),
                  ),
                  _row('آدرس', (o['address_text'] ?? '—').toString()),
                  const Divider(height: 18),
                  if (o['invoice'] is Map)
                    ..._invoiceRows(
                      Map<String, dynamic>.from(o['invoice'] as Map),
                    ),
                  const SizedBox(height: 16),
                  if (o['review_submitted'] == true)
                    Center(
                      child: Text(
                        'امتیاز شما ثبت شد ✓',
                        style: TextStyle(fontSize: 12, color: successColor),
                      ),
                    ),
                  if (isAwaiting) ...[
                    FilledButton.icon(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => WaitingScreen(
                              api: widget.api,
                              orderId: widget.orderId,
                              code: (o['code'] ?? '').toString(),
                              initialTotal: totalVal ?? 0,
                              isImmediate: o['is_immediate'] == 1 ||
                                  o['is_immediate'] == true,
                            ),
                          ),
                        );
                        if (mounted) _load();
                      },
                      icon: const Icon(Icons.hourglass_top),
                      label: const Text('ورود به صفحه انتظار'),
                    ),
                    const SizedBox(height: 10),
                  ] else if (!isClosed && status.isNotEmpty) ...[
                    FilledButton.icon(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TrackScreen(
                              api: widget.api,
                              orderId: widget.orderId,
                            ),
                          ),
                        );
                        if (mounted) _load();
                      },
                      icon: const Icon(Icons.route),
                      label: const Text('پیگیری زنده سفارش'),
                    ),
                    const SizedBox(height: 10),
                  ],
                  FilledButton.icon(
                    onPressed: () {
                      final svc = (o['service'] as Map<String, dynamic>?) ?? {};
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ServiceDetailScreen(
                            api: widget.api,
                            service: {
                              'id': svc['id'],
                              'name': svc['name'],
                              'icon': svc['icon'] ?? '💉',
                              'needs_doctor_order':
                                  svc['needs_doctor_order'] ?? 'no',
                              'care_mode': svc['care_mode'] ?? 0,
                            },
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.repeat),
                    label: const Text('🔁 سفارش مجدد همین خدمت'),
                  ),
                ],
              ),
      ),
    );
  }
}
