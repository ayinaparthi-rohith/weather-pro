import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_pro/weather.dart';

Map<String,dynamic> fixture() => {
  'timezone_abbreviation':'IST',
  'current':{'time':'2026-12-01T12:15','weather_code':61,'temperature_2m':25.0,'is_day':1},
  'hourly':{'time':['2026-12-01T12:00','2026-12-01T13:00'],'temperature_2m':[25,26]},
  'daily':{'time':['2026-11-30','2026-12-01','2026-12-02'],'temperature_2m_max':[28,null,30]}
};
void main(){
  test('WMO rain, thunderstorm, snow and unit mapping',(){
    expect(isRain(61),isTrue);expect(isRain(95),isTrue);expect(isRain(0),isFalse);
    expect(isSnow(73),isTrue);expect(isStorm(95),isTrue);
    expect(temperature(0,true,unit:true),'32°F');expect(temperature(null,false),'—');
  });
  test('Time windows, missing values, cache round trip',(){
    final w=Weather(Place.home,fixture(),DateTime.utc(2026,12,1));
    expect(w.currentHour,0);expect(w.nextHours,[1]);expect(w.pastDays,[0]);expect(w.futureDays,[1,2]);
    expect(w.at(w.daily,'temperature_2m_max',1),isNull);expect(w.at(w.daily,'unknown',5),isNull);
    final copy=Weather.fromJson(jsonDecode(jsonEncode(w.toJson())) as Map<String,dynamic>);
    expect(copy.place.id,w.place.id);expect(copy.code,61);expect(copy.fetched,w.fetched);
  });
  test('Forecast request includes history, seven days and timezone',() async {
    final client=MockClient((req) async {
      expect(req.url.host,'api.open-meteo.com');expect(req.url.queryParameters['past_days'],'15');
      expect(req.url.queryParameters['forecast_days'],'7');expect(req.url.queryParameters['timezone'],'auto');
      return http.Response(jsonEncode(fixture()),200);
    });
    final w=await WeatherService(client).fetch(Place.home);expect(w.code,61);client.close();
  });
  test('Service rejects HTTP failure',() async {
    final c=MockClient((_) async=>http.Response('Unavailable',503));
    await expectLater(WeatherService(c).fetch(Place.home),throwsException);c.close();
  });
}
