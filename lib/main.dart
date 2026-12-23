// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const gold = Color(0xFFD7B56D);
const phone = '967773542908';

void main() => runApp(const GiftsApp());

class GiftsApp extends StatelessWidget {
  const GiftsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'BASHAR GIFTS',
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF101010),
      colorScheme: ColorScheme.fromSeed(seedColor: gold, brightness: Brightness.dark),
      useMaterial3: true,
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: const Color(0xFF202020),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
      ),
    ),
    home: const StorePage(),
  );
}

class Gift {
  String title, price, image;
  Gift(this.title, this.price, this.image);
  Map<String, dynamic> toJson() => {'title': title, 'price': price, 'image': image};
  factory Gift.fromJson(Map<String, dynamic> j) => Gift(j['title'] ?? 'هدية', j['price'] ?? 'حسب الطلب', j['image'] ?? '');
}

class StorePage extends StatefulWidget {
  const StorePage({super.key});
  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  final picker = ImagePicker();
  List<Gift> gifts = [];
  List<Map<String, dynamic>> orders = [];
  bool loading = true;

  @override
  void initState() { super.initState(); loadData(); }

  Future<void> loadData() async {
    final p = await SharedPreferences.getInstance();
    final saved = p.getString('gift_list');
    gifts = saved == null
      ? List.generate(21, (i) => Gift('هدية مميزة ${i + 1}', 'حسب الطلب', 'assets/gifts/gift_${(i + 1).toString().padLeft(2, '0')}.jpg'))
      : (jsonDecode(saved) as List).map((e) => Gift.fromJson(Map<String, dynamic>.from(e))).toList();
    orders = (jsonDecode(p.getString('gift_orders') ?? '[]') as List).map((e) => Map<String, dynamic>.from(e)).toList();
    if (mounted) setState(() => loading = false);
  }

  Future<void> saveData() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('gift_list', jsonEncode(gifts.map((e) => e.toJson()).toList()));
    await p.setString('gift_orders', jsonEncode(orders));
  }

  ImageProvider imageFor(String path) => path.startsWith('assets/') ? AssetImage(path) : FileImage(File(path));

  Future<void> requestGift(Gift gift) async {
    final name = TextEditingController(), mobile = TextEditingController();
    final recipient = TextEditingController(), address = TextEditingController(), notes = TextEditingController();
    final form = GlobalKey<FormState>();
    XFile? clientImage;
    final accepted = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, backgroundColor: const Color(0xFF191919),
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => Padding(
        padding: EdgeInsets.fromLTRB(18, 20, 18, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: SingleChildScrollView(child: Form(key: form, child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('اطلب هديتك', textAlign: TextAlign.center, style: TextStyle(color: gold, fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8), Text(gift.title, textAlign: TextAlign.center),
            const SizedBox(height: 15),
            field(name, 'اسم العميل', form), field(mobile, 'رقم هاتف العميل', form),
            field(recipient, 'اسم المستلم', form), field(address, 'عنوان التوصيل', form),
            field(notes, 'ملاحظات / عبارة الإهداء', null, lines: 2),
            OutlinedButton.icon(
              onPressed: () async { final x = await picker.pickImage(source: ImageSource.gallery, imageQuality: 82); if (x != null) refresh(() => clientImage = x); },
              icon: const Icon(Icons.add_photo_alternate), label: Text(clientImage == null ? 'إرفاق صورة من جهازك (اختياري)' : 'تم اختيار صورة'),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black, padding: const EdgeInsets.all(15)),
              onPressed: () { if (form.currentState!.validate()) Navigator.pop(ctx, true); },
              child: const Text('تأكيد الطلب وإرسال الصور'),
            ),
          ],
        ))),
      )),
    );
    if (!mounted || accepted != true) return;
    final id = 'BG${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
    final message = 'طلب جديد - BASHAR GIFTS\\nرقم الطلب: $id\\nالهدية: ${gift.title}\\nالسعر: ${gift.price}\\nاسم العميل: ${name.text}\\nهاتف العميل: ${mobile.text}\\nالمستلم: ${recipient.text}\\nالعنوان: ${address.text}\\nملاحظات: ${notes.text}\\nرقم واتساب المتجر: +$phone';
    orders.insert(0, {'id': id, 'gift': gift.title, 'name': name.text, 'phone': mobile.text, 'recipient': recipient.text, 'address': address.text, 'notes': notes.text, 'status': 'جديد'});
    await saveData();
    if (!mounted) return;
    final files = <XFile>[];
    if (clientImage != null) files.add(clientImage!);
    if (gift.image.startsWith('assets/')) {
      final data = await DefaultAssetBundle.of(context).load(gift.image);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$id.jpg');
      await file.writeAsBytes(data.buffer.asUint8List());
      files.add(XFile(file.path));
    } else {
      files.add(XFile(gift.image));
    }
    await Share.shareXFiles(files, text: message, subject: 'طلب هدية $id');
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ الطلب $id. اختر WhatsApp من قائمة المشاركة لإرساله.')));
  }

  Widget field(TextEditingController c, String label, GlobalKey<FormState>? form, {int lines = 1}) =>
    Padding(padding: const EdgeInsets.only(bottom: 10), child: TextFormField(
      controller: c, maxLines: lines, textDirection: TextDirection.rtl,
      validator: form == null ? null : (v) => v == null || v.trim().isEmpty ? 'يرجى تعبئة $label' : null,
      decoration: InputDecoration(labelText: label),
    ));

  Future<void> openAdmin() async {
    final code = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('دخول صاحب المتجر'), backgroundColor: const Color(0xFF222222),
      content: TextField(controller: code, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رمز الإدارة')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, code.text == '773331'), child: const Text('دخول')),
      ],
    ));
    if (ok == true && mounted) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => AdminPage(gifts: gifts, orders: orders, save: saveData, imageFor: imageFor)));
      if (mounted) setState(() {});
    } else if (code.text.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('رمز الإدارة غير صحيح')));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(
      centerTitle: true,
      title: const Text('BASHAR GIFTS', style: TextStyle(color: gold, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
      actions: [IconButton(onPressed: openAdmin, icon: const Icon(Icons.admin_panel_settings_outlined, color: gold), tooltip: 'لوحة الإدارة')],
    ),
    body: loading ? const Center(child: CircularProgressIndicator(color: gold)) : CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(15), child: Container(
        height: 166, decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFF493719), Color(0xFF17130D)]),
          border: Border.all(color: gold.withValues(alpha: .5)),
        ),
        child: Stack(children: [
          const Positioned(left: 15, top: 25, child: Icon(Icons.card_giftcard, size: 105, color: Color(0x55D7B56D))),
          const Padding(padding: EdgeInsets.all(20), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('كل هدية.. حكاية جميلة', style: TextStyle(color: gold, fontSize: 23, fontWeight: FontWeight.bold)),
              SizedBox(height: 9), Text('اختر تصميمك ودع التفاصيل علينا', style: TextStyle(color: Colors.white70)),
              SizedBox(height: 10), Text('ورود • شوكولاتة • عطور • تنسيقات', style: TextStyle(color: Colors.white)),
            ],
          )),
        ]),
      ))),
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5), child: Row(
        children: [const Expanded(child: Text('معرض الهدايا', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold))), Text('${gifts.length} تصميم', style: const TextStyle(color: gold))],
      ))),
      if (gifts.isEmpty) const SliverFillRemaining(child: Center(child: Text('لا توجد صور. أضف صورًا من لوحة الإدارة.')))
      else SliverPadding(padding: const EdgeInsets.all(12), sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: .68),
        delegate: SliverChildBuilderDelegate((ctx, i) {
          final g = gifts[i];
          return Container(
            decoration: BoxDecoration(color: const Color(0xFF202020), borderRadius: BorderRadius.circular(17), border: Border.all(color: gold.withValues(alpha: .25))),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: Image(image: imageFor(g.image), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 45))),
              Padding(padding: const EdgeInsets.fromLTRB(9, 8, 9, 2), child: Text(g.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold))),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 9), child: Text(g.price, style: const TextStyle(color: gold, fontSize: 12))),
              Padding(padding: const EdgeInsets.all(8), child: FilledButton(
                onPressed: () => requestGift(g), style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black, minimumSize: const Size(0, 38)),
                child: const Text('اطلب الآن'),
              )),
            ]),
          );
        }, childCount: gifts.length),
      )),
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(15, 8, 15, 25), child: Column(children: [
        const Divider(color: Color(0xFF554323)),
        const Text('للطلب والاستفسار', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5), const Text('واتساب المتجر: +967773542908', textDirection: TextDirection.ltr),
        const SizedBox(height: 12), const Text('BASHAR GIFTS', style: TextStyle(color: Colors.white38, fontSize: 11)),
      ]))),
    ]),
  ));
}

class AdminPage extends StatefulWidget {
  final List<Gift> gifts;
  final List<Map<String, dynamic>> orders;
  final Future<void> Function() save;
  final ImageProvider Function(String) imageFor;
  const AdminPage({super.key, required this.gifts, required this.orders, required this.save, required this.imageFor});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final picker = ImagePicker();

  Future<void> addGift() async {
    final title = TextEditingController(), price = TextEditingController();
    final form = GlobalKey<FormState>();
    XFile? photo;
    final added = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('إضافة صورة هدية'), backgroundColor: const Color(0xFF222222),
      content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: title, decoration: const InputDecoration(labelText: 'اسم الهدية'), validator: (v) => v == null || v.trim().isEmpty ? 'أدخل الاسم' : null),
        TextField(controller: price, decoration: const InputDecoration(labelText: 'السعر (اختياري)')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: () async {
          final x = await picker.pickImage(source: ImageSource.gallery, imageQuality: 82);
          if (x != null) refresh(() => photo = x);
        }, icon: const Icon(Icons.image), label: Text(photo == null ? 'اختيار صورة من الجهاز' : 'تم اختيار الصورة')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () { if (form.currentState!.validate() && photo != null) Navigator.pop(ctx, true); }, child: const Text('إضافة')),
      ],
    )));
    if (added != true || photo == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final ext = photo!.name.contains('.') ? photo!.name.split('.').last : 'jpg';
    final path = '${dir.path}/gift_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await File(photo!.path).copy(path);
    widget.gifts.insert(0, Gift(title.text.trim(), price.text.trim().isEmpty ? 'حسب الطلب' : price.text.trim(), path));
    await widget.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('لوحة تحكم المتجر', style: TextStyle(color: gold))),
    body: DefaultTabController(length: 2, child: Column(children: [
      const TabBar(tabs: [Tab(icon: Icon(Icons.photo_library), text: 'المعرض'), Tab(icon: Icon(Icons.receipt_long), text: 'الطلبات')]),
      Expanded(child: TabBarView(children: [
        Column(children: [
          Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: addGift, icon: const Icon(Icons.add_a_photo), label: const Text('إضافة صورة جديدة'),
            style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black),
          ))),
          Expanded(child: widget.gifts.isEmpty ? const Center(child: Text('المعرض فارغ')) : GridView.builder(
            padding: const EdgeInsets.all(10), itemCount: widget.gifts.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: .78),
            itemBuilder: (ctx, i) {
              final g = widget.gifts[i];
              return Card(color: const Color(0xFF202020), clipBehavior: Clip.antiAlias, child: Column(children: [
                Expanded(child: Image(image: widget.imageFor(g.image), width: double.infinity, fit: BoxFit.cover)),
                ListTile(dense: true, title: Text(g.title, maxLines: 1), subtitle: Text(g.price, maxLines: 1),
                  trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () async {
                    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
                      title: const Text('حذف الصورة؟'),
                      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف'))],
                    ));
                    if (yes == true) {
                      final path = g.image; widget.gifts.removeAt(i);
                      if (!path.startsWith('assets/')) { final f = File(path); if (await f.exists()) await f.delete(); }
                      await widget.save(); if (mounted) setState(() {});
                    }
                  }),
                ),
              ]));
            },
          )),
        ]),
        widget.orders.isEmpty ? const Center(child: Text('لا توجد طلبات محفوظة على هذا الجهاز')) : ListView.builder(
          itemCount: widget.orders.length,
          itemBuilder: (ctx, i) {
            final o = widget.orders[i];
            final status = ['جديد', 'قيد التجهيز', 'تم التوصيل', 'ملغي'].contains(o['status']) ? o['status'] : 'جديد';
            return Card(color: const Color(0xFF202020), margin: const EdgeInsets.all(9), child: Padding(
              padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text('طلب ${o['id']}', style: const TextStyle(color: gold, fontWeight: FontWeight.bold))), Text(status)]),
                const SizedBox(height: 6), Text('الهدية: ${o['gift']}'), Text('العميل: ${o['name']} • ${o['phone']}'),
                Text('المستلم: ${o['recipient']}'), Text('العنوان: ${o['address']}'),
                if ((o['notes'] ?? '').toString().isNotEmpty) Text('ملاحظات: ${o['notes']}'),
                DropdownButton<String>(
                  value: status, isExpanded: true,
                  items: ['جديد', 'قيد التجهيز', 'تم التوصيل', 'ملغي'].map((s) => DropdownMenuItem(value: s, child: Text('الحالة: $s'))).toList(),
                  onChanged: (v) async { if (v != null) { o['status'] = v; await widget.save(); if (mounted) setState(() {}); } },
                ),
              ]),
            ));
          },
        ),
      ])),
    ])),
  ));
}
