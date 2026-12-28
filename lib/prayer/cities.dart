import 'dart:math' as math;

/// Cities users can pick instead of sharing their location.
class City {
  final String name, country;
  final double lat, lng;
  const City(this.name, this.country, this.lat, this.lng);
}

const cities = <City>[
  City('Dhaka', 'BD', 23.8103, 90.4125),
  City('Chattogram', 'BD', 22.3569, 91.7832),
  City('Sylhet', 'BD', 24.8949, 91.8687),
  City('Rajshahi', 'BD', 24.3745, 88.6042),
  City('Khulna', 'BD', 22.8456, 89.5403),
  City('Barishal', 'BD', 22.7010, 90.3535),
  City('Rangpur', 'BD', 25.7439, 89.2752),
  City('Mymensingh', 'BD', 24.7471, 90.4203),
  City('Cumilla', 'BD', 23.4607, 91.1809),
  City('Karachi', 'PK', 24.8607, 67.0011),
  City('Lahore', 'PK', 31.5204, 74.3587),
  City('Islamabad', 'PK', 33.6844, 73.0479),
  City('Delhi', 'IN', 28.6139, 77.2090),
  City('Mumbai', 'IN', 19.0760, 72.8777),
  City('Kolkata', 'IN', 22.5726, 88.3639),
  City('Hyderabad', 'IN', 17.3850, 78.4867),
  City('Makkah', 'SA', 21.3891, 39.8579),
  City('Madinah', 'SA', 24.5247, 39.5692),
  City('Riyadh', 'SA', 24.7136, 46.6753),
  City('Dubai', 'AE', 25.2048, 55.2708),
  City('Doha', 'QA', 25.2854, 51.5310),
  City('Kuwait City', 'KW', 29.3759, 47.9774),
  City('Kuala Lumpur', 'MY', 3.1390, 101.6869),
  City('Jakarta', 'ID', -6.2088, 106.8456),
  City('Istanbul', 'TR', 41.0082, 28.9784),
  City('Cairo', 'EG', 30.0444, 31.2357),
  City('London', 'GB', 51.5074, -0.1278),
  City('Berlin', 'DE', 52.5200, 13.4050),
  City('Tokyo', 'JP', 35.6762, 139.6503),
  City('New York', 'US', 40.7128, -74.0060),
  City('Toronto', 'CA', 43.6532, -79.3832),
];

/// The closest city in the list (used when the phone can't name the place).
City nearestCity(double lat, double lng) {
  City best = cities.first;
  var bestD = double.infinity;
  for (final c in cities) {
    final dLat = c.lat - lat;
    final dLng = (c.lng - lng) * math.cos(lat * math.pi / 180);
    final d = dLat * dLat + dLng * dLng;
    if (d < bestD) {
      bestD = d;
      best = c;
    }
  }
  return best;
}

/// Usual calculation method and Asr school per country.
({String method, bool hanafi}) defaultsFor(String country) => switch (country) {
      'BD' || 'PK' || 'IN' => (method: 'karachi', hanafi: true),
      'SA' => (method: 'umm_al_qura', hanafi: false),
      'AE' => (method: 'dubai', hanafi: false),
      'QA' => (method: 'qatar', hanafi: false),
      'KW' => (method: 'kuwait', hanafi: false),
      'MY' || 'ID' => (method: 'singapore', hanafi: false),
      'TR' => (method: 'turkey', hanafi: true),
      'EG' => (method: 'egyptian', hanafi: false),
      'US' || 'CA' => (method: 'moonsighting_committee', hanafi: false),
      _ => (method: 'muslim_world_league', hanafi: false),
    };
