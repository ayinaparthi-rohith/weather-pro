import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'weather.dart';
import 'visuals.dart';

void main() => runApp(const WeatherApp());

class WeatherApp extends StatelessWidget {
  const WeatherApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title:'Weather Pro',debugShowCheckedModeBanner:false,
    theme:ThemeData(useMaterial3:true,brightness:Brightness.dark,
      scaffoldBackgroundColor:const Color(0xFF080F1D),
      colorScheme:ColorScheme.fromSeed(seedColor:cyan,brightness:Brightness.dark,surface:panel),
      appBarTheme:const AppBarTheme(backgroundColor:Color(0xFF080F1D),surfaceTintColor:Colors.transparent),
      inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:const Color(0xFF0B1627),hintStyle:const TextStyle(color:muted),border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:const BorderSide(color:line)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:const BorderSide(color:line)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:const BorderSide(color:cyan))),
    ),home:const WeatherScreen());
}

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});
  @override State<WeatherScreen> createState()=>_WeatherScreenState();
}
class _WeatherScreenState extends State<WeatherScreen> with WidgetsBindingObserver {
  final client=http.Client();
  late final service=WeatherService(client);
  SharedPreferences? prefs;
  Place place=Place.home;
  List<Place> favorites=[];
  Weather? weather;
  bool busy=true, fahrenheit=false, offline=false, active=true, ready=false;
  String? error;
  Timer? refreshTimer;
  int requestId=0;
  int tab=0;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);_initialize();}
  Future<void> _initialize() async {
    try{
      final p=await SharedPreferences.getInstance();if(!mounted)return;prefs=p;
      final selected=p.getString('last_place');
      if(selected!=null){place=Place.fromJson(Map<String,dynamic>.from(jsonDecode(selected) as Map));}
      fahrenheit=p.getBool('fahrenheit')??false;
      favorites=(p.getStringList('favorites')??[]).map((s)=>Place.fromJson(Map<String,dynamic>.from(jsonDecode(s) as Map))).toList();
    }catch(_){/* Storage unavailable: app still works online. */}
    if(!mounted)return;
    setState(()=>ready=true);
    refreshTimer=Timer.periodic(const Duration(minutes:15),(_){if(active&&!busy&&mounted)load(place);});
    await load(place);
  }
  Future<void> persist(Future<bool> Function(SharedPreferences) write) async {try{final p=prefs;if(p!=null)await write(p);}catch(_){}}
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    active=state==AppLifecycleState.resumed;
    if(active&&ready&&!busy&&(weather==null||DateTime.now().difference(weather!.fetched).inMinutes>=15))load(place);
  }
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);refreshTimer?.cancel();client.close();super.dispose();}
  Future<void> load(Place selected) async {
    if(!mounted)return;
    final id=++requestId;
    final changed=weather?.place.id!=selected.id;
    Weather? cached;
    if(changed){try{final s=prefs?.getString('weather_cache_${selected.id}');if(s!=null){final w=Weather.fromJson(Map<String,dynamic>.from(jsonDecode(s) as Map));if(w.place.id==selected.id)cached=w;}}catch(_){}}
    setState((){place=selected;busy=true;error=null;if(changed){weather=cached;offline=cached!=null;}});
    unawaited(persist((p)=>p.setString('last_place',jsonEncode(selected.toJson()))));
    try{
      final w=await service.fetch(selected);if(!mounted||id!=requestId)return;
      setState((){weather=w;busy=false;offline=false;});
      await persist((p)=>p.setString('weather_cache_${selected.id}',jsonEncode(w.toJson())));
    }catch(_){if(!mounted||id!=requestId)return;setState((){busy=false;offline=weather!=null;error=offline?'Could not refresh. Showing saved weather.':'Weather unavailable. Check your connection and retry.';});}
  }
  void choose(Place p){setState(()=>tab=0);load(p);}
  bool get saved=>favorites.any((p)=>p.id==place.id);
  void toggleFavorite(){setState((){if(saved){favorites.removeWhere((p)=>p.id==place.id);}else{favorites.add(place);}});unawaited(persist((p)=>p.setStringList('favorites',favorites.map((p)=>jsonEncode(p.toJson())).toList())));}
  void toggleUnits(){setState(()=>fahrenheit=!fahrenheit);unawaited(persist((p)=>p.setBool('fahrenheit',fahrenheit)));}
  Future<void> openSearch() async {
    final selected=await showDialog<Place>(context:context,builder:(_)=>SearchDialog(service:service,favorites:favorites));
    if(mounted&&selected!=null)choose(selected);
  }
  String temp(double? v,{bool unit=false})=>temperature(v,fahrenheit,unit:unit);
  String measurement(double? v,String unit,[int digits=0])=>v==null?'—':'${formatNum(v,digits)} $unit';
  String get updateLabel {
    if(weather==null)return busy?'Connecting to weather service':'No weather data';
    final t=weather!.fetched.toLocal();
    final stamp='${t.day}/${t.month} ${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';
    return '${offline?'Saved data':'Fetched'} · $stamp (device time)';
  }
  @override Widget build(BuildContext context){
    final w=weather;
    return Scaffold(
      appBar:AppBar(title:Row(mainAxisSize:MainAxisSize.min,children:[Container(width:35,height:35,decoration:BoxDecoration(color:cyan.withOpacity(.13),borderRadius:BorderRadius.circular(11)),child:const Icon(Icons.wb_twilight_rounded,color:cyan)),const SizedBox(width:10),const Flexible(child:Text('Weather Pro',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,letterSpacing:-.5)))]),actions:[TextButton(onPressed:toggleUnits,child:Text(fahrenheit?'°F':'°C',style:const TextStyle(color:cyan,fontWeight:FontWeight.bold,fontSize:17))),IconButton(tooltip:'Refresh weather',onPressed:busy||!ready?null:()=>load(place),icon:const Icon(Icons.refresh_rounded)),const SizedBox(width:8)]),
      body:SafeArea(top:false,child:RefreshIndicator(onRefresh:()=>ready?load(place):Future<void>.value(),child:SingleChildScrollView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.fromLTRB(16,10,16,28),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1120),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        InkWell(borderRadius:BorderRadius.circular(16),onTap:ready?openSearch:null,child:Container(padding:const EdgeInsets.symmetric(horizontal:16,vertical:15),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(16),border:Border.all(color:line)),child:const Row(children:[Icon(Icons.search_rounded,color:cyan),SizedBox(width:12),Expanded(child:Text('Search any city or town',style:TextStyle(color:muted,fontSize:15))),Icon(Icons.arrow_forward_rounded,color:muted,size:19)]))),
        const SizedBox(height:21),
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(place.name,style:const TextStyle(fontSize:30,fontWeight:FontWeight.w800,letterSpacing:-1)),Text(place.detail,style:const TextStyle(color:muted,fontSize:14)),const SizedBox(height:5),Text(updateLabel,style:TextStyle(color:offline?const Color(0xFFFFCF80):muted,fontSize:11))])),IconButton(tooltip:saved?'Remove saved city':'Save city',onPressed:ready?toggleFavorite:null,icon:Icon(saved?Icons.bookmark_rounded:Icons.bookmark_border_rounded,color:cyan))]),
        const SizedBox(height:14),
        if(favorites.isNotEmpty)Padding(padding:const EdgeInsets.only(bottom:14),child:Wrap(spacing:8,runSpacing:8,children:favorites.map((p)=>ChoiceChip(label:Text(p.name),selected:p.id==place.id,onSelected:(_)=>choose(p))).toList())),
        if(busy)const Padding(padding:EdgeInsets.only(bottom:12),child:LinearProgressIndicator(minHeight:2,color:cyan,backgroundColor:line)),
        if(error!=null)Padding(padding:const EdgeInsets.only(bottom:14),child:CardBox(child:Row(children:[const Icon(Icons.info_outline,color:Color(0xFFFFCF80)),const SizedBox(width:10),Expanded(child:Text(error!,style:const TextStyle(color:muted))),TextButton(onPressed:busy?null:()=>load(place),child:const Text('Retry'))]))),
        if(w==null) ...[emptyState(),const SizedBox(height:12),const Text('Popular cities',style:TextStyle(color:muted,fontWeight:FontWeight.bold)),const SizedBox(height:8),Wrap(spacing:8,runSpacing:8,children:Place.suggestions.map((p)=>ActionChip(label:Text(p.name),onPressed:ready?()=>choose(p):null)).toList())]
        else ...[
          SegmentedButton<int>(segments:const [ButtonSegment(value:0,label:Text('Today')),ButtonSegment(value:1,label:Text('7 days')),ButtonSegment(value:2,label:Text('History'))],selected:{tab},showSelectedIcon:false,onSelectionChanged:(s)=>setState(()=>tab=s.first)),
          const SizedBox(height:15),
          if(tab==0)todayView(w) else if(tab==1)forecastView(w,false) else forecastView(w,true),
        ],
        const SizedBox(height:22),const Center(child:Text('Weather data by Open-Meteo · Model-based estimates',textAlign:TextAlign.center,style:TextStyle(color:muted,fontSize:11))),
      ])))))));
  }
  Widget emptyState()=>CardBox(child:Column(children:[const SizedBox(height:12),SizedBox(height:112,width:200,child:Stack(alignment:Alignment.center,children:[const Positioned.fill(child:SkyScene(code:2,night:true)),const WeatherGlyph(2,size:76)])),Text(busy?'Getting your forecast':'Explore the weather',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:23)),const SizedBox(height:8),const Text('Search a city for current conditions, hourly updates and the next seven days.',textAlign:TextAlign.center,style:TextStyle(color:muted)),const SizedBox(height:12)]));
  Widget todayView(Weather w)=>LayoutBuilder(builder:(context,c){
    final first=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[hero(w),const SizedBox(height:14),hourlyCard(w),const SizedBox(height:14),advice(w)]);
    final second=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[metrics(w),const SizedBox(height:14),sunCard(w),const SizedBox(height:14),dailyCard(w,w.futureDays.take(3).toList(),false,preview:true)]);
    return c.maxWidth>=830?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:6,child:first),const SizedBox(width:16),Expanded(flex:5,child:second)]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[first,const SizedBox(height:14),second]);
  });
  Widget hero(Weather w){
    final d=w.daily,i=w.todayIndex;
    final bg=w.night?const Color(0xFF182947):isRain(w.code)?const Color(0xFF19354E):const Color(0xFF17405A);
    return ClipRRect(borderRadius:BorderRadius.circular(24),child:Stack(children:[Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[bg,const Color(0xFF101E32)])))),Positioned.fill(child:SkyScene(code:w.code,night:w.night)),Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[const Expanded(child:Text('CURRENT WEATHER',style:TextStyle(color:muted,letterSpacing:1.4,fontSize:12,fontWeight:FontWeight.w700))),Text('${clock(w.currentTime)} ${w.zone}',style:const TextStyle(color:muted,fontSize:11))]),const SizedBox(height:16),Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text(temp(w.value('temperature_2m'),unit:true),style:const TextStyle(fontSize:64,fontWeight:FontWeight.w700,height:1,letterSpacing:-3))),const SizedBox(height:7),Text(condition(w.code),style:const TextStyle(fontWeight:FontWeight.w600,fontSize:21)),const SizedBox(height:4),Text('Feels like ${temp(w.value('apparent_temperature'),unit:true)}',style:const TextStyle(color:muted))])),TweenAnimationBuilder<double>(tween:Tween(begin:0,end:1),duration:MediaQuery.of(context).disableAnimations?Duration.zero:const Duration(milliseconds:500),builder:(context,v,child)=>Opacity(opacity:v,child:Transform.scale(scale:.85+.15*v,child:child)),child:WeatherGlyph(w.code,night:w.night,size:86))]),const SizedBox(height:24),const Divider(color:line),const SizedBox(height:7),Wrap(spacing:20,runSpacing:10,children:[Text('↑ ${temp(w.at(d,'temperature_2m_max',i))}  ↓ ${temp(w.at(d,'temperature_2m_min',i))}',style:const TextStyle(fontWeight:FontWeight.w700)),Text('Rain chance ${measurement(w.at(d,'precipitation_probability_max',i),'%')}',style:const TextStyle(color:muted))])]))]));
  }
  Widget hourlyCard(Weather w){
    final h=w.hourly,indices=w.nextHours,times=w.times(h);
    return CardBox(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const SectionHeading('Next 24 hours',Icons.schedule_rounded),const SizedBox(height:14),if(indices.isEmpty)const Text('Hourly data unavailable',style:TextStyle(color:muted))else ...[TempChart(indices.map((i)=>w.at(h,'temperature_2m',i)).toList(),key:ValueKey('${w.place.id}-${w.currentTime}')),const SizedBox(height:9),SizedBox(height:111,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:indices.length,separatorBuilder:(_,__)=>const SizedBox(width:5),itemBuilder:(context,j){final i=indices[j];return SizedBox(width:64,child:Column(children:[Text(clock(times[i]),style:const TextStyle(color:muted,fontSize:12)),const SizedBox(height:8),WeatherGlyph(w.at(h,'weather_code',i)?.toInt(),night:w.at(h,'is_day',i)==0,size:29),const SizedBox(height:7),Text(temp(w.at(h,'temperature_2m',i)),style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),const SizedBox(height:4),Text(measurement(w.at(h,'precipitation_probability',i),'%'),style:const TextStyle(color:cyan,fontSize:11))]));})),const Text('Swipe for more · City-local time · Rain chance in %',style:TextStyle(color:muted,fontSize:11))]]));
  }
  Widget metrics(Weather w){
    final h=w.hourly,i=w.currentHour;
    final vis=w.at(h,'visibility',i);final dir=w.value('wind_direction_10m');
    final data=<Metric>[
      Metric(Icons.water_drop_outlined,'Humidity',measurement(w.value('relative_humidity_2m'),'%')),
      Metric(Icons.air_rounded,'Wind',measurement(w.value('wind_speed_10m'),'km/h'),dir==null?'':'From ${['N','NE','E','SE','S','SW','W','NW'][((dir+22.5)/45).floor()%8]}'),
      Metric(Icons.speed_rounded,'Surface pressure',measurement(w.value('surface_pressure'),'hPa')),
      Metric(Icons.visibility_outlined,'Visibility',measurement(vis==null?null:vis/1000,'km',1)),
      Metric(Icons.wb_sunny_outlined,'UV index',formatNum(w.at(h,'uv_index',i),1)),
      Metric(Icons.cloud_outlined,'Cloud cover',measurement(w.value('cloud_cover'),'%')),
      Metric(Icons.grain_rounded,'Precipitation',measurement(w.value('precipitation'),'mm',1),'Latest interval'),
      Metric(Icons.air_rounded,'Wind gusts',measurement(w.value('wind_gusts_10m'),'km/h')),
    ];
    return CardBox(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const SectionHeading('Weather details',Icons.dashboard_outlined),const SizedBox(height:14),LayoutBuilder(builder:(context,c){final count=c.maxWidth>=600?4:2;return Wrap(spacing:9,runSpacing:9,children:data.map((m)=>SizedBox(width:(c.maxWidth-(count-1)*9)/count,child:MetricTile(m))).toList());})]));
  }
  Widget sunCard(Weather w){final d=w.daily,i=w.todayIndex;return CardBox(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const SectionHeading('Sun & daylight',Icons.wb_twilight_rounded),const SizedBox(height:15),Row(children:[Expanded(child:MetricTile(Metric(Icons.wb_sunny_outlined,'Sunrise',clock(w.textAt(d,'sunrise',i))))),const SizedBox(width:10),Expanded(child:MetricTile(Metric(Icons.nights_stay_outlined,'Sunset',clock(w.textAt(d,'sunset',i)))))]),const SizedBox(height:8),Text('City-local time · ${w.zone}',style:const TextStyle(color:muted,fontSize:11))]));}
  Widget advice(Weather w){
    final uv=w.at(w.hourly,'uv_index',w.currentHour),heat=w.value('apparent_temperature'),chance=w.at(w.daily,'precipitation_probability_max',w.todayIndex),wind=w.value('wind_gusts_10m');
    final tips=<String>[];
    if(isStorm(w.code))tips.add('Thunderstorms indicated. Avoid exposed outdoor areas and check official alerts.');
    else if(isRain(w.code)||(chance??0)>=60)tips.add('Carry an umbrella; rain is possible.');
    if((heat??-100)>=35)tips.add('Plan breaks in shade and drink water regularly.');
    if((uv??-1)>=6)tips.add('UV is high. Consider sun protection.');
    if((wind??0)>=50)tips.add('Gusty winds are possible; take care outdoors.');
    if(isSnow(w.code)||(heat??100)<=5)tips.add('Dress warmly and watch for slippery surfaces.');
    if(tips.isEmpty)tips.add('Check the hourly forecast before making outdoor plans.');
    return CardBox(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const SectionHeading('Plan your day',Icons.tips_and_updates_outlined),const SizedBox(height:12),...tips.map((s)=>Padding(padding:const EdgeInsets.only(bottom:8),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.check_circle_outline,color:cyan,size:18),const SizedBox(width:9),Expanded(child:Text(s,style:const TextStyle(color:muted,height:1.4)))]))),const Text('General guidance, not an official weather warning.',style:TextStyle(color:muted,fontSize:11))]));
  }
  Widget forecastView(Weather w,bool past)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[dailyCard(w,past?w.pastDays:w.futureDays,past),if(past)const Padding(padding:EdgeInsets.only(top:12),child:Text('History shows the previous 15 days of model-derived weather, not verified station observations.',style:TextStyle(color:muted,fontSize:12)))]);
  Widget dailyCard(Weather w,List<int> ids,bool past,{bool preview=false}){
    final d=w.daily,t=w.times(d);
    final lows=ids.map((i)=>w.at(d,'temperature_2m_min',i)).whereType<double>().toList(),highs=ids.map((i)=>w.at(d,'temperature_2m_max',i)).whereType<double>().toList();
    final lo=lows.isEmpty?0.0:lows.reduce(math.min),hi=highs.isEmpty?1.0:highs.reduce(math.max);
    return CardBox(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SectionHeading(past?'Previous 15 days':preview?'Coming days':'7-day forecast',past?Icons.history:Icons.calendar_month_outlined),const SizedBox(height:12),if(ids.isEmpty)const Text('Daily data unavailable',style:TextStyle(color:muted)),...ids.map((i){final low=w.at(d,'temperature_2m_min',i),high=w.at(d,'temperature_2m_max',i);final code=w.at(d,'weather_code',i)?.toInt();return Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Column(children:[Row(children:[Expanded(flex:3,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t[i]==w.today?'Today':dayLabel(t[i]),style:const TextStyle(fontWeight:FontWeight.w700)),Text(condition(code),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:muted,fontSize:11))])),WeatherGlyph(code,size:27),const SizedBox(width:7),Expanded(flex:2,child:Text(past?measurement(w.at(d,'precipitation_sum',i),'mm',1):measurement(w.at(d,'precipitation_probability_max',i),'%'),textAlign:TextAlign.center,style:const TextStyle(color:cyan,fontSize:12))),Text(temp(low),style:const TextStyle(color:muted)),const SizedBox(width:8),Text(temp(high),style:const TextStyle(fontWeight:FontWeight.bold))]),const SizedBox(height:8),TempRange(low,high,lo,hi)]));}),if(preview)TextButton(onPressed:()=>setState(()=>tab=1),child:const Text('View full 7-day forecast')),Text(past?'Rain total · Low / high':'Rain chance · Low / high',style:const TextStyle(color:muted,fontSize:11))]));
  }
}

class CardBox extends StatelessWidget {
  final Widget child;const CardBox({required this.child,super.key});
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(21),border:Border.all(color:line)),child:child);
}
class SectionHeading extends StatelessWidget {
  final String title;final IconData glyph;const SectionHeading(this.title,this.glyph,{super.key});
  @override Widget build(BuildContext context)=>Row(children:[Icon(glyph,color:cyan,size:20),const SizedBox(width:9),Expanded(child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)))]);
}
class Metric {final IconData icon;final String label,value,detail;const Metric(this.icon,this.label,this.value,[this.detail='']);}
class MetricTile extends StatelessWidget {
  final Metric data;const MetricTile(this.data,{super.key});
  @override Widget build(BuildContext context)=>Container(constraints:const BoxConstraints(minHeight:105),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:const Color(0xFF0B1728),borderRadius:BorderRadius.circular(14)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(data.icon,color:cyan,size:21),const SizedBox(height:7),Text(data.label,style:const TextStyle(color:muted,fontSize:12)),const SizedBox(height:4),Text(data.value,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w700)),if(data.detail.isNotEmpty)Text(data.detail,style:const TextStyle(color:muted,fontSize:10))]));
}
class TempRange extends StatelessWidget {
  final double? low,high;final double min,max;const TempRange(this.low,this.high,this.min,this.max,{super.key});
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(context,c){final span=math.max(max-min,1.0);final a=(((low??min)-min)/span).clamp(0.0,1.0).toDouble(),b=(((high??max)-min)/span).clamp(a,1.0).toDouble();return Container(height:5,decoration:BoxDecoration(color:line,borderRadius:BorderRadius.circular(8)),child:Stack(children:[if(low!=null&&high!=null)Positioned(left:c.maxWidth*a,width:math.min(c.maxWidth*(1-a),math.max(3.0,c.maxWidth*(b-a))),top:0,bottom:0,child:Container(decoration:BoxDecoration(borderRadius:BorderRadius.circular(8),gradient:const LinearGradient(colors:[cyan,Color(0xFFFFC477)]))))]));});
}

class SearchDialog extends StatefulWidget {
  final WeatherService service;final List<Place> favorites;const SearchDialog({required this.service,required this.favorites,super.key});
  @override State<SearchDialog> createState()=>_SearchDialogState();
}
class _SearchDialogState extends State<SearchDialog> {
  final controller=TextEditingController();Timer? debounce;int seq=0;bool busy=false;String? error;List<Place> results=[];
  @override void dispose(){debounce?.cancel();controller.dispose();super.dispose();}
  void change(String input){debounce?.cancel();final id=++seq;final q=input.trim();setState((){results=[];error=null;busy=q.length>=2;});if(q.length>=2)debounce=Timer(const Duration(milliseconds:450),()=>search(q,id));}
  Future<void> search(String query,int id,{bool select=false}) async {
    try{final r=await widget.service.search(query);if(!mounted||seq!=id)return;setState((){results=r;busy=false;});if(select&&r.length==1)Navigator.of(context).pop(r.first);}
    catch(_){if(!mounted||seq!=id)return;setState((){busy=false;error='Search failed. Check your connection.';});}
  }
  void submit(String input){debounce?.cancel();final q=input.trim();if(q.length<2)return;if(!busy&&results.isNotEmpty){if(results.length==1)Navigator.of(context).pop(results.first);else FocusScope.of(context).unfocus();return;}final id=++seq;setState((){busy=true;error=null;});search(q,id,select:true);}
  @override Widget build(BuildContext context){
    final q=controller.text.trim();final options=q.isEmpty?{for(final p in [...widget.favorites,...Place.suggestions])p.id:p}.values.toList():results;
    return Dialog(insetPadding:const EdgeInsets.all(16),backgroundColor:panel,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:520,maxHeight:540),child:Padding(padding:const EdgeInsets.all(17),child:Column(mainAxisSize:MainAxisSize.min,children:[Row(children:[const Expanded(child:Text('Find a city',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold))),IconButton(onPressed:()=>Navigator.of(context).pop(),icon:const Icon(Icons.close))]),const SizedBox(height:9),TextField(controller:controller,autofocus:true,textInputAction:TextInputAction.search,style:const TextStyle(color:Colors.white),cursorColor:cyan,onChanged:change,onSubmitted:submit,decoration:InputDecoration(hintText:'City name',prefixIcon:const Icon(Icons.search,color:cyan),suffixIcon:IconButton(tooltip:'Clear search',onPressed:(){controller.clear();change('');},icon:const Icon(Icons.clear)))),const SizedBox(height:10),if(busy)const LinearProgressIndicator(minHeight:2),if(error!=null)Padding(padding:const EdgeInsets.all(8),child:Text(error!,style:const TextStyle(color:Colors.orangeAccent))),if(!busy&&q.length==1)const Padding(padding:EdgeInsets.all(8),child:Text('Enter at least two characters.')),if(!busy&&q.length>=2&&options.isEmpty&&error==null)const Padding(padding:EdgeInsets.all(12),child:Text('No matching cities found.')),Flexible(child:ListView.builder(shrinkWrap:true,itemCount:options.length,itemBuilder:(context,i){final p=options[i];return ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.location_on_outlined,color:cyan),title:Text(p.name),subtitle:Text(p.detail,style:const TextStyle(color:muted)),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.of(context).pop(p));}))]))));
  }
}
