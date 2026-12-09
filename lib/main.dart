import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'license_config.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const emerald = Color(0xFF087F70);
const emeraldDark = Color(0xFF064E49);
const gold = Color(0xFFE0B65B);
const bgLight = Color(0xFFF3F7F6);
const supportPhone = '967783857897';
const turkiPhone = '967730952611';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await appStore.load();
  runApp(const AccountsApp());
}

class AccountsApp extends StatelessWidget {
  const AccountsApp({super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: appStore,
    builder: (_, __) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'حساباتي - ماجد برهوت',
      themeMode: appStore.darkMode ? ThemeMode.dark : ThemeMode.light,
      theme: _theme(false),
      darkTheme: _theme(true),
      home: const Directionality(textDirection: TextDirection.rtl, child: ActivationGate()),
    ),
  );
}

ThemeData _theme(bool dark) {
  final scheme = ColorScheme.fromSeed(
    seedColor: emerald,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? const Color(0xFF56CBBB) : emerald,
    secondary: gold,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'NotoSansArabic',
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? const Color(0xFF101817) : bgLight,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF142421) : emeraldDark,
      foregroundColor: Colors.white,
      centerTitle: true,
      elevation: 0,
      titleTextStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
    ),
    cardTheme: CardTheme(
      color: dark ? const Color(0xFF1B2926) : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: const EdgeInsets.only(bottom: 10),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1B2926) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
    ),
  );
}

class Movement {
  final String id, kind, note, time;
  final double amount;
  Movement({required this.id, required this.kind, required this.note, required this.time, required this.amount});
  Map<String,dynamic> toJson()=>{'id':id,'kind':kind,'note':note,'time':time,'amount':amount};
  factory Movement.fromJson(Map<String,dynamic> j)=>Movement(
    id:j['id'], kind:j['kind'], note:j['note']??'', time:j['time'], amount:(j['amount'] as num).toDouble());
}

class Customer {
  final String id, name, phone, currency;
  final List<Movement> movements;
  Customer({required this.id, required this.name, required this.phone, this.currency='YER', List<Movement>? movements})
    : movements=movements??[];
  double get charged=>movements.where((m)=>m.kind=='charge').fold(0.0,(s,m)=>s+m.amount);
  double get paid=>movements.where((m)=>m.kind=='payment').fold(0.0,(s,m)=>s+m.amount);
  double get balance=>charged-paid;
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'phone':phone,'currency':currency,'movements':movements.map((m)=>m.toJson()).toList()};
  factory Customer.fromJson(Map<String,dynamic> j)=>Customer(
    id:j['id'], name:j['name'], phone:j['phone']??'', currency:j['currency']??'YER',
    movements:(j['movements'] as List? ?? []).map((x)=>Movement.fromJson(Map<String,dynamic>.from(x))).toList());
}

class AppStore extends ChangeNotifier {
  List<Customer> customers=[];
  bool ready=false, darkMode=false;
  String shopName='اسم المحل', ownerName='ماجد برهوت', signature='ماجد برهوت', stamp='ختم المحل', shopPhone='';
  String? logoBase64;
  Future<void> load() async {
    final p=await SharedPreferences.getInstance();
    try {
      customers=(jsonDecode(p.getString('customers_v2')??'[]') as List)
        .map((x)=>Customer.fromJson(Map<String,dynamic>.from(x))).toList();
    } catch (_) { customers=[]; }
    darkMode=p.getBool('dark_mode')??false;
    shopName=p.getString('shop_name')??'اسم المحل';
    ownerName=p.getString('owner_name')??'ماجد برهوت';
    signature=p.getString('signature')??'ماجد برهوت';
    stamp=p.getString('stamp')??'ختم المحل';
    shopPhone=p.getString('shop_phone')??'';
    logoBase64=p.getString('shop_logo');
    ready=true; notifyListeners();
  }
  Future<void> persist() async {
    final p=await SharedPreferences.getInstance();
    await p.setString('customers_v2',jsonEncode(customers.map((c)=>c.toJson()).toList()));
    await p.setBool('dark_mode',darkMode);
    await p.setString('shop_name',shopName);
    await p.setString('owner_name',ownerName);
    await p.setString('signature',signature);
    await p.setString('stamp',stamp);
    await p.setString('shop_phone',shopPhone);
    if(logoBase64!=null) await p.setString('shop_logo',logoBase64!); else await p.remove('shop_logo');
    notifyListeners();
  }
  Future<void> addCustomer(String name,String phone,String currency) async {
    customers.insert(0,Customer(id:DateTime.now().microsecondsSinceEpoch.toString(),name:name.trim(),phone:phone.trim(),currency:currency));
    await persist();
  }
  Future<void> addMovement(Customer c,String kind,double amount,String note) async {
    c.movements.insert(0,Movement(id:DateTime.now().microsecondsSinceEpoch.toString(),kind:kind,amount:amount,note:note.trim(),time:DateTime.now().toIso8601String()));
    await persist();
  }
  Future<void> removeCustomer(Customer c) async { customers.removeWhere((x)=>x.id==c.id); await persist(); }
  Future<void> updateSettings({required String shop,required String owner,required String sig,required String stampText,required String phone}) async {
    shopName=shop.trim().isEmpty?'اسم المحل':shop.trim();
    ownerName=owner.trim().isEmpty?'ماجد برهوت':owner.trim();
    signature=sig.trim(); stamp=stampText.trim(); shopPhone=phone.trim();
    await persist();
  }
}
final appStore=AppStore();

String currencyLabel(String c)=>switch(c){'SAR'=>'ر.س','USD'=>'دولار','YER'=>'ر.ي',_=>c};
String money(double n,[String currency='YER'])=>'${n.toStringAsFixed(2)} ${currencyLabel(currency)}';
String moneyByCurrency(List<Customer> customers,double Function(Customer) value) {
  final currencies=['YER','SAR','USD'];
  final parts=<String>[];
  for(final code in currencies){
    final total=customers.where((c)=>c.currency==code).fold(0.0,(sum,c)=>sum+value(c));
    if(total!=0) parts.add(money(total,code));
  }
  return parts.isEmpty?money(0,'YER'):parts.join('  •  ');
}
String dateTimeText(String iso) {
  final d=DateTime.tryParse(iso)?.toLocal();
  if(d==null)return iso;
  return '${d.year}/${d.month.toString().padLeft(2,'0')}/${d.day.toString().padLeft(2,'0')}  ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
}
Future<void> openExternal(String raw) async {
  final u=Uri.parse(raw);
  final ok=await launchUrl(u,mode:LaunchMode.externalApplication);
  if(!ok) throw Exception('تعذر فتح التطبيق أو الرابط');
}
Future<void> openTelegram(String number,String name) async {
  final deep=Uri(scheme:'tg',host:'resolve',queryParameters:{'phone':number});
  try {
    if(await launchUrl(deep,mode:LaunchMode.externalApplication)) return;
  } catch (_) {}
  await openExternal('https://t.me/share/url?url=&text=${Uri.encodeComponent('التواصل مع $name - دعم تطبيق حساباتي')}');
}


class ActivationGate extends StatefulWidget {
  const ActivationGate({super.key});
  @override State<ActivationGate> createState()=>_ActivationGateState();
}

class _ActivationGateState extends State<ActivationGate> {
  bool loading=true, busy=false, active=false;
  String deviceId='', status='جارٍ التحقق من الترخيص...', requestCode='', plan='';
  bool get configured => !licenseServerUrl.contains('YOUR-LICENSE-SERVER');
  Uri endpoint(String path,[Map<String,String>? q]) => Uri.parse('${licenseServerUrl.replaceAll(RegExp(r'/+$'), '')}$path').replace(queryParameters:q);

  @override void initState(){super.initState();_start();}
  Future<void> _start() async {
    final prefs=await SharedPreferences.getInstance();
    deviceId=prefs.getString('majed_device_id')??'';
    if(deviceId.isEmpty){final r=Random.secure();deviceId=List.generate(24,(_)=>r.nextInt(16).toRadixString(16)).join();await prefs.setString('majed_device_id',deviceId);}
    if(!mounted)return;
    if(!configured){setState(()=>loading=false);return;}
    await _check();
  }
  Future<void> _check() async {
    if(!configured){setState(()=>loading=false);return;}
    setState(()=>loading=true);
    try {
      final res=await http.get(endpoint('/v1/status',{'device':deviceId})).timeout(const Duration(seconds:12));
      final data=jsonDecode(res.body) as Map<String,dynamic>;
      if(res.statusCode!=200) throw Exception(data['error']??'تعذر التحقق');
      if(!mounted)return;
      setState((){active=data['active']==true;plan=(data['plan']??'').toString();status=data['status']=='expired'?'انتهى الاشتراك. يمكنك طلب التجديد.':'هذا الجهاز غير مفعل بعد.';});
    } catch(_){if(mounted)setState(()=>status='تعذر الاتصال بخادم التفعيل. تحقق من الإنترنت ثم أعد المحاولة.');}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> _request() async {
    if(!configured){_notice('يجب إعداد رابط خادم التفعيل أولاً في lib/license_config.dart');return;}
    setState(()=>busy=true);
    try {
      final res=await http.post(endpoint('/v1/request'),headers:{'Content-Type':'application/json'},body:jsonEncode({'deviceId':deviceId,'version':'5'})).timeout(const Duration(seconds:15));
      final data=jsonDecode(res.body) as Map<String,dynamic>;
      if(res.statusCode!=200)throw Exception(data['error']??'تعذر إنشاء الطلب');
      requestCode=(data['requestCode']??'').toString();
      final message='السلام عليكم، أطلب تفعيل تطبيق ماجدحساباتي. رمز الطلب: $requestCode';
      final url='https://wa.me/$licenseSupportWhatsApp?text=${Uri.encodeComponent(message)}';
      await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication);
      if(mounted)setState(()=>status='تم إنشاء طلبك. أرسل رمز الطلب للمطور وانتظر الموافقة.');
    } catch(e){_notice('تعذر إرسال طلب التفعيل: $e');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  void _notice(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
  @override Widget build(BuildContext context){
    if(active)return const MainShell();
    return Scaffold(backgroundColor:const Color(0xFF101817),body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:460),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
      Container(width:104,height:104,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:emeraldDark,borderRadius:BorderRadius.circular(28),border:Border.all(color:gold,width:2)),child:ClipRRect(borderRadius:BorderRadius.circular(20),child:Image.asset('assets/icons/app_icon.png',fit:BoxFit.cover))),
      const SizedBox(height:20),const Text('ماجدحساباتي',style:TextStyle(color:Colors.white,fontSize:27,fontWeight:FontWeight.w900)),
      const SizedBox(height:8),const Text('نظام تفعيل وحماية النسخة',style:TextStyle(color:Color(0xFFB8CBC5))),
      const SizedBox(height:26),Container(width:double.infinity,padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:const Color(0xFF1B2926),borderRadius:BorderRadius.circular(22),border:Border.all(color:gold.withOpacity(.45))),child:Column(children:[
        Icon(active?Icons.verified_rounded:Icons.lock_outline_rounded,color:gold,size:42),const SizedBox(height:12),
        Text(loading?'جارٍ التحقق من التفعيل':status,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700)),
        if(requestCode.isNotEmpty) ...[const SizedBox(height:12),SelectableText(requestCode,style:const TextStyle(color:gold,fontSize:20,fontWeight:FontWeight.w900,letterSpacing:2))],
        const SizedBox(height:18),
        if(!configured) const Text('لم يتم ربط خادم التفعيل بعد. يلزم نشر خادم الترخيص وإضافة رابطه قبل توزيع التطبيق.',textAlign:TextAlign.center,style:TextStyle(color:Colors.orangeAccent)),
        if(configured) ...[
          SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy||loading?null:_request,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.chat),label:const Text('طلب التفعيل عبر واتساب'))),
          const SizedBox(height:8),SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:loading?null:_check,icon:const Icon(Icons.refresh),label:const Text('تحقق من حالة التفعيل'))),
        ],
      ])),const SizedBox(height:18),const Text('التفعيل الشهري والسنوي والمجاني يتم من لوحة تحكم المطور بعد مراجعة الطلب.',textAlign:TextAlign.center,style:TextStyle(color:Color(0xFF9FB4AD),fontSize:12)),
    ]))))));
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override State<MainShell> createState()=>_MainShellState();
}
class _MainShellState extends State<MainShell> {
  int tab=0;
  final search=TextEditingController();
  @override void dispose(){search.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(
      title:Column(children:[
        const Text('حساباتي',style:TextStyle(fontWeight:FontWeight.w900)),
        Text(appStore.shopName,style:const TextStyle(fontSize:11,color:Colors.white70,fontWeight:FontWeight.w400))
      ]),
      leading:Padding(padding:const EdgeInsets.all(10),child:Container(
        decoration:BoxDecoration(color:Colors.white.withOpacity(.12),borderRadius:BorderRadius.circular(12)),
        child:ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.asset('assets/icons/app_icon.png',fit:BoxFit.cover)))),
      actions:[IconButton(tooltip:'الإعدادات',onPressed:()=>setState(()=>tab=3),icon:const Icon(Icons.tune_rounded))],
    ),
    body:IndexedStack(index:tab,children:[
      Dashboard(onCustomers:()=>setState(()=>tab=1),onAdd:_addCustomer),
      CustomersPage(onAdd:_addCustomer),
      const OverviewPage(),
      const SettingsPage(),
    ]),
    bottomNavigationBar:NavigationBar(
      height:72, selectedIndex:tab, onDestinationSelected:(v)=>setState(()=>tab=v),
      backgroundColor:Theme.of(context).cardTheme.color,
      indicatorColor:emerald.withOpacity(.15),
      destinations:const [
        NavigationDestination(icon:Icon(Icons.dashboard_outlined),selectedIcon:Icon(Icons.dashboard),label:'الرئيسية'),
        NavigationDestination(icon:Icon(Icons.groups_outlined),selectedIcon:Icon(Icons.groups),label:'العملاء'),
        NavigationDestination(icon:Icon(Icons.analytics_outlined),selectedIcon:Icon(Icons.analytics),label:'التقارير'),
        NavigationDestination(icon:Icon(Icons.settings_outlined),selectedIcon:Icon(Icons.settings),label:'الإعدادات'),
      ]),
  );

  Future<void> _addCustomer() async {
    final name=TextEditingController(),phone=TextEditingController();
    String currency='YER';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(
      title:const Text('عميل جديد'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'اسم العميل')),
        const SizedBox(height:10),TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'رقم الهاتف (اختياري)')),
        const SizedBox(height:10),
        DropdownButtonFormField<String>(value:currency,decoration:const InputDecoration(labelText:'عملة حساب العميل'),items:const [
          DropdownMenuItem(value:'YER',child:Text('ريال يمني (ر.ي)')),
          DropdownMenuItem(value:'SAR',child:Text('ريال سعودي (ر.س)')),
          DropdownMenuItem(value:'USD',child:Text('دولار أمريكي (USD)')),
        ],onChanged:(v)=>setD(()=>currency=v??'YER')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ العميل'))])));
    if(ok==true && name.text.trim().isNotEmpty) await appStore.addCustomer(name.text,phone.text,currency);
    name.dispose();phone.dispose();
  }
}

class Dashboard extends StatelessWidget {
  final VoidCallback onCustomers,onAdd;
  const Dashboard({super.key,required this.onCustomers,required this.onAdd});
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:appStore,builder:(_,__) {
    final dueText=moneyByCurrency(appStore.customers,(c)=>c.charged);
    final paidText=moneyByCurrency(appStore.customers,(c)=>c.paid);
    final remainText=moneyByCurrency(appStore.customers,(c)=>c.balance);
    return ListView(padding:const EdgeInsets.fromLTRB(16,16,16,22),children:[
      Container(
        padding:const EdgeInsets.all(20),
        decoration:BoxDecoration(
          image:const DecorationImage(image:AssetImage('assets/images/accounts_brand.jpg'),fit:BoxFit.cover,alignment:Alignment(0,-0.18)),
          borderRadius:BorderRadius.circular(25),
          boxShadow:[BoxShadow(color:emerald.withOpacity(.18),blurRadius:22,offset:const Offset(0,10))]),
        child:Container(decoration:BoxDecoration(color:emeraldDark.withOpacity(.82),borderRadius:BorderRadius.circular(18)),padding:const EdgeInsets.all(1),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[const Icon(Icons.auto_awesome,color:gold),const SizedBox(width:7),Text('لوحة ${appStore.shopName}',style:const TextStyle(color:Colors.white70,fontWeight:FontWeight.w600))]),
          const SizedBox(height:18),const Text('إجمالي الرصيد المتبقي',style:TextStyle(color:Colors.white70)),
          const SizedBox(height:5),Text(remainText,style:const TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w900)),
          const SizedBox(height:18),Row(children:[
            _heroValue('إجمالي المستحق',dueText),const SizedBox(width:10),_heroValue('إجمالي المدفوع',paidText)
          ])
        ]))),
      const SizedBox(height:16),
      Row(children:[
        Expanded(child:_metric('العملاء',appStore.customers.length.toString(),Icons.people_alt_rounded,emerald)),
        const SizedBox(width:10),
        Expanded(child:_metric('عليهم مبالغ',appStore.customers.where((c)=>c.balance>0).length.toString(),Icons.trending_up_rounded,Colors.orange)),
        const SizedBox(width:10),
        Expanded(child:_metric('لهم رصيد',appStore.customers.where((c)=>c.balance<0).length.toString(),Icons.savings_rounded,Colors.blue)),
      ]),
      const SizedBox(height:22),
      Row(children:[const Expanded(child:Text('الوصول السريع',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17))),TextButton(onPressed:onCustomers,child:const Text('كل العملاء'))]),
      Row(children:[
        Expanded(child:_actionCard(context,'إضافة عميل',Icons.person_add_alt_1,emerald,onAdd)),
        const SizedBox(width:10),
        Expanded(child:_actionCard(context,'كشف الحساب',Icons.picture_as_pdf_rounded,gold,onCustomers)),
      ]),
      const SizedBox(height:20),
      const Text('أحدث العملاء',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
      const SizedBox(height:9),
      if(appStore.customers.isEmpty) _emptyState('ابدأ بإضافة أول عميل','سجّل العملاء والحركات المالية في مكان واحد')
      else ...appStore.customers.take(5).map((c)=>CustomerTile(customer:c)),
    ]);
  });
  Widget _heroValue(String label,String value)=>Expanded(child:Container(padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:Colors.white.withOpacity(.10),borderRadius:BorderRadius.circular(15)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:Colors.white70,fontSize:11)),const SizedBox(height:5),Text(value,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:13))])));
  Widget _metric(String title,String value,IconData icon,Color color)=>Card(child:Padding(padding:const EdgeInsets.symmetric(vertical:14,horizontal:9),child:Column(children:[Icon(icon,color:color,size:23),const SizedBox(height:7),Text(value,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:19)),Text(title,style:const TextStyle(fontSize:10,color:Colors.grey))])));
  Widget _actionCard(BuildContext context,String title,IconData icon,Color color,VoidCallback action)=>InkWell(onTap:action,borderRadius:BorderRadius.circular(18),child:Card(child:Padding(padding:const EdgeInsets.all(15),child:Row(children:[CircleAvatar(backgroundColor:color.withOpacity(.13),child:Icon(icon,color:color)),const SizedBox(width:10),Expanded(child:Text(title,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:12))),const Icon(Icons.arrow_back_ios_new,size:13)]))));
}

class CustomersPage extends StatefulWidget {
  final VoidCallback onAdd;
  const CustomersPage({super.key,required this.onAdd});
  @override State<CustomersPage> createState()=>_CustomersPageState();
}
class _CustomersPageState extends State<CustomersPage> {
  final search=TextEditingController();
  @override void dispose(){search.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:appStore,builder:(_,__) {
    final list=appStore.customers.where((c)=>c.name.contains(search.text)||c.phone.contains(search.text)).toList();
    return Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(16,14,16,8),child:Row(children:[
        Expanded(child:TextField(controller:search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'ابحث عن عميل أو رقم هاتف'))),
        const SizedBox(width:9),IconButton.filled(onPressed:widget.onAdd,icon:const Icon(Icons.person_add_alt_1),tooltip:'إضافة عميل')
      ])),
      Expanded(child:list.isEmpty?_emptyState('لا توجد نتائج','أضف عميلاً جديداً أو غيّر كلمات البحث'):ListView.builder(
        padding:const EdgeInsets.fromLTRB(14,4,14,16),itemCount:list.length,itemBuilder:(_,i)=>CustomerTile(customer:list[i]))),
    ]);
  });
}

class CustomerTile extends StatelessWidget {
  final Customer customer;
  const CustomerTile({super.key,required this.customer});
  @override Widget build(BuildContext context)=>Card(child:ListTile(
    contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:7),
    leading:CircleAvatar(backgroundColor:emerald.withOpacity(.12),child:Text(customer.name.isEmpty?'؟':customer.name.characters.first,style:const TextStyle(color:emerald,fontWeight:FontWeight.w900))),
    title:Text(customer.name,style:const TextStyle(fontWeight:FontWeight.w800)),
    subtitle:Text(customer.phone.isEmpty?'بدون رقم هاتف':customer.phone,style:const TextStyle(fontSize:12)),
    trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[
      Text(money(customer.balance,customer.currency),style:TextStyle(fontWeight:FontWeight.w900,color:customer.balance>0?Colors.red:emerald,fontSize:12)),
      Text(customer.balance>0?'متبقي عليه':customer.balance<0?'رصيد له':'خالص',style:const TextStyle(fontSize:10,color:Colors.grey))
    ]),
    onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CustomerDetails(customer:customer))),
  ));
}

class CustomerDetails extends StatefulWidget {
  final Customer customer;
  const CustomerDetails({super.key,required this.customer});
  @override State<CustomerDetails> createState()=>_CustomerDetailsState();
}
class _CustomerDetailsState extends State<CustomerDetails> {
  Customer get c=>widget.customer;
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:appStore,builder:(_,__)=>Scaffold(
    appBar:AppBar(title:Text(c.name),actions:[
      IconButton(tooltip:'مشاركة كشف PDF',onPressed:_sharePdf,icon:const Icon(Icons.picture_as_pdf_rounded)),
      PopupMenuButton<String>(onSelected:(v)async{
        if(v=='delete'){
          final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حذف العميل؟'),content:const Text('سيتم حذف العميل وحركاته من هذا الجهاز.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))]));
          if(ok==true&&mounted){await appStore.removeCustomer(c);if(mounted)Navigator.pop(context);}
        }
      },itemBuilder:(_)=>[const PopupMenuItem(value:'delete',child:Text('حذف العميل'))])
    ]),
    floatingActionButton:FloatingActionButton.extended(onPressed:_addMovement,icon:const Icon(Icons.add),label:const Text('تسجيل حركة')),
    body:ListView(padding:const EdgeInsets.all(15),children:[
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[emerald,emeraldDark]),borderRadius:BorderRadius.circular(22)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(c.phone.isEmpty?'لا يوجد رقم هاتف':c.phone,style:const TextStyle(color:Colors.white70)),
        const SizedBox(height:15),Row(children:[
          _detailValue('إجمالي عليه',money(c.charged,c.currency)),_detailValue('المدفوع',money(c.paid,c.currency)),_detailValue('المتبقي',money(c.balance,c.currency))
        ])
      ])),
      const SizedBox(height:18),
      Row(children:[const Expanded(child:Text('كشف الحركات',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17))),Text('${c.movements.length} حركة',style:const TextStyle(color:Colors.grey,fontSize:12))]),
      const SizedBox(height:8),
      if(c.movements.isEmpty)_emptyState('لا توجد حركات مسجلة','استخدم زر تسجيل حركة لإضافة مبلغ أو دفعة')
      else ...c.movements.map((m)=>Card(child:ListTile(
        leading:CircleAvatar(backgroundColor:(m.kind=='payment'?emerald:Colors.deepOrange).withOpacity(.12),child:Icon(m.kind=='payment'?Icons.check_rounded:Icons.add_rounded,color:m.kind=='payment'?emerald:Colors.deepOrange)),
        title:Text(m.kind=='payment'?'دفعة مستلمة':'مبلغ مستحق',style:const TextStyle(fontWeight:FontWeight.bold)),
        subtitle:Text('${m.note.isEmpty?'بدون ملاحظات':m.note}\n${dateTimeText(m.time)}',style:const TextStyle(fontSize:11,height:1.6)),
        isThreeLine:true,
        trailing:Text(money(m.amount,c.currency),style:TextStyle(fontWeight:FontWeight.w900,color:m.kind=='payment'?emerald:Colors.deepOrange,fontSize:12)),
      ))),
      const SizedBox(height:18),
      const Text('إرسال كشف الحساب',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
      const SizedBox(height:8),
      Wrap(spacing:8,runSpacing:8,children:[
        FilledButton.icon(onPressed:_sharePdf,icon:const Icon(Icons.picture_as_pdf),label:const Text('PDF ومشاركة')),
        OutlinedButton.icon(onPressed:_sendSms,icon:const Icon(Icons.sms_outlined),label:const Text('رسالة SMS')),
        OutlinedButton.icon(onPressed:_call,icon:const Icon(Icons.call_outlined),label:const Text('اتصال')),
        OutlinedButton.icon(onPressed:_sharePdf,icon:const Icon(Icons.send_rounded),label:const Text('واتساب / تيليجرام')),
      ]),
      const SizedBox(height:75)
    ]),
  ));
  Widget _detailValue(String label,String value)=>Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:Colors.white70,fontSize:10)),const SizedBox(height:5),Text(value,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:11))]));
  Future<void> _addMovement() async {
    final amount=TextEditingController(),note=TextEditingController();String kind='charge';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(
      title:const Text('تسجيل حركة مالية'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        SegmentedButton<String>(segments:const [ButtonSegment(value:'charge',label:Text('مبلغ عليه')),ButtonSegment(value:'payment',label:Text('دفعة'))],selected:{kind},onSelectionChanged:(s)=>setD(()=>kind=s.first)),
        const SizedBox(height:12),TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'المبلغ')),
        const SizedBox(height:10),TextField(controller:note,decoration:const InputDecoration(labelText:'البيان أو الملاحظات'))
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ'))])));
    final n=double.tryParse(amount.text.trim().replaceAll(',','.'));
    if(ok==true&&n!=null&&n>0)await appStore.addMovement(c,kind,n,note.text);
    else if(ok==true&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أدخل مبلغاً صحيحاً أكبر من صفر')));
    amount.dispose();note.dispose();
  }
  String _statementText()=> 'كشف حساب ${c.name}\nالمستحق: ${money(c.charged,c.currency)}\nالمدفوع: ${money(c.paid,c.currency)}\nالمتبقي: ${money(c.balance,c.currency)}\n${appStore.shopName}';
  Future<void> _sharePdf() async {
    try {
      final pages=<Uint8List>[];
      final rowsPerPage=8;
      final totalPages=(c.movements.length/rowsPerPage).ceil().clamp(1,999999);
      for(var i=0;i<totalPages;i++){
        if(!mounted)return;
        final chunk=c.movements.skip(i*rowsPerPage).take(rowsPerPage).toList();
        final bytes=await Navigator.push<Uint8List>(context,MaterialPageRoute(
          fullscreenDialog:true,builder:(_)=>StatementCapturePage(customer:c,rows:chunk,page:i+1,totalPages:totalPages)));
        if(bytes==null)throw Exception('تعذر تجهيز صفحة كشف الحساب');
        pages.add(bytes);
      }
      final doc=pw.Document();
      for(final bytes in pages){
        doc.addPage(pw.Page(pageFormat:PdfPageFormat.a4,margin:pw.EdgeInsets.zero,build:(_)=>pw.Center(child:pw.Image(pw.MemoryImage(bytes),fit:pw.BoxFit.contain))));
      }
      final data=await doc.save();
      final dir=await getTemporaryDirectory();
      final safe=c.name.replaceAll(RegExp(r'[^A-Za-z0-9\u0600-\u06FF_-]'),'_');
      final stamp=DateTime.now().millisecondsSinceEpoch;
      final file=File('${dir.path}/MajedHasabati_${safe}_$stamp.pdf');
      await file.writeAsBytes(data,flush:true);
      await Share.shareXFiles([XFile(file.path,mimeType:'application/pdf')],text:'كشف حساب ${c.name} - ${appStore.shopName}');
    } catch(e) {
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر إنشاء أو مشاركة الكشف: $e')));
    }
  }
  Future<void> _sendSms() async {
    if(c.phone.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أضف رقم هاتف العميل أولاً')));return;}
    final uri=Uri(scheme:'sms',path:c.phone,queryParameters:{'body':_statementText()});
    await openExternal(uri.toString());
  }
  Future<void> _call() async {
    if(c.phone.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أضف رقم هاتف العميل أولاً')));return;}
    await openExternal('tel:${c.phone}');
  }
}

class StatementCapturePage extends StatefulWidget {
  final Customer customer; final List<Movement> rows; final int page,totalPages;
  const StatementCapturePage({super.key,required this.customer,required this.rows,required this.page,required this.totalPages});
  @override State<StatementCapturePage> createState()=>_StatementCapturePageState();
}
class _StatementCapturePageState extends State<StatementCapturePage> {
  final key=GlobalKey();
  @override void initState(){super.initState();WidgetsBinding.instance.addPostFrameCallback((_)=>_capture());}
  Future<void> _capture() async {
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary=key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image=await boundary.toImage(pixelRatio:2.0);
      final data=await image.toByteData(format:ui.ImageByteFormat.png);
      if(!mounted)return;
      Navigator.pop(context,data!.buffer.asUint8List());
    } catch (_) { if(mounted)Navigator.pop(context,null); }
  }
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:const Color(0xFF101B19),
    body:Center(child:SingleChildScrollView(
      scrollDirection:Axis.horizontal,
      child:SizedBox(width:840,child:SingleChildScrollView(
        scrollDirection:Axis.vertical,
        child:RepaintBoundary(key:key,child:SizedBox(
          width:840,height:1188,
          child:_StatementPage(customer:widget.customer,rows:widget.rows,page:widget.page,totalPages:widget.totalPages)
        ))
      ))
    )),
  );
}

class _StatementPage extends StatelessWidget {
  final Customer customer; final List<Movement> rows; final int page,totalPages;
  const _StatementPage({required this.customer,required this.rows,required this.page,required this.totalPages});
  static const ink=Color(0xFF101B19), panel=Color(0xFF1A2B27), panel2=Color(0xFF203630);
  static const mint=Color(0xFF72D5C2), goldPdf=Color(0xFFE2BD69), white=Color(0xFFF2F7F5), muted=Color(0xFFB6C6C1);
  @override Widget build(BuildContext context) {
    Uint8List? logo;
    final encoded=appStore.logoBase64;
    if(encoded!=null&&encoded.isNotEmpty){try{logo=base64Decode(encoded);}catch(_){}}
    final logoWidget=logo==null
      ?const Icon(Icons.storefront_rounded,color:goldPdf,size:44)
      :Image.memory(logo,fit:BoxFit.contain,gaplessPlayback:true,
        errorBuilder:(_,__,___)=>const Icon(Icons.storefront_rounded,color:goldPdf,size:44));
    return Container(
      color:ink,
      padding:const EdgeInsets.fromLTRB(42,38,42,30),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Container(height:9,decoration:const BoxDecoration(gradient:LinearGradient(colors:[mint,emeraldDark,goldPdf]))),
        const SizedBox(height:26),
        Container(
          padding:const EdgeInsets.all(22),
          decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(22),border:Border.all(color:goldPdf,width:1.4)),
          child:Row(children:[
            Container(width:104,height:104,padding:const EdgeInsets.all(8),
              decoration:BoxDecoration(color:ink,borderRadius:BorderRadius.circular(18),border:Border.all(color:goldPdf,width:1)),
              child:ClipRRect(borderRadius:BorderRadius.circular(12),child:Center(child:logoWidget))),
            const SizedBox(width:20),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(appStore.shopName, maxLines:2,overflow:TextOverflow.ellipsis,
                style:const TextStyle(fontSize:29,fontWeight:FontWeight.w900,color:white)),
              const SizedBox(height:6),
              const Text('كشف حساب عميل',style:TextStyle(fontSize:17,color:mint,fontWeight:FontWeight.bold)),
              const SizedBox(height:7),
              Text('تاريخ الإصدار  ${dateTimeText(DateTime.now().toIso8601String())}',
                style:const TextStyle(fontSize:13,color:muted)),
            ])),
            const SizedBox(width:10),
            Container(padding:const EdgeInsets.symmetric(horizontal:16,vertical:12),
              decoration:BoxDecoration(color:emeraldDark,borderRadius:BorderRadius.circular(13)),
              child:const Text('كشف مالي',style:TextStyle(color:white,fontWeight:FontWeight.w900,fontSize:15)))
          ])
        ),
        const SizedBox(height:22),
        Container(padding:const EdgeInsets.all(20),
          decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(18)),
          child:Row(children:[
            Expanded(child:_info('اسم العميل',customer.name)),
            Container(width:1,height:54,color:Colors.white24),
            const SizedBox(width:18),
            Expanded(child:_info('رقم الهاتف',customer.phone.isEmpty?'غير مسجل':customer.phone)),
          ])),
        const SizedBox(height:16),
        Row(children:[
          _balanceBox('إجمالي المستحق',money(customer.charged,customer.currency),const Color(0xFF452B25),const Color(0xFFFFB39A)),
          const SizedBox(width:12),
          _balanceBox('إجمالي المدفوع',money(customer.paid,customer.currency),const Color(0xFF173D34),mint),
          const SizedBox(width:12),
          _balanceBox('الرصيد المتبقي',money(customer.balance,customer.currency),const Color(0xFF203B55),const Color(0xFFB5D5FF)),
        ]),
        const SizedBox(height:24),
        Row(children:[
          const Expanded(child:Text('سجل الحركات المالية',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900,color:white))),
          Text('عدد العمليات: ${customer.movements.length}',style:const TextStyle(fontSize:12,color:muted))
        ]),
        const SizedBox(height:12),
        Container(
          padding:const EdgeInsets.symmetric(vertical:15,horizontal:14),
          decoration:BoxDecoration(color:emeraldDark,borderRadius:BorderRadius.circular(12),border:Border.all(color:goldPdf,width:.8)),
          child:const Row(children:[
            Expanded(flex:4,child:Text('البيان والتفاصيل',style:TextStyle(color:white,fontWeight:FontWeight.w900,fontSize:14))),
            Expanded(flex:3,child:Text('التاريخ والوقت',style:TextStyle(color:white,fontWeight:FontWeight.w900,fontSize:14))),
            Expanded(flex:2,child:Text('المبلغ',textAlign:TextAlign.end,style:TextStyle(color:white,fontWeight:FontWeight.w900,fontSize:14))),
          ])
        ),
        ...rows.asMap().entries.map((entry){
          final i=entry.key; final m=entry.value;
          return Container(
            padding:const EdgeInsets.symmetric(vertical:14,horizontal:14),
            decoration:BoxDecoration(color:i.isEven?panel:ink,border:const Border(bottom:BorderSide(color:Color(0xFF344A44),width:.8))),
            child:Row(children:[
              Expanded(flex:4,child:Text('${m.kind=='payment'?'دفعة مستلمة':'مبلغ مستحق'}${m.note.isEmpty?'':' • ${m.note}'}',
                style:const TextStyle(fontSize:13,color:white,fontWeight:FontWeight.w600))),
              Expanded(flex:3,child:Text(dateTimeText(m.time),style:const TextStyle(fontSize:12,color:muted))),
              Expanded(flex:2,child:Text(money(m.amount,customer.currency),textAlign:TextAlign.end,
                style:TextStyle(fontSize:13,fontWeight:FontWeight.w900,color:m.kind=='payment'?mint:const Color(0xFFFFB39A)))),
            ])
          );
        }),
        const SizedBox(height:22),
        Container(
          padding:const EdgeInsets.symmetric(horizontal:20,vertical:18),
          decoration:BoxDecoration(color:panel2,borderRadius:BorderRadius.circular(16),border:Border.all(color:goldPdf,width:1)),
          child:Row(children:[
            const Icon(Icons.verified_rounded,color:goldPdf,size:28),
            const SizedBox(width:12),
            const Expanded(child:Text('تم إعداد هذا الكشف آلياً من سجلات المحل',style:TextStyle(color:white,fontSize:14,fontWeight:FontWeight.bold))),
            Text('صفحة $page / $totalPages',style:const TextStyle(color:mint,fontWeight:FontWeight.w900,fontSize:13))
          ])
        ),
        const SizedBox(height:14),
        const Center(child:Text('ماجدحساباتي  •  إدارة الحسابات بوضوح واحترافية',
          style:TextStyle(color:muted,fontSize:11,fontWeight:FontWeight.w600))),
      ])
    );
  }
  Widget _info(String label,String value)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(label,style:const TextStyle(color:muted,fontSize:12)),
    const SizedBox(height:6),
    Text(value,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w900,color:white))
  ]);
  Widget _balanceBox(String title,String value,Color bg,Color fg)=>Expanded(child:Container(
    padding:const EdgeInsets.all(15),
    decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(15),border:Border.all(color:fg.withOpacity(.25))),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(title,style:TextStyle(fontSize:12,color:fg)),
      const SizedBox(height:10),
      Text(value,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:16,fontWeight:FontWeight.w900,color:fg))
    ])
  ));
}

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:appStore,builder:(_,__) {
    final due=moneyByCurrency(appStore.customers,(c)=>c.charged);
    final paid=moneyByCurrency(appStore.customers,(c)=>c.paid);
    final bal=moneyByCurrency(appStore.customers,(c)=>c.balance);
    return ListView(padding:const EdgeInsets.all(16),children:[
      const Text('التقارير المالية',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900)),
      const SizedBox(height:14),
      _reportTile('إجمالي المبالغ المسجلة',due,Icons.account_balance_wallet,emerald),
      _reportTile('إجمالي الدفعات المستلمة',paid,Icons.payments,Colors.teal),
      _reportTile('صافي الأرصدة المتبقية',bal,Icons.balance,Colors.orange),
      _reportTile('عدد العملاء',appStore.customers.length.toString(),Icons.groups,Colors.blue),
      const SizedBox(height:14),
      const Text('ملاحظة',style:TextStyle(fontWeight:FontWeight.bold)),
      const Text('الأرقام محسوبة مباشرة من الحركات المسجلة داخل هذا الجهاز.',style:TextStyle(color:Colors.grey)),
    ]);
  });
  Widget _reportTile(String label,String value,IconData icon,Color color)=>Card(child:ListTile(
    leading:CircleAvatar(backgroundColor:color.withOpacity(.12),child:Icon(icon,color:color)),
    title:Text(label),
    trailing:ConstrainedBox(constraints:const BoxConstraints(maxWidth:165),child:Text(value,textAlign:TextAlign.end,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:11)))
  ));
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override State<SettingsPage> createState()=>_SettingsPageState();
}
class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController shop;
  @override void initState(){super.initState();shop=TextEditingController(text:appStore.shopName);}
  @override void dispose(){shop.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(16),children:[
    const Text('الإعدادات والتخصيص',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900)),
    const SizedBox(height:12),
    Card(child:SwitchListTile(value:appStore.darkMode,onChanged:(v)async{appStore.darkMode=v;await appStore.persist();},secondary:const Icon(Icons.dark_mode_rounded),title:const Text('الوضع الداكن'),subtitle:const Text('تبديل مظهر التطبيق'))),
    const SizedBox(height:12),
    const Text('بيانات المحل التي تظهر في كشف PDF',style:TextStyle(fontWeight:FontWeight.w900)),
    const SizedBox(height:8),
    TextField(controller:shop,decoration:const InputDecoration(labelText:'اسم المحل',prefixIcon:Icon(Icons.storefront))),
    const SizedBox(height:12),
    OutlinedButton.icon(onPressed:_pickLogo,icon:const Icon(Icons.add_photo_alternate_outlined),label:Text(appStore.logoBase64==null?'إضافة شعار المحل':'تغيير شعار المحل')),
    if(appStore.logoBase64!=null) ...[
      const SizedBox(height:8),
      Center(child:Container(width:100,height:100,padding:const EdgeInsets.all(8),
        decoration:BoxDecoration(color:Theme.of(context).cardTheme.color,borderRadius:BorderRadius.circular(18),border:Border.all(color:gold)),
        child:Image.memory(base64Decode(appStore.logoBase64!),fit:BoxFit.contain,
          errorBuilder:(_,__,___)=>const Icon(Icons.broken_image_outlined,size:36)))),
      TextButton.icon(onPressed:()async{appStore.logoBase64=null;await appStore.persist();if(mounted)setState((){});},icon:const Icon(Icons.delete_outline),label:const Text('حذف الشعار'))
    ],
    const SizedBox(height:8),
    FilledButton.icon(onPressed:_save,icon:const Icon(Icons.save_rounded),label:const Text('حفظ الإعدادات')),
    const SizedBox(height:18),
    Container(
      decoration:BoxDecoration(
        borderRadius:BorderRadius.circular(22),
        image:const DecorationImage(image:AssetImage('assets/images/accounts_brand.jpg'),fit:BoxFit.cover,alignment:Alignment.topCenter),
      ),
      child:Container(
        padding:const EdgeInsets.all(18),
        decoration:BoxDecoration(color:emeraldDark.withOpacity(.88),borderRadius:BorderRadius.circular(22)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('المطور وفريق الدعم الفني',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18,color:Colors.white)),
          const SizedBox(height:14),
          _supportPerson('ماجد برهوت',supportPhone),
          const SizedBox(height:12),
          _supportPerson('تركي الشرعبي',turkiPhone),
          const SizedBox(height:8),
          const Text('اضغط على أيقونة التواصل المناسبة',style:TextStyle(color:Colors.white70,fontSize:11))
        ]),
      ),
    ),
    const SizedBox(height:20),
    Center(child:Text('ماجدحساباتي • إصدار 4.0',style:TextStyle(color:Theme.of(context).colorScheme.primary,fontWeight:FontWeight.bold)))
  ]);
  Future<void> _launchSupport(BuildContext context,Future<void> Function() action) async {
    try { await action(); }
    catch (_) {
      if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر فتح وسيلة التواصل. تأكد من تثبيت التطبيق أو الاتصال بالإنترنت.')));
    }
  }
  Widget _supportPerson(String name,String number)=>Row(children:[
    Expanded(child:Text(name,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:15))),
    IconButton(tooltip:'واتساب',onPressed:()=>_launchSupport(context,()=>openExternal('https://wa.me/$number')),icon:const Icon(Icons.chat_rounded,color:Color(0xFF55D88A))),
    IconButton(tooltip:'تيليجرام',onPressed:()=>_launchSupport(context,()=>openTelegram(number,name)),icon:const Icon(Icons.send_rounded,color:Color(0xFF64B5F6))),
    IconButton(tooltip:'اتصال',onPressed:()=>_launchSupport(context,()=>openExternal('tel:+$number')),icon:const Icon(Icons.call_rounded,color:gold)),
  ]);
  Future<void> _pickLogo() async {
    try {
      final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:72,maxWidth:720,maxHeight:720);
      if(x!=null){
        final bytes=await x.readAsBytes();
        if(bytes.isEmpty) throw Exception('ملف الصورة فارغ');
        appStore.logoBase64=base64Encode(bytes);
        await appStore.persist();
        if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حفظ شعار المحل وسيظهر في كشوف PDF الجديدة')));}
      }
    } catch(e) { if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر اختيار الصورة: $e'))); }
  }
  Future<void> _save() async {
    await appStore.updateSettings(shop:shop.text,owner:'',sig:'',stampText:'',phone:'');
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حفظ إعدادات المحل')));
  }
}

Widget _emptyState(String title,String sub)=>Center(child:Padding(padding:const EdgeInsets.all(30),child:Column(mainAxisSize:MainAxisSize.min,children:[
  const Icon(Icons.inbox_rounded,size:48,color:emerald),const SizedBox(height:10),
  Text(title,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
  const SizedBox(height:5),Text(sub,textAlign:TextAlign.center,style:const TextStyle(color:Colors.grey))
])));
