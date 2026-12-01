import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'weather.dart';

const cyan = Color(0xFF63D7FF);
const muted = Color(0xFFA2B4CA);
const panel = Color(0xFF111F33);
const line = Color(0xFF263950);

class WeatherGlyph extends StatelessWidget {
  final int? code;
  final bool night;
  final double size;
  const WeatherGlyph(this.code,{this.night=false,this.size=32,super.key});
  @override
  Widget build(BuildContext context) {
    final IconData glyph;
    final Color color;
    if (code == null) {glyph=Icons.help_outline; color=muted;}
    else if (isStorm(code)) {glyph=Icons.thunderstorm_rounded; color=const Color(0xFFB8B3FF);}
    else if (isRain(code)) {glyph=Icons.water_drop_rounded; color=cyan;}
    else if (isSnow(code)) {glyph=Icons.ac_unit_rounded; color=Colors.white;}
    else if (code==0 || code==1) {glyph=night?Icons.nightlight_round:Icons.wb_sunny_rounded; color=night?const Color(0xFFCCD9FF):const Color(0xFFFFD17C);}
    else if (code==2) {glyph=night?Icons.cloud_rounded:Icons.wb_cloudy_rounded; color=const Color(0xFFCCDAE9);}
    else if (code==45 || code==48) {glyph=Icons.blur_on_rounded; color=muted;}
    else {glyph=Icons.cloud_rounded; color=const Color(0xFFCBD9EA);}
    return Icon(glyph,size:size,color:color);
  }
}

class SkyScene extends StatefulWidget {
  final int? code;
  final bool night;
  const SkyScene({super.key,required this.code,required this.night});
  @override
  State<SkyScene> createState()=>_SkySceneState();
}
class _SkySceneState extends State<SkyScene> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync:this,duration:const Duration(seconds:8))..repeat();
  @override
  void dispose(){controller.dispose();super.dispose();}
  @override
  Widget build(BuildContext context) {
    final still=MediaQuery.of(context).disableAnimations;
    return IgnorePointer(child: ClipRect(child: RepaintBoundary(child: CustomPaint(painter: SkyPainter(controller,widget.code,widget.night,still),size:Size.infinite))));
  }
}
class SkyPainter extends CustomPainter {
  final Animation<double> animation;
  final int? code;
  final bool night, still;
  SkyPainter(this.animation,this.code,this.night,this.still):super(repaint:still?null:animation);
  @override
  void paint(Canvas canvas, Size s) {
    if(s.isEmpty)return;
    final t=still?0.0:animation.value;
    final w=s.width,h=s.height;
    final p=Paint();
    final rain=isRain(code), snow=isSnow(code), storm=isStorm(code);
    final cloudy=code==null||code! >= 2;
    if(night&&!rain&&!snow){
      for(int i=0;i<35;i++){
        final x=((i*71.7)%w),y=((i*43.9)%(h*.8));
        p.color=Colors.white.withOpacity(.18+.20*(.5+.5*math.sin(t*math.pi*2+i)));
        canvas.drawCircle(Offset(x,y),i%4==0?1.5:.8,p);
      }
    }
    if(cloudy){
      for(int i=0;i<4;i++){
        final x=w*(.16+i*.28)+math.sin(t*2*math.pi+i)*16;
        final y=h*(.18+(i%2)*.25);
        final r=math.min(w*.10,44.0);
        p.color=const Color(0xFFB1C9E5).withOpacity(.09);
        canvas.drawOval(Rect.fromCenter(center:Offset(x,y),width:r*3.4,height:r*1.1),p);
        canvas.drawCircle(Offset(x-r*.5,y-r*.32),r*.65,p);
        canvas.drawCircle(Offset(x+r*.2,y-r*.6),r*.85,p);
      }
    }
    if(rain||snow){
      for(int i=0;i<(snow?38:70);i++){
        final x=(i*83.37)%w;
        final y=((i*59.21)+t*h*(snow?1:5))%h;
        final dx=snow?math.sin(t*2*math.pi+i)*10:0.0;
        p.color=(snow?Colors.white:cyan).withOpacity(.14+(i%5)*.045);
        p.strokeWidth=1.3;p.strokeCap=StrokeCap.round;
        if(snow){canvas.drawCircle(Offset(x+dx,y),1.8+(i%3)*.6,p);}
        else {canvas.drawLine(Offset(x,y),Offset(x-5,y+12+(i%3)*4),p);}
      }
    }
    if(storm){
      final x=w*.84,y=h*.10;
      p.color=const Color(0xFFC0B8FF).withOpacity(still ? .16 : .10+.18*math.pow(math.sin(t*math.pi),2).toDouble());
      p.style=PaintingStyle.stroke;p.strokeWidth=2;
      canvas.drawPath(Path()..moveTo(x,y)..lineTo(x-13,y+26)..lineTo(x+3,y+23)..lineTo(x-9,y+49),p);p.style=PaintingStyle.fill;
    }
    if(!cloudy&&!night){
      p.shader=RadialGradient(colors:[const Color(0xFFFFCE79).withOpacity(.25),Colors.transparent]).createShader(Rect.fromCircle(center:Offset(w*.86,h*.22),radius:100));
      canvas.drawCircle(Offset(w*.86,h*.22),100,p);p.shader=null;
    }
  }
  @override bool shouldRepaint(covariant SkyPainter old)=>old.code!=code||old.night!=night||old.still!=still;
}

class TempChart extends StatelessWidget {
  final List<double?> values;
  const TempChart(this.values,{super.key});
  @override Widget build(BuildContext context){
    return TweenAnimationBuilder<double>(tween:Tween(begin:0,end:1),duration:MediaQuery.of(context).disableAnimations?Duration.zero:const Duration(milliseconds:650),builder:(context,t,_)=>CustomPaint(painter: _ChartPainter(values,t),size:const Size(double.infinity,94)));
  }
}
class _ChartPainter extends CustomPainter {
  final List<double?> vals;final double t;
  _ChartPainter(this.vals,this.t);
  @override void paint(Canvas c,Size s){
    final actual=vals.whereType<double>().toList();if(actual.length<2||s.isEmpty)return;
    final lo=actual.reduce(math.min),hi=actual.reduce(math.max);
    final range=math.max(hi-lo,1.0);
    final p=Paint()..color=line..strokeWidth=1;
    for(int i=1;i<=3;i++){final y=s.height*i/4;c.drawLine(Offset(0,y),Offset(s.width,y),p);}
    final paths=<Path>[];Path? path;
    for(int i=0;i<vals.length;i++){
      final v=vals[i];if(v==null){path=null;continue;}
      final x=6+(s.width-12)*i/math.max(1,vals.length-1);
      final y=9+(s.height-18)*(1-(v-lo)/range);
      if(path==null){path=Path()..moveTo(x,y);paths.add(path);}else{path.lineTo(x,y);}
    }
    c.save();c.clipRect(Rect.fromLTWH(0,0,s.width*t,s.height));
    p..color=cyan..strokeWidth=2.6..style=PaintingStyle.stroke..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round;
    for(final path in paths){c.drawPath(path,p);}c.restore();
  }
  @override bool shouldRepaint(covariant _ChartPainter old)=>old.vals!=vals||old.t!=t;
}
