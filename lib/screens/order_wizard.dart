// پرستار من — تکه ۹: جریان ثبت سفارش — وایرفریم‌های U2 تا U6
// همه قیمت‌ها از سرور (قاعده ۱) · فوریت حداقل ۱۰۰ هزار (تصمیم ۵)
// تاریخ شمسی (تصمیم ۴۳) · نسخه اختیاری (تصمیم ۲ و ۱۹)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../api_client.dart';
import '../models/order_draft.dart';
import '../theme.dart';
import '../widgets/step_header.dart';
import 'waiting_screen.dart';

String _faDigits(String s) {
  const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(en[i], fa[i]);
  }
  return s;
}

String _formatJalaliDateTime(DateTime dt) {
  final j = Jalali.fromDateTime(dt);
  final two = (int v) => v.toString().padLeft(2, '0');
  return _faDigits(
      '${j.year}/${two(j.month)}/${two(j.day)} — ${two(dt.hour)}:${two(dt.minute)}');
}

/* ═══════════════ قالب مشترک گام‌ها ═══════════════ */

class _Shell extends StatelessWidget {
  const _Shell({required this.title, required this.step, required this.children});
  final String title;
  final int step;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          title: Text(title, style: const TextStyle(fontSize: 15)),
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          StepHeader(step: step),
          const SizedBox(height: 16),
          ...children,
        ]),
      ),
    );
  }
}

Widget _infoBox(String text) => Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: const Color(0xFFE8F2FC),
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: const Color(0xFFBFDBFE)),
  ),
  child: Text(text, style: const TextStyle(fontSize: 11.5, color: Color(0xFF1E40AF), height: 1.9)),
);

Widget _priceBox(Map<String, dynamic>? q, {int urgency = 0}) {
  final base = q == null ? 0 : (q['base_price'] as num).toInt();
  final travel = q == null ? 0 : (q['travel_fee'] as num).toInt();
  final total = base + travel + urgency;
  return Builder(builder: (context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.cardDark : Colors.white;
    final border = isDark ? Colors.white12 : AppColors.lineLight;
    final fg = isDark ? Colors.white : AppColors.textLight;
    final sub = isDark ? Colors.white70 : const Color(0xFF4B5563);
    Row row(String l, String v, {bool bold = false}) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(l, style: TextStyle(fontSize: 12.5, color: bold ? fg : sub, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        Text(v, style: TextStyle(fontSize: 12.5, color: fg, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(children: [
        row('قیمت مبنا', base == 0 ? '—' : '${_money(base)} تومان'),
        const SizedBox(height: 6),
        row('رفت‌وآمد', travel == 0 ? '—' : '${_money(travel)} تومان'),
        if (urgency > 0) ...[const SizedBox(height: 6), row('افزایش فوریت', '+ ${_money(urgency)} تومان')],
        const Divider(height: 18),
        row('جمع', '${_money(total)} تومان', bold: true),
      ]),
    );
  });
}

String _money(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    b.write(s[i]);
    final left = s.length - 1 - i;
    if (left > 0 && left % 3 == 0) b.write(',');
  }
  return b.toString();
}

void _snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(content: Text(m, style: const TextStyle(fontSize: 13)),
        backgroundColor: AppColors.danger, behavior: SnackBarBehavior.floating));

/* ═══════════════ گام ۱ — U2 جزئیات خدمت ═══════════════ */

class ServiceDetailScreen extends StatefulWidget {
  const ServiceDetailScreen({super.key, required this.api, required this.service});
  final ApiClient api;
  final Map<String, dynamic> service;

  @override
  State<ServiceDetailScreen> createState() => _U2State();
}

class _U2State extends State<ServiceDetailScreen> {
  late final OrderDraft _d;
  bool _loading = true;
  String? _err;
  final _rxCode = TextEditingController();

  static const _careOptions = [
    ('day_shift', 'شیفت روز', '۱۲ ساعت — ۸ صبح تا ۸ شب'),
    ('hourly_day', 'ساعتی روز', 'به ازای هر ساعت'),
    ('night_shift', 'شیفت شب', '۱۲ ساعت — ۸ شب تا ۸ صبح'),
    ('hourly_night', 'ساعتی شب', 'به ازای هر ساعت'),
  ];

  @override
  void initState() {
    super.initState();
    final s = widget.service;
    _d = OrderDraft(
      serviceId: (s['id'] as num).toInt(),
      serviceName: (s['name'] ?? '').toString(),
      serviceIcon: (s['icon'] ?? '💉').toString(),
      needsDoctorOrder: (s['needs_doctor_order'] ?? 'no').toString(),
      isCare: s['care_mode'] == 1 || s['care_mode'] == true,
    );
    if (_d.isCare) _d.careShift = 'day_shift';
    _loadQuote();
  }

  Future<void> _loadQuote() async {
    setState(() { _loading = true; _err = null; });
    try {
      final q = await widget.api.quote({
        'service_id': _d.serviceId,
        if (_d.isCare) 'care_shift': _d.careShift,
        if (_d.isCare && _d.careShift!.startsWith('hourly')) 'care_hours': _d.careHours,
      });
      _d.basePrice = (q['base_price'] as num).toInt();
      _d.travelFee = (q['travel_fee'] as num).toInt();
      setState(() => _err = null);
    } on ApiException catch (e) {
      setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickRx() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (x != null) setState(() => _d.prescriptionPath = x.path);
  }

  @override
  Widget build(BuildContext context) {
    final needsRx = _d.needsDoctorOrder != 'no';
    return _Shell(
      title: _d.serviceName, step: 1,
      children: [
        if (_d.isCare) ...[
          Text('نوع مراقبت', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          RadioGroup<String>(
            groupValue: _d.careShift,
            onChanged: (v) { setState(() => _d.careShift = v); _loadQuote(); },
            child: Column(
              children: _careOptions.map((o) => RadioListTile<String>(
                value: o.$1,
                title: Text(o.$2, style: const TextStyle(fontSize: 13.5)),
                subtitle: Text(o.$3, style: const TextStyle(fontSize: 11)),
                dense: true,
              )).toList(),
            ),
          ),
          if (_d.careShift!.startsWith('hourly')) ...[
            Row(children: [
              const Text('تعداد ساعت:', style: TextStyle(fontSize: 13)),
              const Spacer(),
              IconButton(onPressed: _d.careHours > 1
                  ? () { setState(() => _d.careHours--); _loadQuote(); } : null,
                  icon: const Icon(Icons.remove_circle_outline)),
              Text('${_d.careHours}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(onPressed: _d.careHours < 12
                  ? () { setState(() => _d.careHours++); _loadQuote(); } : null,
                  icon: const Icon(Icons.add_circle_outline)),
            ]),
          ],
          const SizedBox(height: 8),
        ] else ...[
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
            Text(_d.serviceIcon, style: const TextStyle(fontSize: 30)),
            const SizedBox(height: 6),
            Text(_d.serviceName, style: Theme.of(context).textTheme.titleMedium),
          ]))),
          const SizedBox(height: 12),
        ],

        if (needsRx) ...[
          _infoBox('ℹ️ این خدمت نیازمند دستور پزشک است. عکس نسخه یا کد رهگیری را اختیاری بارگذاری کنید؛ '
              'پرستار پس از حضور در محل، دستور پزشک را بررسی و تایید می‌کند.'),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _pickRx,
            icon: const Icon(Icons.attach_file),
            label: Text(_d.prescriptionPath == null
                ? '📎 بارگذاری عکس نسخه (اختیاری)' : 'نسخه انتخاب شد ✓ — تغییر'),
          ),
          const SizedBox(height: 8),
          TextField(controller: _rxCode,
            keyboardType: TextInputType.text,
            onChanged: (v) => _d.rxTrackingCode = v,
            decoration: const InputDecoration(hintText: 'کد رهگیری نسخه (اختیاری)')),
          const SizedBox(height: 12),
        ],

        if (_err != null) _infoBox('⚠️ $_err'),
        _loading
            ? const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
            : _priceBox({'base_price': _d.basePrice, 'travel_fee': _d.travelFee}),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _loading ? null : () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => AddressScreen(api: widget.api, draft: _d))),
          child: const Text('ادامه'),
        ),
      ],
    );
  }
}

/* ═══════════════ گام ۲ — U3 آدرس و لوکیشن ═══════════════ */

class AddressScreen extends StatefulWidget {
  const AddressScreen({super.key, required this.api, required this.draft});
  final ApiClient api;
  final OrderDraft draft;

  @override
  State<AddressScreen> createState() => _U3State();
}

class _U3State extends State<AddressScreen> {
  List _saved = [];
  int? _selectedId;
  bool _fromMap = false;
  final _addr = TextEditingController();

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final a = await widget.api.addresses();
      setState(() => _saved = a);
      if (_saved.isNotEmpty) _pick(_saved.first as Map<String, dynamic>);
    } on ApiException catch (e) { if (mounted) _snack(context, e.toString()); }
  }

  void _pick(Map<String, dynamic> a) {
    _selectedId = (a['id'] as num).toInt();
    _fromMap = false;
    widget.draft
      ..addressText = (a['full_address'] ?? '').toString()
      ..lat = (a['lat'] as num?)?.toDouble()
      ..lng = (a['lng'] as num?)?.toDouble()
      ..cityId = (a['city_id'] as num?)?.toInt();
    _addr.text = widget.draft.addressText ?? '';
    setState(() {});
  }

  Future<void> _openMap() async {
    final r = await Navigator.of(context).push<Map<String, dynamic>>(
    MaterialPageRoute(builder: (_) => const _MapPlaceholder()));
      if (r == null) return;
    final latNum = r['lat'] as num?;
    final lngNum = r['lng'] as num?;
    if (latNum == null || lngNum == null) {
      if (mounted) _snack(context, 'مختصات انتخاب‌شده نامعتبر است.');
      return;
    }
    _selectedId = null;
    _fromMap = true;
    widget.draft
      ..lat = latNum.toDouble()
      ..lng = lngNum.toDouble()
      ..cityId = (r['city_id'] as num?)?.toInt();
    final pickedAddr = (r['address'] ?? '').toString().trim();
    if (pickedAddr.isNotEmpty) {
      widget.draft.addressText = pickedAddr;
      _addr.text = pickedAddr;
    }
    setState(() {});
  }

  Future<void> _continue() async {
    final d = widget.draft;
    d.addressText = _addr.text.trim();
    if (d.addressText!.isEmpty || d.lat == null || d.lng == null) {
      _snack(context, 'آدرس و موقعیت روی نقشه الزامی است.');
      return;
    }
    if (_fromMap && d.saveAddress) {
      try {
        await widget.api.addAddress({
          'title': d.addressTitle ?? 'آدرس جدید',
          'full_address': d.addressText, 'lat': d.lat, 'lng': d.lng,
          if (d.cityId != null) 'city_id': d.cityId,
        });
      } on ApiException catch (e) { if (mounted) _snack(context, e.toString()); }
    }
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PatientScreen(api: widget.api, draft: d)));
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return _Shell(
      title: 'آدرس دریافت خدمت', step: 2,
      children: [
        OutlinedButton.icon(onPressed: _openMap, icon: const Icon(Icons.map_outlined),
          label: const Text('🎯 انتخاب موقعیت روی نقشه')),
        if (d.lat != null && _fromMap && _selectedId == null)
          Padding(padding: const EdgeInsets.only(top: 6),
            child: Text('📍 موقعیت انتخاب شد: ${d.lat!.toStringAsFixed(4)} , ${d.lng!.toStringAsFixed(4)}',
              style: Theme.of(context).textTheme.bodySmall)),
        const SizedBox(height: 10),
        TextField(controller: _addr, maxLines: 2,
          decoration: const InputDecoration(hintText: 'نشانی کامل — نمونه: سردشت، خیابان آزادی، پلاک ۱۲')),
        const SizedBox(height: 8),
        CheckboxListTile(value: d.saveAddress, dense: true,
          onChanged: (v) => setState(() => d.saveAddress = v ?? false),
          title: const Text('ذخیره این آدرس برای دفعه‌های بعد', style: TextStyle(fontSize: 12.5))),

        if (_saved.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('آدرس‌های ذخیره‌شده', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          ..._saved.map((a) => Card(child: ListTile(dense: true,
            leading: Icon(_selectedId == (a['id'] as num).toInt()
                ? Icons.radio_button_checked : Icons.radio_button_off,
                color: AppColors.teal),
            title: Text((a['title'] ?? 'آدرس').toString(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            subtitle: Text((a['full_address'] ?? '').toString(),
                style: const TextStyle(fontSize: 11), maxLines: 2),
            onTap: () => _pick(a as Map<String, dynamic>)))),
        ],
        const SizedBox(height: 16),
        FilledButton(onPressed: _continue, child: const Text('ادامه')),
      ],
    );
  }
}

/// جای اتصال پلاگین نشان (تصمیم ۳۷) — فعال‌سازی نهایی کار تیم است
class _MapPlaceholder extends StatefulWidget {
  const _MapPlaceholder();
  @override
  State<_MapPlaceholder> createState() => _MapPlaceholderState();
}

class _MapPlaceholderState extends State<_MapPlaceholder> {
  final _lat = TextEditingController(text: '36.1607');
  final _lng = TextEditingController(text: '45.2994');

  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(title: const Text('انتخاب موقعیت', style: TextStyle(fontSize: 15))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _infoBox('🗺️ این صفحه جای اتصال نقشه نشان است و در نسخه نهایی توسط تیم توسعه با پلاگین نقشه جایگزین می‌شود. '
            'فعلاً مختصات را دستی وارد یا پیش‌فرض سردشت را تایید کنید.'),
        const SizedBox(height: 12),
        TextField(controller: _lat, keyboardType: TextInputType.number,
            decoration: const InputDecoration(hintText: 'عرض جغرافیایی (lat)')),
        const SizedBox(height: 8),
        TextField(controller: _lng, keyboardType: TextInputType.number,
            decoration: const InputDecoration(hintText: 'طول جغرافیایی (lng)')),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.of(context).pop(
            {'lat': double.tryParse(_lat.text), 'lng': double.tryParse(_lng.text)}),
            child: const Text('تایید موقعیت')),
      ]),
    ));
  }
}

/* ═══════════════ گام ۳ — U4 اطلاعات بیمار ═══════════════ */

class PatientScreen extends StatefulWidget {
  const PatientScreen({super.key, required this.api, required this.draft});
  final ApiClient api;
  final OrderDraft draft;

  @override
  State<PatientScreen> createState() => _U4State();
}

class _U4State extends State<PatientScreen> {
  List _saved = [];
  int? _selectedPatientId;
  final _name = TextEditingController();
  final _cond = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final p = await widget.api.patients();
      setState(() => _saved = p);
    } on ApiException catch (_) {}
  }

  void _continue() {
    if (_selectedPatientId == null && _name.text.trim().length < 2) {
      _snack(context, 'نام بیمار را وارد کنید.');
      return;
    }
    widget.draft
      ..patientId = _selectedPatientId
      ..patientName = _name.text.trim()
      ..conditionNote = _cond.text.trim()
      ..nurseNote = _note.text.trim();
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => TimeUrgencyScreen(api: widget.api, draft: widget.draft)));
  }

  @override
  Widget build(BuildContext context) {
    return _Shell(
      title: 'اطلاعات بیمار', step: 3,
      children: [
        if (_saved.isNotEmpty) ...[
          Text('پروفایل‌های ذخیره‌شده', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: _saved.map((p) {
            final id = (p['id'] as num).toInt();
            return ChoiceChip(label: Text((p['full_name'] ?? '').toString(),
                style: const TextStyle(fontSize: 12)),
              selected: _selectedPatientId == id,
              onSelected: (s) => setState(() { _selectedPatientId = s ? id : null; }),
              selectedColor: AppColors.tealSoft);
          }).toList()),
          const SizedBox(height: 12),
        ],
        TextField(controller: _name, textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'نام بیمار')),
        const SizedBox(height: 8),
        TextField(controller: _cond, maxLines: 2,
          decoration: const InputDecoration(hintText: 'توضیح وضعیت — نمونه: بیمار دیابتی، رگ دست چپ ضعیف')),
        const SizedBox(height: 8),
        TextField(controller: _note, maxLines: 2,
          decoration: const InputDecoration(hintText: 'یادداشت برای پرستار (اختیاری)')),
        const SizedBox(height: 12),
        _infoBox('🔒 این اطلاعات فقط برای پرستارِ همین سفارش نمایش داده می‌شود.'),
        const SizedBox(height: 16),
        FilledButton(onPressed: _continue, child: const Text('ادامه')),
      ],
    );
  }
}

/* ═══════════════ گام ۴ — U5 زمان و فوریت ═══════════════ */

class TimeUrgencyScreen extends StatefulWidget {
  const TimeUrgencyScreen({super.key, required this.api, required this.draft});
  final ApiClient api;
  final OrderDraft draft;

  @override
  State<TimeUrgencyScreen> createState() => _U5State();
}

class _U5State extends State<TimeUrgencyScreen> {
  DateTime? _scheduled;
  int _urgency = 0;

  String _jalali(DateTime dt) => _formatJalaliDateTime(dt);

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final baseJ = Jalali.fromDateTime(now.add(const Duration(days: 1)));
    int selYear = baseJ.year;
    int selMonth = baseJ.month;
    int selDay = baseJ.day;

    final pickedJ = await showDialog<Jalali>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setDlg) {
          final maxDay = Jalali(selYear, selMonth, 1).monthLength;
          if (selDay > maxDay) selDay = maxDay;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('انتخاب تاریخ شمسی', style: TextStyle(fontSize: 15)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: selYear,
                        decoration: const InputDecoration(labelText: 'سال'),
                        items: [baseJ.year, baseJ.year + 1]
                            .map((y) => DropdownMenuItem(value: y, child: Text(_faDigits('$y'))))
                            .toList(),
                        onChanged: (v) => setDlg(() => selYear = v ?? selYear),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: selMonth,
                        decoration: const InputDecoration(labelText: 'ماه'),
                        items: List.generate(12, (i) => i + 1)
                            .map((m) => DropdownMenuItem(value: m, child: Text(_faDigits('$m'))))
                            .toList(),
                        onChanged: (v) => setDlg(() => selMonth = v ?? selMonth),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: selDay,
                        decoration: const InputDecoration(labelText: 'روز'),
                        items: List.generate(maxDay, (i) => i + 1)
                            .map((d) => DropdownMenuItem(value: d, child: Text(_faDigits('$d'))))
                            .toList(),
                        onChanged: (v) => setDlg(() => selDay = v ?? selDay),
                      ),
                    ),
                  ]),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, Jalali(selYear, selMonth, selDay)),
                  child: const Text('تایید تاریخ'),
                ),
              ],
            ),
          );
        });
      },
    );
    if (pickedJ == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (time == null || !mounted) return;

    final g = pickedJ.toGregorian();
    final dt = DateTime(g.year, g.month, g.day, time.hour, time.minute);
    if (dt.isBefore(DateTime.now().add(const Duration(hours: 1)))) {
      _snack(context, 'سفارش زمان‌دار باید حداقل یک ساعت آینده باشد.');
      return;
    }
    setState(() {
      widget.draft.immediate = false;
      _scheduled = dt;
    });
  }

  Future<void> _customUrgency() async {
    final c = TextEditingController();
    final v = await showDialog<int>(context: context, builder: (_) => AlertDialog(
      title: const Text('مبلغ دلخواه فوریت', style: TextStyle(fontSize: 16)),
      content: TextField(controller: c, keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(hintText: 'حداقل ۱۰۰۰۰۰ تومان — بدون سقف')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
        FilledButton(onPressed: () => Navigator.pop(context, int.tryParse(c.text)),
            child: const Text('تایید')),
      ]));
    if (v == null) return;
    if (v > 0 && v < 100000) { _snack(context, 'حداقل افزایش فوریت ۱۰۰,۰۰۰ تومان است.'); return; }
    setState(() => _urgency = v);
  }

  void _continue() {
    final d = widget.draft;
    if (!d.immediate && _scheduled == null) {
      _snack(context, 'زمان سفارش را مشخص کنید یا «همین حالا» را انتخاب کنید.');
      return;
    }
    d
      ..immediate = d.immediate && _scheduled == null
      ..scheduledAt = _scheduled
      ..urgency = _urgency;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ReviewScreen(api: widget.api, draft: d)));
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return _Shell(
      title: 'زمان و فوریت', step: 4,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, icon: Icon(Icons.bolt), label: Text('همین حالا')),
            ButtonSegment(value: false, icon: Icon(Icons.schedule), label: Text('زمان مشخص')),
          ],
          selected: {d.immediate},
          onSelectionChanged: (s) => setState(() => d.immediate = s.first),
        ),
        if (!d.immediate) ...[
          const SizedBox(height: 10),
          Card(child: ListTile(dense: true,
            leading: const Icon(Icons.calendar_month, color: AppColors.teal),
            title: Text(_scheduled == null ? 'انتخاب تاریخ و ساعت' : _jalali(_scheduled!),
                style: const TextStyle(fontSize: 13)),
            trailing: const Icon(Icons.edit_outlined, size: 18),
            onTap: _pickDateTime)),
        ],
        const SizedBox(height: 14),
        Text('افزایش فوریت (اختیاری — برای پذیرش سریع‌تر)',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('بدون افزایش', style: TextStyle(fontSize: 12)),
            selected: _urgency == 0, onSelected: (_) => setState(() => _urgency = 0),
            selectedColor: AppColors.tealSoft),
          ChoiceChip(label: const Text('+۱۰۰ هزار', style: TextStyle(fontSize: 12)),
            selected: _urgency == 100000, onSelected: (_) => setState(() => _urgency = 100000),
            selectedColor: AppColors.tealSoft),
          ChoiceChip(label: const Text('+۲۰۰ هزار', style: TextStyle(fontSize: 12)),
            selected: _urgency == 200000, onSelected: (_) => setState(() => _urgency = 200000),
            selectedColor: AppColors.tealSoft),
          ChoiceChip(label: const Text('+۳۰۰ هزار', style: TextStyle(fontSize: 12)),
            selected: _urgency == 300000, onSelected: (_) => setState(() => _urgency = 300000),
            selectedColor: AppColors.tealSoft),
          ChoiceChip(label: const Text('مبلغ دلخواه', style: TextStyle(fontSize: 12)),
            selected: _urgency > 0 && _urgency != 100000 && _urgency != 200000 && _urgency != 300000,
            onSelected: (_) => _customUrgency(), selectedColor: AppColors.tealSoft),
        ]),
        const SizedBox(height: 14),
        _priceBox({'base_price': d.basePrice, 'travel_fee': d.travelFee}, urgency: _urgency),
        const SizedBox(height: 16),
        FilledButton(onPressed: _continue, child: const Text('ادامه')),
      ],
    );
  }
}

/* ═══════════════ گام ۵ — U6 تایید نهایی ═══════════════ */

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.api, required this.draft});
  final ApiClient api;
  final OrderDraft draft;

  @override
  State<ReviewScreen> createState() => _U6State();
}

class _U6State extends State<ReviewScreen> {
  bool _busy = false;
  String? _schedLabel;

  @override
  void initState() {
    super.initState();
    final s = widget.draft.scheduledAt;
    if (s != null) {
      _schedLabel = _formatJalaliDateTime(s);
    }
  }

  Row _row(String l, String v, {bool bold = false}) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(l, style: const TextStyle(fontSize: 12.5, color: AppColors.subLight)),
      const SizedBox(width: 16),
      Expanded(child: Text(v, textAlign: TextAlign.left,
          style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.bold : FontWeight.normal))),
    ]);

      Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final r = await widget.api.createOrder(
        widget.draft.toApi(),
        prescriptionPath: widget.draft.prescriptionPath,
      );
      if (!mounted) return;
      final Map<String, dynamic> orderMap = r['order'] is Map
          ? Map<String, dynamic>.from(r['order'] as Map)
          : (r['data'] is Map
              ? Map<String, dynamic>.from(r['data'] as Map)
              : r);

      int? asInt(dynamic v) {
        if (v is int) return v;
        if (v is num) return v.toInt();
        if (v is String) return int.tryParse(v);
        return null;
      }

      final draftTotal =
          widget.draft.basePrice + widget.draft.travelFee + widget.draft.urgency;
      final serverTotal = asInt(r['total_price']) ??
          asInt(orderMap['total_price']) ??
          asInt(r['total']) ??
          asInt(orderMap['total']);
      final base = asInt(r['base_price']) ?? asInt(orderMap['base_price']);
      final travel = asInt(r['travel_fee']) ?? asInt(orderMap['travel_fee']);
      final urgency = asInt(r['urgency_amount']) ??
          asInt(orderMap['urgency_amount']) ??
          asInt(r['urgency']) ??
          asInt(orderMap['urgency']);
      final computedServerTotal = (base != null || travel != null || urgency != null)
          ? (base ?? 0) + (travel ?? 0) + (urgency ?? 0)
          : null;
      final initialTotal = serverTotal ?? computedServerTotal ?? draftTotal;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => WaitingScreen(
            api: widget.api,
            orderId: (asInt(r['order_id']) ?? asInt(orderMap['id']) ?? 0),
            code: (r['code'] ?? orderMap['code'] ?? '').toString(),
            initialTotal: initialTotal,
            isImmediate: widget.draft.immediate,
          ),
        ),
      );
    } on ApiException catch (e) {
      _snack(context, e.toString());
      setState(() => _busy = false);
    }
  }



  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return _Shell(
      title: 'تایید نهایی', step: 5,
      children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
          _row('خدمت', '${d.serviceIcon} ${d.serviceName}'),
          const Divider(height: 16),
          _row('بیمار', d.patientId != null ? 'پروفایل ذخیره‌شده ✓' : d.patientName),
          const Divider(height: 16),
          _row('آدرس', d.addressText ?? '—', bold: false),
          const Divider(height: 16),
          _row('زمان', d.immediate ? '⚡ همین حالا' : (_schedLabel ?? '—')),
          const Divider(height: 16),
          _row('نسخه', d.prescriptionPath != null
              ? 'آپلود شد ✓' : (d.rxTrackingCode?.isNotEmpty == true ? 'کد رهگیری ثبت شد ✓' : '—')),
          const Divider(height: 16),
          _row('قیمت مبنا', '${_money(d.basePrice)} تومان'),
          const SizedBox(height: 6),
          _row('رفت‌وآمد', '${_money(d.travelFee)} تومان'),
          const SizedBox(height: 6),
          _row('فوریت', d.urgency > 0 ? '+ ${_money(d.urgency)} تومان' : '—'),
          const Divider(height: 16),
          _row('جمع', '${_money(d.basePrice + d.travelFee + d.urgency)} تومان', bold: true),
        ]))),
        const SizedBox(height: 8),
        Text('مبلغ نهایی پس از ثبت وسایل مصرفی توسط پرستار و پیش از پرداخت نمایش داده می‌شود.',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'در حال ثبت…' : 'ثبت درخواست')),
        const SizedBox(height: 8),
        Text('درخواست به پرستارهای آنلاین نزدیک ارسال می‌شود',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
