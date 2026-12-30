// پرستار من — تکه ۱۰: خانه نسخه ۲ — وایرفریم U1 با نوار پایین کامل

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_client.dart';
import '../main.dart';
import '../theme.dart';
import 'history_screen.dart';
import 'login_screen.dart';
import 'order_wizard.dart';
import 'track_screen.dart';
import 'waiting_screen.dart';

/// نگهدارنده ApiClient — هنگام ورود ساخته و به تب‌ها پاس داده می‌شود
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api});
  final ApiClient api;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  int _historyReloadTick = 0;

  void _openTab(int index) {
    setState(() {
      _tab = index;
      if (index == 1) _historyReloadTick++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            _HomeTab(
              api: widget.api,
              onOpenNotifications: () => _openTab(2),
              onOrderMutated: () => setState(() => _historyReloadTick++),
            ),
            HistoryScreen(
              key: ValueKey('history_$_historyReloadTick'),
              api: widget.api,
              embedded: true,
            ),
            _NotificationsTab(api: widget.api),
            _ProfileTab(api: widget.api),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _openTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'خانه',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'تاریخچه',
            ),
            NavigationDestination(
              icon: Icon(Icons.notifications_outlined),
              selectedIcon: Icon(Icons.notifications),
              label: 'اعلان',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'پروفایل',
            ),
          ],
        ),
      ),
    );
  }
}

/* ═══════════ تب خانه — U1 ═══════════ */

class _HomeTab extends StatefulWidget {
  const _HomeTab({
    required this.api,
    required this.onOpenNotifications,
    required this.onOrderMutated,
  });
  final ApiClient api;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOrderMutated;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  List _services = [];
  Map<String, dynamic>? _active;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final s = await widget.api.services();
      Map<String, dynamic>? active;
      try {
        final r = await widget.api.activeOrder();
        if (r['has_active'] == true && r['order'] is Map) {
          active = Map<String, dynamic>.from(r['order'] as Map);
        }
      } on ApiException {}
      if (!mounted) return;
      setState(() {
        _services = s;
        _active = active;
      });
    } on ApiException {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        title: const Text('پرستار من', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            onPressed: widget.onOpenNotifications,
            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('سلام 👋', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Text('چه خدمتی نیاز دارید؟', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 0.95,
                    ),
                    itemCount: _services.length,
                    itemBuilder: (_, i) {
                      final s = _services[i] as Map<String, dynamic>;
                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ServiceDetailScreen(
                                  api: widget.api,
                                  service: s,
                                ),
                              ),
                            );
                            widget.onOrderMutated();
                            _load();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text((s['icon'] ?? '💉').toString(), style: const TextStyle(fontSize: 26)),
                                const SizedBox(height: 6),
                                Text(
                                  (s['name'] ?? '').toString(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  if (_active != null) ...[
                    const SizedBox(height: 16),
                    Builder(builder: (context) {
                      final active = _active!;
                      final status = (active['status'] ?? '').toString();
                      final isAwaiting =
                          status == 'awaiting_acceptance' || status == 'pending';
                      final orderId = (active['id'] as num).toInt();
                      final totalNum =
                          (active['total_price'] ?? active['total']) as num?;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF11403A)
                              : AppColors.tealSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF5EEAD4)
                                : AppColors.teal,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'درخواست فعال: ${active['status_label'] ?? 'در جریان'}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.tealDark,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: () async {
                                if (isAwaiting) {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => WaitingScreen(
                                        api: widget.api,
                                        orderId: orderId,
                                        code: (active['code'] ?? '').toString(),
                                        initialTotal: totalNum?.toInt() ?? 0,
                                        isImmediate: active['is_immediate'] == 1 ||
                                            active['is_immediate'] == true,
                                      ),
                                    ),
                                  );
                                } else {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => TrackScreen(
                                        api: widget.api,
                                        orderId: orderId,
                                      ),
                                    ),
                                  );
                                }
                                widget.onOrderMutated();
                                _load();
                              },
                              child: Text(
                                isAwaiting
                                    ? 'ادامه در صفحه انتظار'
                                    : 'مشاهده سفارش',
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
    );
  }
}

/* ═══════════ تب اعلان‌ها ═══════════ */

class _NotificationsTab extends StatefulWidget {
  const _NotificationsTab({required this.api});
  final ApiClient api;
  @override
  State<_NotificationsTab> createState() => _NotificationsTabState();
}

class _NotificationsTabState extends State<_NotificationsTab> {
  List _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final n = await widget.api.notifications();
      if (!mounted) return;
      setState(() {
        _items = n;
        _loading = false;
      });
    } on ApiException {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? Colors.white70 : AppColors.subLight;
    final unreadBorder = isDark ? const Color(0xFF5EEAD4) : AppColors.teal;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        title: const Text('اعلان‌ها', style: TextStyle(fontSize: 15)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Text(
                    'اعلانی ندارید',
                    style: TextStyle(fontSize: 12.5, color: subColor),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _items.length,
                    itemBuilder: (_, i) {
                      final n = _items[i] as Map<String, dynamic>;
                      final unread = n['read_at'] == null;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: unread
                              ? BorderSide(color: unreadBorder, width: 1.5)
                              : BorderSide.none,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (n['title'] ?? '').toString(),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (n['body'] ?? '').toString(),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.8,
                                  color: subColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

/* ═══════════ تب پروفایل — P1 (قابل‌مشاهده و ویرایش محلی + لیست آدرس/بیمار) ═══════════ */

class _ProfileTab extends StatefulWidget {
  const _ProfileTab({required this.api});
  final ApiClient api;

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  static const String _themePrefKey = 'app_theme_mode';

  Map<String, dynamic>? _me;
  List<dynamic> _addresses = [];
  List<dynamic> _patients = [];
  bool _loading = true;
  String _themeLabel = 'خودکار (روشن / شب / خودکار)';

  String _labelForThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'روشن';
      case ThemeMode.dark:
        return 'شب';
      case ThemeMode.system:
        return 'خودکار (روشن / شب / خودکار)';
    }
  }

  Future<void> _syncThemeFromNotifier() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_themePrefKey);
    ThemeMode mode;
    switch (saved) {
      case 'light':
        mode = ThemeMode.light;
        break;
      case 'dark':
        mode = ThemeMode.dark;
        break;
      case 'system':
        mode = ThemeMode.system;
        break;
      default:
        mode = appThemeMode.value;
        break;
    }
    appThemeMode.value = mode;
    if (mounted) {
      setState(() => _themeLabel = _labelForThemeMode(mode));
    }
  }

  @override
  void initState() {
    super.initState();
    _themeLabel = _labelForThemeMode(appThemeMode.value);
    _loadProfileData();
    _syncThemeFromNotifier();
  }

  Future<void> _loadProfileData() async {
    setState(() => _loading = true);
    Map<String, dynamic>? meData;
    List<dynamic> addrData = [];
    List<dynamic> patData = [];

    try {
      meData = await widget.api.me();
    } on ApiException {}

    try {
      addrData = await widget.api.addresses();
    } on ApiException {}

    try {
      patData = await widget.api.patients();
    } on ApiException {}

    if (!mounted) return;
    setState(() {
      _me = meData;
      _addresses = addrData;
      _patients = patData;
      _loading = false;
    });
  }

  void _showSnack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 12.5)),
        backgroundColor: error ? AppColors.danger : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openUserInfoSheet() async {
    final nameCtrl = TextEditingController(
      text: (_me?['full_name'] ?? _me?['name'] ?? '').toString(),
    );
    final mobileCtrl = TextEditingController(
      text: (_me?['mobile'] ?? _me?['phone'] ?? '').toString(),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اطلاعات حساب کاربری',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'نام و نام خانوادگی',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: mobileCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'شماره موبایل',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _me = {
                      ...?_me,
                      'full_name': nameCtrl.text.trim(),
                      'mobile': mobileCtrl.text.trim(),
                    };
                  });
                  Navigator.pop(ctx);
                  _showSnack('اطلاعات در این نشست به‌روزرسانی شد (نیاز به endpoint سرور برای ذخیره دائمی).');
                },
                child: const Text('ذخیره موقت'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddressesSheet() async {
    final titleCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'آدرس‌های من',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (_addresses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('آدرسی ثبت نشده است.', style: TextStyle(fontSize: 12)),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _addresses.length,
                      itemBuilder: (_, i) {
                        final item = _addresses[i] as Map;
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.location_on_outlined),
                          title: Text((item['title'] ?? 'آدرس').toString()),
                          subtitle: Text((item['address'] ?? '').toString()),
                        );
                      },
                    ),
                  ),
                const Divider(),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'عنوان آدرس (مثلاً منزل)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'نشانی کامل',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final title = titleCtrl.text.trim();
                          final addr = addressCtrl.text.trim();
                          if (title.isEmpty || addr.isEmpty) return;
                          setSheetState(() => saving = true);
                          try {
                            await widget.api.addAddress({'title': title, 'address': addr});
                            final updated = await widget.api.addresses();
                            if (mounted) {
                              setState(() => _addresses = updated);
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                            _showSnack('آدرس جدید ثبت شد.');
                          } on ApiException catch (e) {
                            setSheetState(() => saving = false);
                            _showSnack(e.toString(), error: true);
                          }
                        },
                  child: Text(saving ? 'در حال ثبت…' : 'افزودن آدرس'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openPatientsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اطلاعات بیماران خانواده',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (_patients.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('بیماری ثبت نشده است.', style: TextStyle(fontSize: 12.5)),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _patients.length,
                    itemBuilder: (_, i) {
                      final p = _patients[i] as Map;
                      return ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: Text((p['full_name'] ?? p['name'] ?? 'بیمار').toString()),
                        subtitle: Text((p['relation'] ?? p['age'] ?? '').toString()),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openThemeDialog() async {
    final chosen = await showDialog<ThemeMode>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('انتخاب ظاهر برنامه', style: TextStyle(fontSize: 15)),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, ThemeMode.light),
            child: const Text('روشن'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, ThemeMode.dark),
            child: const Text('شب'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, ThemeMode.system),
            child: const Text('خودکار (روشن / شب / خودکار)'),
          ),
        ],
      ),
    );
    if (chosen != null) {
      appThemeMode.value = chosen;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themePrefKey, chosen.name);
      if (mounted) {
        final label = _labelForThemeMode(chosen);
        setState(() => _themeLabel = label);
        _showSnack('حالت نمایش روی «$label» تنظیم شد.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? Colors.white70 : AppColors.subLight;
    final iconTeal = isDark ? const Color(0xFF5EEAD4) : AppColors.teal;
    final fullName = (_me?['full_name'] ?? _me?['name'] ?? 'کاربر پرستار من').toString();
    final mobile = (_me?['mobile'] ?? _me?['phone'] ?? '').toString();

    Widget item(IconData ic, String title, {String? subtitle, VoidCallback? onTap}) => Card(
          child: ListTile(
            leading: Icon(ic, color: iconTeal),
            title: Text(title, style: const TextStyle(fontSize: 13)),
            subtitle: subtitle == null
                ? null
                : Text(subtitle, style: TextStyle(fontSize: 11, color: subColor)),
            trailing: Icon(Icons.chevron_left, size: 18, color: subColor),
            onTap: onTap,
          ),
        );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        title: const Text('پروفایل من', style: TextStyle(fontSize: 15)),
        actions: [
          IconButton(
            onPressed: _loadProfileData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.tealSoft,
                      child: const Icon(Icons.person, color: AppColors.tealDark),
                    ),
                    title: Text(fullName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    subtitle: Text(mobile.isEmpty ? 'برای ویرایش اطلاعات ضربه بزنید' : mobile),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: _openUserInfoSheet,
                  ),
                ),
                const SizedBox(height: 6),
                item(
                  Icons.location_on_outlined,
                  'آدرس‌های من',
                  subtitle: '${_addresses.length} آدرس ثبت‌شده',
                  onTap: _openAddressesSheet,
                ),
                item(
                  Icons.credit_card_outlined,
                  'روش‌های پرداخت',
                  subtitle: 'پرداخت آنلاین و نقدی در محل',
                  onTap: () => _showSnack('پرداخت آنلاین و نقدی در مرحله پرداخت سفارش فعال است.'),
                ),
                item(
                  Icons.family_restroom,
                  'اطلاعات بیماران خانواده',
                  subtitle: '${_patients.length} بیمار ثبت‌شده',
                  onTap: _openPatientsSheet,
                ),
                item(
                  Icons.dark_mode_outlined,
                  'ظاهر برنامه: $_themeLabel',
                  onTap: _openThemeDialog,
                ),
                item(
                  Icons.support_agent,
                  'پشتیبانی و شکایات',
                  onTap: () => _showSnack('پشتیبانی از طریق بخش تاریخچه و گفت‌وگوی سفارش در دسترس است.'),
                ),
                item(
                  Icons.description_outlined,
                  'قوانین و مقررات',
                  onTap: () => _showSnack('لغو سفارش پیش از پذیرش پرستار رایگان است.'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    widget.api.token = null;
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => LoginScreen(api: widget.api)),
                      (_) => false,
                    );
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('خروج از حساب'),
                ),
              ],
            ),
    );
  }
}
