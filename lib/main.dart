import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const RaddadApp());

const _purple = Color(0xFF7157E8);
const _pink = Color(0xFFE45DAA);
const _teal = Color(0xFF20BFA9);

class RaddadApp extends StatefulWidget {
  const RaddadApp({super.key});
  @override State<RaddadApp> createState() => _RaddadAppState();
}

class _RaddadAppState extends State<RaddadApp> {
  static const channel = MethodChannel('app.raddad/control');
  ThemeMode themeMode = ThemeMode.light;
  double brightness = .85;
  bool loaded = false;

  @override void initState() { super.initState(); _loadAppearance(); }
  Future<void> _loadAppearance() async {
    try {
      final data = await channel.invokeMapMethod<String, dynamic>('getConfig') ?? {};
      if (!mounted) return;
      setState(() {
        themeMode = data['darkMode'] == true ? ThemeMode.dark : ThemeMode.light;
        brightness = (data['brightness'] as num?)?.toDouble() ?? .85;
        loaded = true;
      });
      await _applyBrightness(brightness);
    } catch (_) { if (mounted) setState(() => loaded = true); }
  }
  Future<void> _saveAppearance() async {
    try { await channel.invokeMethod('saveAppearance', {'darkMode': themeMode == ThemeMode.dark, 'brightness': brightness}); } catch (_) {}
  }
  Future<void> _applyBrightness(double value) async {
    try { await channel.invokeMethod('setBrightness', {'value': value}); } catch (_) {}
  }
  void _setDark(bool value) {
    setState(() => themeMode = value ? ThemeMode.dark : ThemeMode.light);
    _saveAppearance();
  }
  void _setBrightness(double value) {
    setState(() => brightness = value);
    _applyBrightness(value);
    _saveAppearance();
  }

  @override Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false, title: 'الرد التلقائي ماجدبرهوت', themeMode: themeMode,
    theme: _buildTheme(Brightness.light), darkTheme: _buildTheme(Brightness.dark),
    home: HomePage(dark: themeMode == ThemeMode.dark, brightness: brightness,
      onDarkChanged: _setDark, onBrightnessChanged: _setBrightness),
  );

  ThemeData _buildTheme(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: _purple, brightness: b, primary: _purple, secondary: _pink);
    return ThemeData(useMaterial3: true, brightness: b, colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF10101A) : const Color(0xFFF2F7FB),
      cardTheme: CardThemeData(color: dark ? const Color(0xFF1D1B2A) : Colors.white, elevation: 0, margin: EdgeInsets.zero),
      appBarTheme: AppBarTheme(backgroundColor: dark ? const Color(0xFF10101A) : const Color(0xFFF2F7FB), foregroundColor: dark ? Colors.white : const Color(0xFF211D35), elevation: 0),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: dark ? const Color(0xFF292638) : const Color(0xFFF6F4FC), border: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: const BorderSide(color: _purple, width: 1.4))),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.dark, required this.brightness, required this.onDarkChanged, required this.onBrightnessChanged});
  final bool dark; final double brightness; final ValueChanged<bool> onDarkChanged; final ValueChanged<double> onBrightnessChanged;
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const channel = MethodChannel('app.raddad/control');
  int tab = 0;
  bool enabled = false, sms = true, whatsapp = true, saveUnknown = false, allowOnly = false, busy = true;
  Map<String, bool> permissionStatus = {};
  String mode = 'جاهز', reply = 'مرحباً! وصلتني رسالتك، سأرد عليك في أقرب وقت.', ignored = '', allowed = '';
  List<String> pausedSenders = [];
  final manualPauseController = TextEditingController();
  final replyController = TextEditingController();
  final ignoredController = TextEditingController();
  final allowedController = TextEditingController();
  final templates = <String>[
    'مرحباً! 👋 وصلتني رسالتك، سأرد عليك في أقرب وقت.',
    'أنا مشغول حالياً ⏳، سأتواصل معك لاحقاً.',
    'شكراً لرسالتك 💜، سأعود إليك قريباً.',
    'أهلاً وسهلاً! 🌟 يسعدني تواصلك معي.',
  ];

  @override void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); _load(); }
  @override void didChangeAppLifecycleState(AppLifecycleState state) { if (state == AppLifecycleState.resumed) _load(); }
  @override void dispose() { WidgetsBinding.instance.removeObserver(this); replyController.dispose(); ignoredController.dispose(); allowedController.dispose(); manualPauseController.dispose(); super.dispose(); }
  Future<void> _load() async {
    try {
      final m = await channel.invokeMapMethod<String, dynamic>('getConfig') ?? {};
      final permissions = await channel.invokeMapMethod<String, dynamic>('getPermissionStatus') ?? {};
      if (!mounted) return;
      setState(() {
        enabled = m['enabled'] == true; sms = m['sms'] != false; whatsapp = m['whatsapp'] != false;
        saveUnknown = m['saveUnknown'] == true; allowOnly = m['allowOnly'] == true; mode = (m['mode'] ?? 'جاهز').toString();
        reply = (m['reply'] ?? reply).toString(); ignored = (m['ignored'] ?? '').toString(); allowed = (m['allowed'] ?? '').toString();
        replyController.text = reply; ignoredController.text = ignored; allowedController.text = allowed;
        pausedSenders = (m['pausedSenders'] as List? ?? []).map((e) => e.toString()).toList();
        permissionStatus = permissions.map((k, v) => MapEntry(k, v == true)); busy = false;
      });
    } catch (_) { if (mounted) setState(() => busy = false); }
  }
  Future<void> _save() async {
    try { await channel.invokeMethod('saveConfig', {'enabled':enabled,'sms':sms,'whatsapp':whatsapp,'saveUnknown':saveUnknown,'allowOnly':allowOnly,'mode':mode,'reply':reply,'ignored':ignored,'allowed':allowed}); }
    catch (_) { if (mounted) _notice('تعذر حفظ الإعدادات. أعد المحاولة.'); }
  }
  Future<void> _pauseCustomer() async {
    final sender = manualPauseController.text.trim();
    if (sender.isEmpty) { _notice('أدخل رقم العميل أو اسمه أولاً.'); return; }
    try {
      final result = await channel.invokeListMethod<String>('pauseSender', sender) ?? <String>[];
      if (!mounted) return;
      setState(() { pausedSenders = result; manualPauseController.clear(); });
      _notice('تم تسليم المحادثة لك يدوياً؛ لن يرد التطبيق على هذا العميل.');
    } catch (_) { _notice('تعذر إيقاف الرد لهذا العميل.'); }
  }
  Future<void> _resumeCustomer(String sender) async {
    try {
      final result = await channel.invokeListMethod<String>('resumeSender', sender) ?? <String>[];
      if (!mounted) return;
      setState(() => pausedSenders = result);
      _notice('تمت إعادة الرد التلقائي لهذا العميل.');
    } catch (_) { _notice('تعذر إعادة تفعيل العميل.'); }
  }
  Future<void> _permission(String method) async {
    try { await channel.invokeMethod(method); }
    on PlatformException catch (e) { if (mounted) _notice(e.message ?? 'تعذر تنفيذ الطلب'); }
  }
  Future<void> _toggleMaster() async {
    final next = !enabled;
    setState(() => enabled = next);
    await _save();
    if (next) {
      if (sms) await _permission('requestSmsPermissions');
      if (whatsapp) await _permission('openNotificationSettings');
      if (mounted) _notice('تم تشغيل المفتاح. أكمل منح الأذونات من صفحة الإعدادات؛ لا يستطيع التطبيق منحها نيابةً عنك.');
    } else { _notice('تم إيقاف الرد التلقائي.'); }
  }
  void _notice(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))));
  Color get ink => widget.dark ? Colors.white : const Color(0xFF211D35);
  Color get muted => widget.dark ? Colors.white60 : const Color(0xFF827D91);
  Widget _panel({required Widget child, EdgeInsets padding = const EdgeInsets.all(17)}) => Container(width: double.infinity, padding: padding, decoration: BoxDecoration(color: Theme.of(context).cardTheme.color, borderRadius: BorderRadius.circular(25), border: Border.all(color: widget.dark ? Colors.white.withOpacity(.055) : const Color(0xFFEDE9F7))), child: child);
  Widget _heading(String title, {String? subtitle, Widget? trailing}) => Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: ink)), if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle, style: TextStyle(fontSize: 11, color: muted))]])), if (trailing != null) trailing]);
  Widget _pillIcon(IconData icon, Color color) => Container(width: 43, height: 43, decoration: BoxDecoration(color: color.withOpacity(.13), borderRadius: BorderRadius.circular(15)), child: Icon(icon, color: color, size: 22));
  Widget _channelTile({required String title, required String subtitle, required IconData icon, required Color color, required bool value, required ValueChanged<bool> onChanged}) => SwitchListTile.adaptive(contentPadding: EdgeInsets.zero, secondary: _pillIcon(icon, color), title: Text(title, style: TextStyle(color: ink, fontWeight: FontWeight.w800)), subtitle: Text(subtitle, style: TextStyle(color: muted, fontSize: 11)), value: value, activeColor: _purple, onChanged: (v) { onChanged(v); _save(); });

  @override Widget build(BuildContext context) {
    final pages = [_homeTab(), _repliesTab(), _exceptionsTab(), _settingsTab()];
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: PreferredSize(preferredSize: const Size.fromHeight(82), child: _topBar()),
      body: busy ? _openingScreen() : Stack(children: [
        Positioned.fill(child: Opacity(opacity: widget.dark ? .055 : .075, child: Image.asset('assets/images/brand.png', fit: BoxFit.cover))),
        Positioned.fill(child: Container(color: Theme.of(context).scaffoldBackgroundColor.withOpacity(widget.dark ? .90 : .88))),
        IndexedStack(index: tab, children: pages),
      ]),
      bottomNavigationBar: _bottomBar(),
    ));
  }

  Widget _openingScreen() => Stack(fit: StackFit.expand, children: [
    Image.asset('assets/images/brand.png', fit: BoxFit.cover),
    Container(color: const Color(0xFF00391F).withOpacity(.48)),
    SafeArea(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Spacer(),
      Container(width: 104, height: 104, decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(28), border: Border.all(color: const Color(0xFFFFD54F), width: 2)), child: ClipRRect(borderRadius: BorderRadius.circular(26), child: Image.asset('assets/images/brand.png', fit: BoxFit.cover))),
      const SizedBox(height: 18),
      const Text('الرد التلقائي ماجدبرهوت', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
      const SizedBox(height: 8),
      const Text('رد تلقائي احترافي', style: TextStyle(color: Color(0xFFFFE082), fontSize: 14, fontWeight: FontWeight.w800)),
      const Spacer(),
      const Padding(padding: EdgeInsets.only(bottom: 36), child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: Color(0xFFFFD54F), strokeWidth: 3))),
    ])),
  ]);

  Widget _topBar() => SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 7, 16, 9), child: Container(height: 65, padding: const EdgeInsets.symmetric(horizontal: 17), decoration: BoxDecoration(gradient: const LinearGradient(colors: [_purple, Color(0xFF9876F1), _pink], begin: Alignment.centerRight, end: Alignment.centerLeft), borderRadius: BorderRadius.circular(23), boxShadow: [BoxShadow(color: _purple.withOpacity(.22), blurRadius: 12, offset: const Offset(0, 4))]), child: Row(children: [InkWell(onTap: _toggleMaster, borderRadius: BorderRadius.circular(14), child: Container(width: 41, height: 41, decoration: BoxDecoration(color: Colors.white.withOpacity(.20), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white24)), child: Icon(enabled ? Icons.power_settings_new_rounded : Icons.power_off_rounded, color: Colors.white, size: 26))), const SizedBox(width: 10), const Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('الرد التلقائي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 21, height: 1.05)), Text('ماجدبرهوت  •  AUTO REPLY', style: TextStyle(color: Colors.white70, fontSize: 9, letterSpacing: 1.1, fontWeight: FontWeight.w700))])), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: Colors.white.withOpacity(.17), borderRadius: BorderRadius.circular(20)), child: Row(children: [Icon(enabled ? Icons.bolt : Icons.pause_circle_outline, size: 14, color: Colors.white), const SizedBox(width: 5), Text(enabled ? 'نشط' : 'متوقف', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold))])), const SizedBox(width: 7), IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, color: Colors.white))]))));

  Widget _bottomBar() => SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(14, 5, 14, 10), child: Container(height: 72, decoration: BoxDecoration(color: widget.dark ? const Color(0xFF211E30) : Colors.white, borderRadius: BorderRadius.circular(25), border: Border.all(color: widget.dark ? Colors.white10 : const Color(0xFFECE7F7)), boxShadow: [BoxShadow(color: Colors.black.withOpacity(widget.dark ? .18 : .07), blurRadius: 12, offset: const Offset(0, 3))]), child: Row(children: [ _navItem(0, Icons.space_dashboard_rounded, 'الرئيسية'), _navItem(1, Icons.chat_rounded, 'الردود'), _navItem(2, Icons.shield_rounded, 'الاستثناءات'), _navItem(3, Icons.tune_rounded, 'الإعدادات')]))));
  Widget _navItem(int index, IconData icon, String label) { final selected = tab == index; return Expanded(child: InkWell(borderRadius: BorderRadius.circular(20), onTap: () => setState(() => tab = index), child: AnimatedContainer(duration: const Duration(milliseconds: 220), margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8), decoration: BoxDecoration(gradient: selected ? const LinearGradient(colors: [_purple, Color(0xFF9876F1)]) : null, borderRadius: BorderRadius.circular(18)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: selected ? Colors.white : muted, size: 21), const SizedBox(height: 3), Text(label, style: TextStyle(color: selected ? Colors.white : muted, fontSize: 10, fontWeight: selected ? FontWeight.w900 : FontWeight.w600))])))); }
  Widget _page(List<Widget> children) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 22), children: children);

  Widget _homeTab() => _page([
    Container(padding: const EdgeInsets.all(21), decoration: BoxDecoration(image: const DecorationImage(image: AssetImage('assets/images/brand.png'), fit: BoxFit.cover, opacity: .42), gradient: LinearGradient(colors: [const Color(0xFF063E24).withOpacity(.94), const Color(0xFF087B39).withOpacity(.88), const Color(0xFFB88912).withOpacity(.78)], begin: Alignment.topRight, end: Alignment.bottomLeft), border: Border.all(color: const Color(0xFFFFD54F), width: 1.5), borderRadius: BorderRadius.circular(29), boxShadow: [BoxShadow(color: const Color(0xFF087B39).withOpacity(.24), blurRadius: 20, offset: const Offset(0, 9))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [const Expanded(child: Text('الرد التلقائي\nماجدبرهوت ✨', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 25, height: 1.35))), Container(width: 56, height: 56, decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(19)), child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 31))]), const SizedBox(height: 8), const Text('إدارة ذكية لرسائلك من مكان واحد.', style: TextStyle(color: Colors.white70, fontSize: 12)), const SizedBox(height: 20), Row(children: [Expanded(child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _purple, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), onPressed: _toggleMaster, icon: Icon(enabled ? Icons.pause_rounded : Icons.play_arrow_rounded), label: Text(enabled ? 'إيقاف الرد التلقائي' : 'تفعيل الرد التلقائي', style: const TextStyle(fontWeight: FontWeight.w900)))), const SizedBox(width: 9), Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withOpacity(.17), borderRadius: BorderRadius.circular(16)), child: Icon(enabled ? Icons.check_circle_rounded : Icons.power_settings_new_rounded, color: Colors.white, size: 25))])])),
    const SizedBox(height: 16), Row(children: [Expanded(child: _statCard('قنوات الرد', '${(sms ? 1 : 0) + (whatsapp ? 1 : 0)} / 2', Icons.hub_rounded, _purple)), const SizedBox(width: 10), Expanded(child: _statCard('حالة النظام', enabled ? 'مفعّل' : 'متوقف', Icons.bolt_rounded, enabled ? _teal : _pink))]),
    const SizedBox(height: 17), _panel(child: Column(children: [_heading('قنواتك المتصلة', subtitle: 'تحكم بكل تطبيق بشكل مستقل', trailing: TextButton(onPressed: () => setState(() => tab = 1), child: const Text('إدارة الكل'))), const SizedBox(height: 8), _channelTile(title: 'رسائل SMS', subtitle: 'الرد التلقائي على الرسائل النصية', icon: Icons.sms_rounded, color: _teal, value: sms, onChanged: (v) => setState(() => sms = v)), Divider(color: muted.withOpacity(.15), height: 1), _channelTile(title: 'واتساب', subtitle: 'الرد عبر زر الرد السريع في الإشعار', icon: Icons.chat_rounded, color: const Color(0xFF25B968), value: whatsapp, onChanged: (v) => setState(() => whatsapp = v))])),
    const SizedBox(height: 15), _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('رسالة الرد الحالية', subtitle: 'هذه الرسالة التي سيستخدمها الرد التلقائي'), const SizedBox(height: 12), Container(width: double.infinity, padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: widget.dark ? const Color(0xFF292638) : const Color(0xFFF6F3FF), borderRadius: BorderRadius.circular(18)), child: Text(reply, style: TextStyle(color: ink, height: 1.6))), Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(() => tab = 1), icon: const Icon(Icons.edit_rounded, size: 17), label: const Text('تعديل الرد')))])),
    const SizedBox(height: 14), _tip('💡 نصيحة', 'لعمل واتساب، اسمح لردّاد بالوصول إلى الإشعارات وفعّل الرد السريع من إعدادات النظام.'),
  ]);

  Widget _statCard(String title, String value, IconData icon, Color color) => _panel(padding: const EdgeInsets.all(15), child: Row(children: [_pillIcon(icon, color), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: TextStyle(color: muted, fontSize: 10)), const SizedBox(height: 3), Text(value, style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 17))]))]));
  Widget _tip(String title, String body) => Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: _purple.withOpacity(.10), borderRadius: BorderRadius.circular(19)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.lightbulb_rounded, color: _purple), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: _purple, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(body, style: TextStyle(color: ink, fontSize: 11, height: 1.5))]))]));

  Widget _repliesTab() => _page([
    _pageTitle('إعدادات الردود', 'خصص كل قناة واختر أسلوب الرد المناسب 🎯'),
    _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('حالة الرد التلقائي', subtitle: 'المفتاح الرئيسي لتشغيل النظام'), const SizedBox(height: 10), SwitchListTile.adaptive(contentPadding: EdgeInsets.zero, title: Text(enabled ? 'الرد التلقائي يعمل' : 'الرد التلقائي متوقف', style: TextStyle(color: ink, fontWeight: FontWeight.w900)), subtitle: Text('يمكنك تشغيله أو إيقافه في أي وقت', style: TextStyle(color: muted, fontSize: 11)), value: enabled, activeColor: _teal, onChanged: (_) => _toggleMaster())])),
    const SizedBox(height: 13), _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('قنوات الرد', subtitle: 'كل تطبيق له إعداد مستقل'), const SizedBox(height: 8), _channelTile(title: 'SMS – الرسائل النصية', subtitle: 'استقبال الرسائل والرد عليها تلقائياً', icon: Icons.sms_rounded, color: _teal, value: sms, onChanged: (v) => setState(() => sms = v)), Divider(color: muted.withOpacity(.15)), _channelTile(title: 'WhatsApp – واتساب', subtitle: 'يعتمد على إشعار واتساب وخيار الرد السريع', icon: Icons.chat_bubble_rounded, color: const Color(0xFF25B968), value: whatsapp, onChanged: (v) => setState(() => whatsapp = v))])),
    const SizedBox(height: 13), _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('نمط الرد', subtitle: 'اختر كيف يصيغ ردّاد رسائله'), const SizedBox(height: 12), _modeChoice('جاهز', '💬', 'يرسل النص الذي تكتبه كما هو'), const SizedBox(height: 8), _modeChoice('ذكي', '✨', 'ردود محلية حسب كلمات مفتاحية شائعة'), const SizedBox(height: 13), Text('نص الرد التلقائي', style: TextStyle(color: ink, fontWeight: FontWeight.w800)), const SizedBox(height: 8), TextField(controller: replyController, minLines: 3, maxLines: 5, textDirection: TextDirection.rtl, decoration: const InputDecoration(hintText: 'اكتب رسالتك هنا... ✍️', prefixIcon: Icon(Icons.message_rounded)), onChanged: (v) { reply = v; _save(); }), const SizedBox(height: 8), Align(alignment: Alignment.centerLeft, child: FilledButton.icon(onPressed: () { reply = replyController.text.trim(); _save(); _notice('تم حفظ نص الرد ✅'); }, icon: const Icon(Icons.save_rounded, size: 18), label: const Text('حفظ الرد')))])),
    const SizedBox(height: 13), _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('ردود جاهزة', subtitle: 'اضغط على الرد لاستخدامه مباشرة'), const SizedBox(height: 8), ...templates.map((t) => ListTile(contentPadding: EdgeInsets.zero, leading: _pillIcon(Icons.chat_bubble_outline_rounded, _purple), title: Text(t, style: TextStyle(color: ink, fontSize: 12, height: 1.5)), trailing: IconButton(tooltip: 'استخدام هذا الرد', onPressed: () { setState(() { reply = t; replyController.text = t; }); _save(); _notice('تم اختيار الرد الجاهز'); }, icon: const Icon(Icons.add_circle_rounded, color: _purple))))])),
    const SizedBox(height: 12), _tip('تنبيه مهم', 'وضع «ذكي» الحالي يعتمد على قواعد وكلمات مفتاحية داخل الجهاز، وليس نموذج ذكاء اصطناعي متصل بالإنترنت.'),
  ]);

  Widget _modeChoice(String value, String emoji, String description) => InkWell(onTap: () { setState(() => mode = value); _save(); }, borderRadius: BorderRadius.circular(16), child: Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: mode == value ? _purple.withOpacity(.11) : (widget.dark ? const Color(0xFF292638) : const Color(0xFFF7F5FC)), borderRadius: BorderRadius.circular(16), border: Border.all(color: mode == value ? _purple : Colors.transparent)), child: Row(children: [Text(emoji, style: const TextStyle(fontSize: 22)), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: TextStyle(color: ink, fontWeight: FontWeight.w900)), Text(description, style: TextStyle(color: muted, fontSize: 10))])), Icon(mode == value ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: mode == value ? _purple : muted)])));

  Widget _exceptionsTab() => _page([
    _pageTitle('التحكم بالمستلمين', 'اختر بدقة من يستقبل الرد التلقائي 🔐'),
    _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _heading('تسلّم المحادثة يدوياً', subtitle: 'أوقف الرد التلقائي لعميل محدد عندما تريد الرد بنفسك'),
      const SizedBox(height: 10),
      TextField(controller: manualPauseController, textDirection: TextDirection.ltr, decoration: const InputDecoration(prefixIcon: Icon(Icons.person_off_rounded), hintText: 'رقم العميل أو اسمه', helperText: 'اكتب الاسم كما يظهر في إشعار واتساب أو رقم الهاتف للرسائل النصية.')),
      const SizedBox(height: 8),
      SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _pauseCustomer, icon: const Icon(Icons.pause_circle_filled_rounded), label: const Text('إيقاف الرد لهذا العميل'))),
      if (pausedSenders.isNotEmpty) ...[
        const SizedBox(height: 12), Text('عملاء الرد متوقف لديهم', style: TextStyle(fontWeight: FontWeight.w900, color: ink)),
        const SizedBox(height: 6),
        Wrap(spacing: 7, runSpacing: 7, children: pausedSenders.map((sender) => InputChip(label: Text(sender), avatar: const Icon(Icons.pause_circle_outline, size: 17), onDeleted: () => _resumeCustomer(sender))).toList()),
        Text('اضغط × بجانب العميل لإعادة تفعيل الرد التلقائي له.', style: TextStyle(color: muted, fontSize: 10)),
      ] else
        Text('لا توجد محادثات موقوفة يدوياً حالياً.', style: TextStyle(color: muted, fontSize: 10)),
    ])),
    const SizedBox(height: 13),
    _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('سياسة الرد', subtitle: 'حدد هل يرد على الجميع أم على قائمة تختارها فقط'), const SizedBox(height: 8), SwitchListTile.adaptive(contentPadding: EdgeInsets.zero, value: allowOnly, activeColor: _teal, title: Text('الرد على قائمة السماح فقط', style: TextStyle(color: ink, fontWeight: FontWeight.w900)), subtitle: Text(allowOnly ? 'لن يرد إلا على الأرقام أو الأسماء أدناه' : 'يرد على الجميع باستثناء قائمة المنع أدناه', style: TextStyle(color: muted, fontSize: 11)), onChanged: (v) { setState(() => allowOnly = v); _save(); }), const Divider(), Text('قائمة السماح ✅', style: TextStyle(color: ink, fontWeight: FontWeight.w900)), const SizedBox(height: 6), Text('أضف الأرقام أو أسماء جهات اتصال واتساب المسموح لها بالرد. افصل بينها بفاصلة أو سطر جديد.', style: TextStyle(color: muted, fontSize: 10)), const SizedBox(height: 8), TextField(controller: allowedController, minLines: 2, maxLines: 4, textDirection: TextDirection.ltr, textAlign: TextAlign.left, decoration: const InputDecoration(hintText: '+9677xxxxxxx, اسم جهة الاتصال', prefixIcon: Icon(Icons.verified_user_rounded)), onChanged: (v) { allowed = v; _save(); }), const SizedBox(height: 8), SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () { allowed = allowedController.text; _save(); _notice('تم حفظ قائمة السماح ✅'); }, icon: const Icon(Icons.save_rounded), label: const Text('حفظ قائمة السماح')))])),
    const SizedBox(height: 13),
    _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('قائمة المنع 🚫', subtitle: 'لن يرسل ردّاد أي رد للأرقام أو الأسماء الموجودة هنا'), const SizedBox(height: 12), TextField(controller: ignoredController, minLines: 3, maxLines: 5, textDirection: TextDirection.ltr, textAlign: TextAlign.left, decoration: const InputDecoration(hintText: '+9677xxxxxxx, 77xxxxxxx', helperText: 'افصل بين الأرقام أو الأسماء بفاصلة أو سطر جديد.', prefixIcon: Icon(Icons.block_rounded)), onChanged: (v) { ignored = v; _save(); }), const SizedBox(height: 10), SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () { ignored = ignoredController.text; _save(); _notice('تم حفظ قائمة الاستثناءات 🔒'); }, icon: const Icon(Icons.save_rounded), label: const Text('حفظ الاستثناءات')))])),
    const SizedBox(height: 13), _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_channelTile(title: 'حفظ الأرقام المجهولة', subtitle: 'إضافة رقم SMS غير المسجل إلى جهات الاتصال', icon: Icons.person_add_alt_1_rounded, color: _teal, value: saveUnknown, onChanged: (v) async { setState(() => saveUnknown = v); await _save(); if (v) await _permission('requestContactsPermission'); }), const Divider(), Text('ملاحظات الخصوصية', style: TextStyle(color: ink, fontWeight: FontWeight.w900)), const SizedBox(height: 7), Text('• تتم معالجة قواعد الرد محلياً على الجهاز.\n• لا تضف أرقاماً لا تملك صلاحية التواصل معها.\n• حفظ الأرقام يحتاج إذن جهات الاتصال.\n• في واتساب قد يظهر اسم المرسل بدلاً من رقمه، لذلك لا يمكن ضمان حفظه كرقم هاتف.', style: TextStyle(color: muted, fontSize: 11, height: 1.8))])),
  ]);

  Widget _settingsTab() => _page([
    _pageTitle('الإعدادات', 'خصص تجربة الرد التلقائي ماجدبرهوت ⚙️'),
    _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('المظهر والشاشة', subtitle: 'إعدادات الواجهة والسطوع'), SwitchListTile.adaptive(contentPadding: EdgeInsets.zero, secondary: _pillIcon(widget.dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded, _purple), title: Text('الوضع الداكن', style: TextStyle(color: ink, fontWeight: FontWeight.w800)), subtitle: Text(widget.dark ? 'مريح للعين في الإضاءة المنخفضة' : 'ألوان فاتحة ومشرقة', style: TextStyle(color: muted, fontSize: 11)), value: widget.dark, activeColor: _purple, onChanged: widget.onDarkChanged), const Divider(), Row(children: [Icon(Icons.brightness_6_rounded, color: _purple), const SizedBox(width: 9), Expanded(child: Text('سطوع نافذة التطبيق', style: TextStyle(color: ink, fontWeight: FontWeight.w800))), Text('${(widget.brightness * 100).round()}%', style: const TextStyle(color: _purple, fontWeight: FontWeight.w900))]), Slider(value: widget.brightness.clamp(.25, 1).toDouble(), min: .25, max: 1, divisions: 15, activeColor: _purple, onChanged: widget.onBrightnessChanged), Text('يؤثر هذا الخيار على نافذة ردّاد فقط، ولا يغيّر سطوع الهاتف بالكامل.', style: TextStyle(color: muted, fontSize: 10))])),
    const SizedBox(height: 13), _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_heading('الصلاحيات', subtitle: 'تحقق من حالة كل إذن وفعّله من إعدادات أندرويد'), Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 17), label: const Text('تحديث حالة الصلاحيات'))), const SizedBox(height: 7), _permissionTile(Icons.sms_rounded, 'صلاحية SMS', 'استقبال الرسائل وإرسال الرد', 'requestSmsPermissions', 'تفعيل', statusKey: 'sms'), const Divider(), _permissionTile(Icons.notifications_active_rounded, 'وصول إشعارات واتساب', 'السماح لردّاد بقراءة إشعار واتساب والرد السريع', 'openNotificationSettings', 'فتح الإعدادات', statusKey: 'notificationListener'), const Divider(), _permissionTile(Icons.notifications_rounded, 'إشعارات ردّاد', 'مطلوبة على أندرويد 13 وما بعده', 'requestNotificationPermission', 'تفعيل', statusKey: 'notifications'), const Divider(), _permissionTile(Icons.contacts_rounded, 'جهات الاتصال', 'مطلوبة عند تفعيل حفظ الأرقام المجهولة', 'requestContactsPermission', 'تفعيل', statusKey: 'contacts')])),
    const SizedBox(height: 13), _developerCard(),
    const SizedBox(height: 12), Center(child: Text('الرد التلقائي ماجدبرهوت  •  الإصدار 2.4.0', style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w700))),
  ]);

  Widget _permissionTile(IconData icon, String title, String subtitle, String method, String action, {String? statusKey}) => ListTile(contentPadding: EdgeInsets.zero, leading: _pillIcon(icon, _purple), title: Text(title, style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 13)), subtitle: Text(subtitle, style: TextStyle(color: muted, fontSize: 10)), trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (statusKey != null) Icon(permissionStatus[statusKey] == true ? Icons.check_circle_rounded : Icons.error_outline_rounded, color: permissionStatus[statusKey] == true ? _teal : _pink, size: 18), TextButton(onPressed: () async { await _permission(method); }, child: Text(action))]));
  Widget _developerCard() => Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(image: const DecorationImage(image: AssetImage('assets/images/brand.png'), fit: BoxFit.cover, opacity: .30), gradient: LinearGradient(colors: [const Color(0xFF032F1D).withOpacity(.96), const Color(0xFF075A31).withOpacity(.91), const Color(0xFF8A650B).withOpacity(.86)], begin: Alignment.topRight, end: Alignment.bottomLeft), border: Border.all(color: const Color(0xFFFFD54F), width: 1.2), borderRadius: BorderRadius.circular(25), boxShadow: [BoxShadow(color: const Color(0xFF087B39).withOpacity(.18), blurRadius: 12, offset: const Offset(0, 4))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withOpacity(.15), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.code_rounded, color: Colors.white, size: 27)), const SizedBox(width: 11), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('قائمة المطوّر', style: TextStyle(color: Colors.white70, fontSize: 11)), Text('ماجد برهوت', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900))])), const Icon(Icons.verified_rounded, color: Color(0xFFFFD76A), size: 25)]), const SizedBox(height: 12), const Text('مع فريق الدعم الفني', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)), const SizedBox(height: 4), const Text('للاستفسارات والمساعدة الفنية تواصل معنا عبر واتساب.', style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.5)), const SizedBox(height: 14), SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))), onPressed: () async { try { await channel.invokeMethod('openDeveloperWhatsApp'); } catch (_) { _notice('تعذر فتح واتساب. تأكد من تثبيته.'); } }, icon: const Icon(Icons.chat_rounded), label: const Text('تواصل عبر واتساب  •  967783857897', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12))))]));
  Widget _pageTitle(String title, String subtitle) => Padding(padding: const EdgeInsets.fromLTRB(3, 5, 3, 15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: TextStyle(color: ink, fontSize: 23, fontWeight: FontWeight.w900)), const SizedBox(height: 5), Text(subtitle, style: TextStyle(color: muted, fontSize: 11))]));
}
