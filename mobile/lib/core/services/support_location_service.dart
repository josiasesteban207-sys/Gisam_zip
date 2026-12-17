import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

/// Ubicación puntual solicitada por la persona. No mantiene seguimiento.
class SupportLocationResult {
  final String? province;
  final String? canton;
  final double accuracyMeters;

  const SupportLocationResult({
    required this.province,
    required this.canton,
    required this.accuracyMeters,
  });

  String get areaLabel {
    final parts = [canton, province]
        .whereType<String>()
        .where((value) => value.trim().isNotEmpty)
        .toList();
    return parts.isEmpty ? 'Ecuador' : parts.join(', ');
  }
}

class SupportLocationService {
  static const _userAgent = 'GISAM/0.2.0';
  final http.Client _client;

  SupportLocationService({http.Client? client})
      : _client = client ?? http.Client();

  Future<SupportLocationResult> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const SupportLocationException(
        'Activa los servicios de ubicación o continúa sin GPS.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const SupportLocationException(
        'No se concedió el permiso de ubicación.',
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );

    if (position.accuracy > 5000) {
      throw const SupportLocationException(
        'La ubicación no es suficientemente precisa. Puedes continuar con los contactos nacionales.',
      );
    }

    // Solicitud puntual a OpenStreetMap Nominatim. Las coordenadas no se
    // guardan en GISAM ni se envían al modelo conversacional.
    // Round coordinates before the one-time external reverse-geocoding request.
    final coarseLatitude = (position.latitude * 100).round() / 100;
    final coarseLongitude = (position.longitude * 100).round() / 100;
    final uri = Uri.https(
      'nominatim.openstreetmap.org',
      '/reverse',
      {
        'format': 'jsonv2',
        'lat': coarseLatitude.toStringAsFixed(2),
        'lon': coarseLongitude.toStringAsFixed(2),
        'zoom': '10',
        'addressdetails': '1',
      },
    );
    final response = await _client
        .get(uri, headers: const {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw const SupportLocationException(
        'No se pudo consultar la zona en OpenStreetMap.',
      );
    }

    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic>) {
      throw const SupportLocationException(
        'La respuesta de ubicación no es válida.',
      );
    }
    final address = payload['address'];
    if (address is! Map<String, dynamic>) {
      throw const SupportLocationException(
        'No se pudo identificar la provincia o el cantón.',
      );
    }

    final province = _first(address, const ['state', 'province', 'region']);
    final canton = _first(
      address,
      const ['county', 'city', 'town', 'municipality', 'city_district'],
    );

    return SupportLocationResult(
      province: province,
      canton: canton,
      accuracyMeters: position.accuracy,
    );
  }

  String? _first(Map<String, dynamic> address, List<String> keys) {
    for (final key in keys) {
      final value = address[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  void dispose() => _client.close();
}

class SupportLocationException implements Exception {
  final String message;
  const SupportLocationException(this.message);

  @override
  String toString() => message;
}
