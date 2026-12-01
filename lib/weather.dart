import 'dart:convert';
import 'package:http/http.dart' as http;

class Place {
  final String name, region, country;
  final double lat, lon;
  const Place(this.name, this.region, this.country, this.lat, this.lon);
  static const home = Place('Tadepalligudem', 'Andhra Pradesh', 'India', 16.814, 81.527);
  static const suggestions = [home, Place('Hyderabad', 'Telangana', 'India', 17.385, 78.487), Place('Visakhapatnam', 'Andhra Pradesh', 'India', 17.6868, 83.2185), Place('Chennai', 'Tamil Nadu', 'India', 13.0827, 80.2707)];
  String get detail => [region, country].where((s) => s.isNotEmpty && s != name).toSet().join(', ');
  String get id => '${lat.toStringAsFixed(4)},${lon.toStringAsFixed(4)}';
  factory Place.fromJson(Map<String, dynamic> j) => Place(j['name'] as String, (j['admin1'] ?? '') as String, (j['country'] ?? '') as String, (j['latitude'] as num).toDouble(), (j['longitude'] as num).toDouble());
  Map<String,dynamic> toJson() => {'name':name,'admin1':region,'country':country,'latitude':lat,'longitude':lon};
}

double? number(dynamic v) => v is num && v.isFinite ? v.toDouble() : null;
String formatNum(double? n, [int decimals = 0]) => n == null ? '—' : n.toStringAsFixed(decimals);
String temperature(double? c, bool fahrenheit, {bool unit = false}) => c == null ? '—' : '${(fahrenheit ? c * 9 / 5 + 32 : c).round()}°${unit ? (fahrenheit ? 'F' : 'C') : ''}';
String condition(int? code) {
  if (code == null) return 'Unavailable';
  if (code == 0) return 'Clear sky';
  if (code == 1) return 'Mostly clear';
  if (code == 2) return 'Partly cloudy';
  if (code == 3) return 'Overcast';
  if (code == 45 || code == 48) return 'Fog';
  if ([51,53,55,56,57].contains(code)) return 'Drizzle';
  if ([61,63,65,66,67].contains(code)) return code == 65 ? 'Heavy rain' : 'Rain';
  if ([71,73,75,77,85,86].contains(code)) return 'Snow';
  if ([80,81,82].contains(code)) return 'Rain showers';
  if ([95,96,99].contains(code)) return 'Thunderstorm';
  return 'Unknown conditions';
}
bool isRain(int? c) => [51,53,55,56,57,61,63,65,66,67,80,81,82,95,96,99].contains(c);
bool isSnow(int? c) => [71,73,75,77,85,86].contains(c);
bool isStorm(int? c) => [95,96,99].contains(c);
String clock(String? iso) => iso != null && iso.length >= 16 ? iso.substring(11,16) : '—';
String dayLabel(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  const names = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
  const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  return '${names[d.weekday-1]}, ${d.day} ${months[d.month-1]}';
}

class Weather {
  final Place place;
  final Map<String,dynamic> raw;
  final DateTime fetched;
  Weather(this.place, this.raw, this.fetched) {
    if (raw['current'] is! Map || raw['hourly'] is! Map || raw['daily'] is! Map || currentTime.length < 16) {
      throw const FormatException('Incomplete weather response');
    }
  }
  Map<String,dynamic> get current => Map<String,dynamic>.from(raw['current'] as Map);
  Map<String,dynamic> get hourly => Map<String,dynamic>.from(raw['hourly'] as Map);
  Map<String,dynamic> get daily => Map<String,dynamic>.from(raw['daily'] as Map);
  double? value(String key) => number(current[key]);
  int? get code => value('weather_code')?.toInt();
  bool get night => value('is_day') == 0;
  String get currentTime => current['time'] as String? ?? '';
  String get today => currentTime.substring(0,10);
  String get zone => raw['timezone_abbreviation'] as String? ?? '';
  List<String> times(Map<String,dynamic> series) => (series['time'] as List? ?? []).whereType<String>().toList();
  double? at(Map<String,dynamic> series, String key, int index) {
    final list = series[key];
    if (list is! List || index < 0 || index >= list.length) return null;
    return number(list[index]);
  }
  String? textAt(Map<String,dynamic> series, String key, int index) {
    final list = series[key];
    return list is List && index >= 0 && index < list.length && list[index] is String ? list[index] as String : null;
  }
  int get todayIndex => times(daily).indexOf(today);
  int get currentHour => times(hourly).indexOf('${currentTime.substring(0,13)}:00');
  List<int> get nextHours {
    final t = times(hourly);
    return List.generate(t.length,(i)=>i).where((i)=>t[i].compareTo(currentTime.substring(0,16)) >= 0).take(24).toList();
  }
  List<int> get futureDays {
    final t = times(daily);
    return List.generate(t.length,(i)=>i).where((i)=>t[i].compareTo(today)>=0).take(7).toList();
  }
  List<int> get pastDays {
    final t = times(daily);
    return List.generate(t.length,(i)=>i).where((i)=>t[i].compareTo(today)<0).toList().reversed.take(15).toList();
  }
  Map<String,dynamic> toJson() => {'place':place.toJson(),'raw':raw,'fetched':fetched.toIso8601String()};
  factory Weather.fromJson(Map<String,dynamic> j) => Weather(Place.fromJson(Map<String,dynamic>.from(j['place'] as Map)), Map<String,dynamic>.from(j['raw'] as Map), DateTime.parse(j['fetched'] as String));
}

class WeatherService {
  final http.Client client;
  WeatherService(this.client);
  Future<Map<String,dynamic>> request(Uri uri) async {
    final r = await client.get(uri).timeout(const Duration(seconds: 18));
    if (r.statusCode != 200) throw Exception('Weather service unavailable (${r.statusCode})');
    final j = jsonDecode(r.body);
    if (j is! Map<String,dynamic> || j['error'] == true) throw const FormatException('Invalid weather response');
    return j;
  }
  Future<List<Place>> search(String q) async {
    final j = await request(Uri.https('geocoding-api.open-meteo.com','/v1/search',{'name':q.trim(),'count':'10','language':'en','format':'json'}));
    return (j['results'] as List? ?? []).whereType<Map>().map((x)=>Place.fromJson(Map<String,dynamic>.from(x))).toList();
  }
  Future<Weather> fetch(Place p) async {
    final j = await request(Uri.https('api.open-meteo.com','/v1/forecast',{
      'latitude':'${p.lat}', 'longitude':'${p.lon}', 'timezone':'auto', 'past_days':'15', 'forecast_days':'7',
      'temperature_unit':'celsius','wind_speed_unit':'kmh','precipitation_unit':'mm',
      'current':'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,surface_pressure,wind_speed_10m,wind_direction_10m,wind_gusts_10m',
      'hourly':'temperature_2m,precipitation_probability,weather_code,is_day,visibility,uv_index',
      'daily':'weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_sum,precipitation_probability_max,wind_speed_10m_max',
    }));
    return Weather(p,j,DateTime.now());
  }
}
