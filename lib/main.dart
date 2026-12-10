import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart' as latlong;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';
import 'mqtt_setup_page.dart';
import 'mqtt_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(
    ChangeNotifierProvider(
      create: (context) => MQTTService(),
      child: const GemparaApp(),
    ),
  );
}

class GemparaApp extends StatelessWidget {
  const GemparaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseDark = ThemeData.dark();
    return MaterialApp(
      title: 'Mefby SmartLock',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF161719),
        useMaterial3: true,
        fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
        textTheme: GoogleFonts.plusJakartaSansTextTheme(baseDark.textTheme),
        primaryTextTheme:
            GoogleFonts.plusJakartaSansTextTheme(baseDark.primaryTextTheme),
        colorScheme: const ColorScheme.dark(
          surface: Color(0xFF252729),
          primary: Colors.white,
          onPrimary: Color(0xFF161719),
        ),
      ),
      home: const MainNavigator(),
    );
  }
}

class MainNavigator extends StatefulWidget {
  const MainNavigator({super.key});

  @override
  State<MainNavigator> createState() => _MainNavigatorState();
}

class _MainNavigatorState extends State<MainNavigator>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  // Core hardware & UI states preserved from GitHub repo
  bool isLocked = true;
  bool isRelayOn = false;
  bool isAlarmOn = false;
  bool isAlarmAnimating = false;
  bool isStartActive = false;
  bool isSeatActive = false;
  bool isFuelActive = false;
  bool isRouteActive = false;
  bool isFocusActive = false;
  bool isCompassActive = false;

  // Location & Map states preserved from GitHub repo
  String _currentAddress = 'Mencari lokasi...';
  String _currentCity = 'Mencari lokasi...';
  String _currentDistrict = '-';
  StreamSubscription<Position>? _positionStream;
  latlong.LatLng? _currentPosition;
  late MapController _mapController;
  bool _isMapFollowing = true;
  bool _showMapCredit = false;

  // OpenStreetMap API states (Nominatim Geocoding/Search, OSM Tiles, OSRM Route)
  static const latlong.LatLng _defaultEspTestPosition =
      latlong.LatLng(-6.742284, 111.0397185);
  final TextEditingController _osmSearchController = TextEditingController();
  late MapController _miniMapController;
  bool _useOsmStandardTiles = false;
  bool _isSearchingOsm = false;
  bool _isLoadingOsmRoute = false;
  List<Map<String, dynamic>> _osmSearchResults = [];
  latlong.LatLng? _osmDestination;
  String? _osmDestinationName;
  List<latlong.LatLng> _osmRoutePoints = [];
  String? _osmRouteSummary;
  DateTime? _lastNominatimReverseAt;
  latlong.LatLng? _lastNominatimReversePos;

  // Vehicle label switcher
  Timer? _vehicleInfoTimer;
  int _vehicleLabelIndex = 0;

  // Bottom navigation tab (0: Vehicle, 1: Map, 2: Telemetry, 3: Settings)
  int _selectedNavIndex = 0;

  // Vehicle image override timers (3s preview for Seat and Fuel)
  bool _showSeatImage = false;
  bool _showFuelImage = false;
  Timer? _seatImageTimer;
  Timer? _fuelImageTimer;
  bool _assetsPrecached = false;
  String? _unitStatusText;

  // One-shot horizontal starter slide animation (vertical position locked)
  late final AnimationController _starterSlideController;
  late final Animation<double> _starterSlideFactor;
  late final Animation<double> _starterOpacityFactor;

  // Real-time pulse animation for App & Bike dots on circuit track
  late final AnimationController _hudPulseController;

  // Real-time daily trip tracking (km), persisted per calendar day
  double _localDailyTripKm = 0.0;
  latlong.LatLng? _lastTripSamplePosition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applyImmersiveFullscreen();
    _mapController = MapController();
    _miniMapController = MapController();

    _hudPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _starterSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _starterSlideFactor = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.2)
            .chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 46,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.2),
        weight: 3,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(-1.2),
        weight: 3,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -1.2, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 48,
      ),
    ]).animate(_starterSlideController);

    _starterOpacityFactor = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 46),
      TweenSequenceItem(tween: ConstantTween<double>(0.0), weight: 6),
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 48),
    ]).animate(_starterSlideController);

    _vehicleInfoTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) {
        setState(() {
          _vehicleLabelIndex = (_vehicleLabelIndex + 1) % 2;
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final mqttService = Provider.of<MQTTService>(context, listen: false);
      unawaited(_prepareMqtt(mqttService));
      _initializeLocationStream();
    });

    _loadButtonStates();
  }

  Future<void> _prepareMqtt(MQTTService mqttService) async {
    try {
      await mqttService.loadConfiguration();
      if (mqttService.hasSavedConfiguration) {
        final connected = await mqttService.connect();
        if (!connected && mounted) {
          setState(() => _selectedNavIndex = 3);
        }
      }
    } catch (error) {
      debugPrint('MQTT configuration initialization failed: $error');
    }
  }

  Future<void> _initializeLocationStream() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) {
          setState(() => _currentAddress = 'Izin lokasi ditolak');
        }
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        setState(() => _currentAddress = 'Izin lokasi ditolak permanen');
      }
      return;
    }

    Future<void> handlePositionUpdate(Position position) async {
      if (!mounted) return;
      final newPosition = latlong.LatLng(position.latitude, position.longitude);

      double deltaKm = 0.0;
      if (_lastTripSamplePosition != null) {
        final double stepMeters = Geolocator.distanceBetween(
          _lastTripSamplePosition!.latitude,
          _lastTripSamplePosition!.longitude,
          newPosition.latitude,
          newPosition.longitude,
        );
        if (stepMeters >= 3.0 && stepMeters <= 500.0) {
          deltaKm = stepMeters / 1000.0;
        }
      }
      _lastTripSamplePosition = newPosition;

      setState(() {
        _currentPosition = newPosition;
        if (deltaKm > 0) {
          _localDailyTripKm += deltaKm;
        }
      });

      if (deltaKm > 0) {
        _saveDailyTripKm(_localDailyTripKm);
      }

      if (_isMapFollowing && _selectedNavIndex == 1) {
        _mapController.move(newPosition, 17.0);
      }

      if (_selectedNavIndex == 0) {
        try {
          final mqttService = Provider.of<MQTTService>(context, listen: false);
          final espTarget = _effectiveEspPosition(mqttService);
          _miniMapController.fitCamera(
            CameraFit.bounds(
              bounds: LatLngBounds.fromPoints([newPosition, espTarget]),
              padding: const EdgeInsets.fromLTRB(44, 18, 22, 24),
              maxZoom: 16.5,
            ),
          );
        } catch (_) {
          // Abaikan jika mini-map belum terpasang
        }
      }

      if (isRouteActive && _osmDestination != null) {
        unawaited(_fetchOsmRoute(newPosition, _osmDestination!));
      }

      final bool shouldReverseViaOsm = _lastNominatimReverseAt == null ||
          DateTime.now().difference(_lastNominatimReverseAt!).inSeconds >= 15 ||
          (_lastNominatimReversePos != null &&
              Geolocator.distanceBetween(
                    _lastNominatimReversePos!.latitude,
                    _lastNominatimReversePos!.longitude,
                    position.latitude,
                    position.longitude,
                  ) >=
                  25.0);

      if (shouldReverseViaOsm) {
        _lastNominatimReverseAt = DateTime.now();
        _lastNominatimReversePos = newPosition;
        final osmLocation = await _fetchOsmReverseGeocode(
          position.latitude,
          position.longitude,
        );
        if (osmLocation != null && mounted) {
          setState(() {
            _currentAddress = osmLocation.full;
            _currentCity = osmLocation.city;
            _currentDistrict = osmLocation.district;
          });
          return;
        }
      }

      try {
        final placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemarks.isNotEmpty && mounted) {
          final placemark = placemarks.first;
          final district = (placemark.subLocality ?? '').trim().isNotEmpty
              ? placemark.subLocality!.trim()
              : (placemark.locality ?? '').trim().isNotEmpty
                  ? placemark.locality!.trim()
                  : '-';
          final city = (placemark.subAdministrativeArea ?? '').trim().isNotEmpty
              ? placemark.subAdministrativeArea!.trim()
              : (placemark.locality ?? '').trim().isNotEmpty
                  ? placemark.locality!.trim()
                  : (placemark.administrativeArea ?? '').trim().isNotEmpty
                      ? placemark.administrativeArea!.trim()
                      : 'Lokasi terdeteksi';
          setState(() {
            _currentCity = city;
            _currentDistrict = district;
            _currentAddress = [city, if (district != '-') district].join(', ');
          });
        } else if (mounted) {
          setState(() {
            _currentCity = 'Lokasi tidak ditemukan';
            _currentDistrict = '-';
            _currentAddress = 'Lokasi tidak ditemukan';
          });
        }
      } catch (_) {
        if (mounted && _currentAddress == 'Mencari lokasi...') {
          setState(() {
            _currentCity = 'Gagal mendapatkan lokasi';
            _currentDistrict = '-';
            _currentAddress = 'Gagal mendapatkan lokasi';
          });
        }
      }
    }

    try {
      final initialPos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      await handlePositionUpdate(initialPos);
    } catch (_) {
      // Lanjutkan dengan stream GPS real-time
    }

    _positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 2,
      ),
    ).listen(handlePositionUpdate);
  }

  Future<({String city, String district, String full})?> _fetchOsmReverseGeocode(
    double lat,
    double lon,
  ) async {
    final client = HttpClient();
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': lat.toStringAsFixed(6),
        'lon': lon.toStringAsFixed(6),
        'zoom': '18',
        'addressdetails': '1',
        'accept-language': 'id',
      });
      final request = await client.getUrl(uri).timeout(
            const Duration(seconds: 6),
          );
      request.headers.set('User-Agent', 'MefbySmartLock/1.0 (com.example.myapp)');
      final response = await request.close().timeout(
            const Duration(seconds: 6),
          );
      if (response.statusCode != 200) return null;
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final address = decoded['address'];
        final displayName = decoded['display_name'];
        final displayParts = displayName is String
            ? displayName
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList()
            : <String>[];

        if (address is Map<String, dynamic>) {
          String pickFirst(List<String> keys) {
            for (final key in keys) {
              final value = address[key];
              if (value is String && value.trim().isNotEmpty) {
                return value.trim();
              }
            }
            return '';
          }

          final city = pickFirst(const [
            'city',
            'county',
            'regency',
            'state_district',
            'town',
            'municipality',
            'state',
          ]);
          String district = pickFirst(const [
            'city_district',
            'subdistrict',
            'district',
            'municipality',
            'suburb',
            'village',
            'hamlet',
            'quarter',
            'neighbourhood',
            'locality',
            'road',
          ]);
          if (district.isEmpty && address['county'] != null && address['town'] is String) {
            district = (address['town'] as String).trim();
          }

          final resolvedCity = city.isNotEmpty
              ? city
              : (displayParts.length > 1
                  ? displayParts[1]
                  : (displayParts.isNotEmpty ? displayParts[0] : 'Lokasi Terdeteksi'));

          if (district.isEmpty && displayParts.isNotEmpty) {
            final state = (address['state'] as String?)?.trim().toLowerCase();
            final country = (address['country'] as String?)?.trim().toLowerCase();
            final postcode = (address['postcode'] as String?)?.trim();
            final cityLower = resolvedCity.toLowerCase();
            for (final part in displayParts) {
              final lower = part.toLowerCase();
              if (lower == cityLower || lower == state || lower == country) continue;
              if (postcode != null && part == postcode) continue;
              if (RegExp(r'^\d{5}$').hasMatch(part)) continue;
              district = part;
              break;
            }
          }

          final resolvedDistrict = district.isNotEmpty
              ? district
              : (resolvedCity != 'Lokasi Terdeteksi'
                  ? 'Kec. $resolvedCity'
                  : 'Randukuning');
          final full = resolvedDistrict.toLowerCase() == resolvedCity.toLowerCase()
              ? resolvedCity
              : '$resolvedDistrict, $resolvedCity';
          return (city: resolvedCity, district: resolvedDistrict, full: full);
        }
        if (displayParts.isNotEmpty) {
          final city = displayParts.length > 1 ? displayParts[1] : displayParts[0];
          final district = displayParts.length > 1 ? displayParts[0] : 'Kec. $city';
          return (
            city: city,
            district: district,
            full: district == city ? city : '$district, $city',
          );
        }
      }
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
    return null;
  }

  Future<void> _searchOsmPlaces(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _osmSearchResults = [];
        _isSearchingOsm = false;
      });
      return;
    }
    setState(() => _isSearchingOsm = true);
    final client = HttpClient();
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'q': trimmed,
        'limit': '5',
        'accept-language': 'id',
      });
      final request = await client.getUrl(uri).timeout(
            const Duration(seconds: 8),
          );
      request.headers.set('User-Agent', 'MefbySmartLock/1.0 (com.example.myapp)');
      final response = await request.close().timeout(
            const Duration(seconds: 8),
          );
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final decoded = jsonDecode(body);
        if (decoded is List && mounted) {
          final results = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          setState(() {
            _osmSearchResults = results;
          });
        }
      }
    } catch (_) {
      // Abaikan error jaringan pencarian OSM
    } finally {
      client.close(force: true);
      if (mounted) {
        setState(() => _isSearchingOsm = false);
      }
    }
  }

  Future<void> _fetchOsmRoute(
    latlong.LatLng start,
    latlong.LatLng end,
  ) async {
    if (mounted) {
      setState(() => _isLoadingOsmRoute = true);
    }
    final client = HttpClient();
    try {
      final path =
          '/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}';
      final uri = Uri.https('router.project-osrm.org', path, {
        'overview': 'full',
        'geometries': 'geojson',
      });
      final request = await client.getUrl(uri).timeout(
            const Duration(seconds: 8),
          );
      request.headers.set('User-Agent', 'MefbySmartLock/1.0 (com.example.myapp)');
      final response = await request.close().timeout(
            const Duration(seconds: 8),
          );
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) {
          final routes = decoded['routes'];
          if (routes is List && routes.isNotEmpty) {
            final firstRoute = routes.first as Map<String, dynamic>;
            final geometry = firstRoute['geometry'] as Map<String, dynamic>?;
            final coords = geometry?['coordinates'] as List?;
            final double distMeters =
                (firstRoute['distance'] as num?)?.toDouble() ?? 0.0;
            final double durationSec =
                (firstRoute['duration'] as num?)?.toDouble() ?? 0.0;

            if (coords != null && mounted) {
              final points = <latlong.LatLng>[];
              for (final c in coords) {
                if (c is List && c.length >= 2) {
                  final lon = (c[0] as num).toDouble();
                  final lat = (c[1] as num).toDouble();
                  points.add(latlong.LatLng(lat, lon));
                }
              }
              final distLabel = distMeters < 1000
                  ? '${distMeters.round()} m'
                  : '${(distMeters / 1000).toStringAsFixed(1)} km';
              final mins = math.max(1, (durationSec / 60).round());
              setState(() {
                _osmRoutePoints = points;
                _osmRouteSummary = 'OSRM · $distLabel · $mins mnt';
              });
              return;
            }
          }
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _osmRoutePoints = [start, end];
          _osmRouteSummary = 'Garis lurus (OSRM offline)';
        });
      }
    } finally {
      client.close(force: true);
      if (mounted) {
        setState(() => _isLoadingOsmRoute = false);
      }
    }
  }

  String _todayTripPrefKey() {
    final now = DateTime.now();
    return 'dailyTripKm_${now.year}_${now.month}_${now.day}';
  }

  Future<void> _saveDailyTripKm(double km) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_todayTripPrefKey(), km);
  }

  Future<void> _loadButtonStates() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      isRelayOn = prefs.getBool('isRelayOn') ?? false;
      isLocked = prefs.getBool('isLocked') ?? true;
      _localDailyTripKm = prefs.getDouble(_todayTripPrefKey()) ?? 0.0;
    });
  }

  Future<void> _saveButtonState(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  void _vibrateInstan() {
    HapticFeedback.lightImpact();
  }

  /// Alarm logic preserved from repo:
  /// Publish 'TRIGGER' to 'iot/alarm' and blink bell indicator 30 cycles.
  Future<void> _triggerAlarmAnimation() async {
    if (isAlarmAnimating) return;

    final mqttService = Provider.of<MQTTService>(context, listen: false);
    mqttService.publish('iot/alarm', 'TRIGGER');

    for (int i = 0; i < 30; i++) {
      if (!mounted) return;
      setState(() {
        isAlarmAnimating = true;
        isAlarmOn = true;
        _unitStatusText = 'ALARM';
      });
      await Future.delayed(const Duration(milliseconds: 600));

      if (!mounted) return;
      setState(() => isAlarmOn = false);
      await Future.delayed(const Duration(milliseconds: 100));
    }

    if (!mounted) return;
    setState(() {
      isAlarmOn = false;
      isAlarmAnimating = false;
    });
  }

  void _applyImmersiveFullscreen() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _triggerSeatImagePreview() {
    _seatImageTimer?.cancel();
    _fuelImageTimer?.cancel();
    setState(() {
      _showFuelImage = false;
      _showSeatImage = true;
    });
    _seatImageTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _showSeatImage = false);
    });
  }

  void _triggerFuelImagePreview() {
    _fuelImageTimer?.cancel();
    _seatImageTimer?.cancel();
    setState(() {
      _showSeatImage = false;
      _showFuelImage = true;
    });
    _fuelImageTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _showFuelImage = false);
    });
  }

  int _resolveVehicleImageIndex() {
    if (isAlarmOn) {
      return 4; // assets/images/alarm.png
    }
    if (isRelayOn) {
      return 1; // assets/images/on.png
    }
    if (_showSeatImage) {
      return 2; // assets/images/seat.png
    }
    if (_showFuelImage) {
      return 3; // assets/images/fuel.png
    }
    return 0; // assets/images/off.png
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_assetsPrecached) {
      _assetsPrecached = true;
      for (final assetPath in const [
        'assets/images/off.png',
        'assets/images/on.png',
        'assets/images/seat.png',
        'assets/images/fuel.png',
        'assets/images/alarm.png',
      ]) {
        precacheImage(AssetImage(assetPath), context);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _applyImmersiveFullscreen();
    }
  }

  void _triggerStarterSlideAnimation() {
    if (_starterSlideController.isAnimating) return;
    _starterSlideController.forward(from: 0.0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vehicleInfoTimer?.cancel();
    _seatImageTimer?.cancel();
    _fuelImageTimer?.cancel();
    _starterSlideController.dispose();
    _hudPulseController.dispose();
    _positionStream?.cancel();
    _osmSearchController.dispose();
    _mapController.dispose();
    _miniMapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mqttService = Provider.of<MQTTService>(context);
    final bool isDeviceOffline = !mqttService.isDeviceOnline;

    return Scaffold(
      backgroundColor: const Color(0xFF161719),
      body: IndexedStack(
        index: _selectedNavIndex,
        children: [
          _buildDashboardTab(context, mqttService, isDeviceOffline),
          _buildMapTab(context, mqttService),
          _buildTelemetryTab(context, mqttService, isDeviceOffline),
          _buildSettingsTab(context, mqttService),
        ],
      ),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  Widget _buildDashboardTab(
    BuildContext context,
    MQTTService mqttService,
    bool isDeviceOffline,
  ) {
    return Column(
      children: [
        _buildTopHeader(context, mqttService, isDeviceOffline),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double h = constraints.maxHeight;
              final double w = constraints.maxWidth;
              final double gap = (h * 0.018).clamp(10.0, 18.0);
              final double bottomPad = (h * 0.022).clamp(12.0, 22.0);
              final double socPadV = (h * 0.022).clamp(12.0, 18.0);
              final double controlBarHeight = (h * 0.095).clamp(58.0, 72.0);
              final double featureCardHeight = (h * 0.195).clamp(112.0, 152.0);
              final double reservedLowerHeight = 20.0 +
                  gap +
                  (socPadV * 2 + 44.0) +
                  gap +
                  controlBarHeight +
                  gap +
                  featureCardHeight +
                  bottomPad;
              final double heroHeight =
                  (h - reservedLowerHeight).clamp(240.0, 440.0);

              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: h),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeroSection(
                        mqttService,
                        isDeviceOffline,
                        heroHeight: heroHeight,
                        viewportWidth: w,
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isDeviceOffline
                                  ? 'ESP32 OFFLINE'
                                  : (_unitStatusText ??
                                      (isRelayOn ? 'ON' : 'OFF')),
                              style: TextStyle(
                                color: isDeviceOffline
                                    ? const Color(0xFFFF7675)
                                    : const Color(0xFFD4D6D9),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                letterSpacing: 0.1,
                              ),
                            ),
                            SizedBox(height: gap),
                            _buildStateOfChargeCard(
                              mqttService,
                              verticalPad: socPadV,
                            ),
                            SizedBox(height: gap),
                            _buildUnitControlBar(
                              mqttService,
                              isDeviceOffline,
                              height: controlBarHeight,
                            ),
                            SizedBox(height: gap),
                            _buildFeatureCardsRow(
                              mqttService,
                              cardHeight: featureCardHeight,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTopHeader(
    BuildContext context,
    MQTTService mqttService,
    bool isDeviceOffline,
  ) {
    final double topInset = MediaQuery.paddingOf(context).top;
    final bool alarmDisabled = isAlarmAnimating || isDeviceOffline;

    return Container(
      padding: EdgeInsets.only(
        top: topInset > 0 ? topInset + 6 : 12,
        left: 16,
        right: 16,
        bottom: 10,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF3A3C3E),
        border: Border(
          bottom: BorderSide(color: Color(0xFF2B2D2F), width: 0.5),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top-left Bell icon wired directly to Alarm MQTT logic
          Opacity(
            opacity: alarmDisabled && !isAlarmOn ? 0.4 : 1.0,
            child: IconButton(
              tooltip: 'Trigger Alarm (iot/alarm)',
              onPressed: alarmDisabled
                  ? null
                  : () {
                      _vibrateInstan();
                      _triggerAlarmAnimation();
                    },
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: Icon(
                isAlarmOn
                    ? Icons.notifications_active
                    : Icons.notifications_none_outlined,
                color: isAlarmOn ? const Color(0xFFFF7675) : Colors.white,
                size: 24,
              ),
            ),
          ),

          // Center vehicle title (alternates Aerox 155 VVA / W 3601 QY like repo)
          GestureDetector(
            onTap: () {
              setState(() {
                _vehicleLabelIndex = (_vehicleLabelIndex + 1) % 2;
              });
            },
            child: Text(
              _vehicleLabelIndex == 0 ? 'Aerox 155 VVA' : 'W 3601 QY',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
          ),

          // Open broker setup when disconnected; show unit status when connected.
          IconButton(
            tooltip: mqttService.isConnected
                ? 'Status Koneksi & Sistem'
                : 'Pengaturan koneksi MQTT',
            onPressed: () {
              if (!mqttService.isConnected) {
                setState(() => _selectedNavIndex = 3);
              } else {
                setState(() {
                  _unitStatusText =
                      mqttService.isDeviceOnline ? 'MQTT ONLINE' : 'ESP32 OFFLINE';
                });
              }
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: CustomPaint(
              size: const Size(22, 22),
              painter: _ProcessorChipIconPainter(
                color: mqttService.isDeviceOnline
                    ? Colors.white
                    : const Color(0xFFFF7675),
              ),
            ),
          ),
        ],
      ),
    );
  }

  latlong.LatLng _effectiveEspPosition(MQTTService mqttService) {
    if (mqttService.espLatitude != null && mqttService.espLongitude != null) {
      return latlong.LatLng(
        mqttService.espLatitude!,
        mqttService.espLongitude!,
      );
    }
    return _defaultEspTestPosition;
  }

  double? _computeDistanceMeters(MQTTService mqttService) {
    if (_currentPosition == null) {
      return null;
    }
    final espPos = _effectiveEspPosition(mqttService);
    return Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      espPos.latitude,
      espPos.longitude,
    );
  }

  String _formatDistanceLabel(double? meters) {
    if (meters == null) return '-- m';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  Color _resolveRangeOutlineColor(double? meters) {
    if (meters == null) return Colors.white;
    if (meters <= 500) return Colors.white; // 0m - 500m: Putih
    if (meters < 1000) return const Color(0xFFFACC15); // 500m - 1km: Kuning
    return const Color(0xFFFF7675); // 1km ke atas: Merah
  }

  Color _resolveRangeTextColor(double? meters) {
    if (meters == null) return Colors.white;
    if (meters <= 500) return Colors.white; // 0m - 500m: Putih
    if (meters < 1000) return const Color(0xFFFACC15); // 500m - 1km: Kuning
    return const Color(0xFFFF7675); // 1km ke atas: Merah
  }

  Widget _buildHeroSection(
    MQTTService mqttService,
    bool isDeviceOffline, {
    required double heroHeight,
    required double viewportWidth,
  }) {
    final List<String> heroLines = isAlarmAnimating
        ? const ['ALARM', 'ACTIVE']
        : isDeviceOffline
            ? const ['UNIT', 'OFFLINE']
            : _showSeatImage
                ? const ['STORE', 'YOUR', 'ITEMS']
                : _showFuelImage
                    ? const ['READY', 'TO', 'REFUEL']
                    : isRelayOn
                        ? const ['READY', 'TO GO']
                        : isLocked
                            ? const ['UNLOCK', 'YOUR', 'BIKE']
                            : const ['ALL', 'GOOD'];

    final double headlineSize = (heroHeight * 0.165).clamp(44.0, 56.0);
    final double bikeWidth = (viewportWidth * 0.98).clamp(300.0, 450.0);
    final double bikeHeight = (heroHeight * 0.78).clamp(196.0, 324.0);
    final double? distanceMeters = _computeDistanceMeters(mqttService);
    final String distanceLabel = _formatDistanceLabel(distanceMeters);
    final Color rangeOutlineColor = _resolveRangeOutlineColor(distanceMeters);
    final Color rangeTextColor = _resolveRangeTextColor(distanceMeters);
    final double dailyTripKm = mqttService.espDailyTripKm ?? _localDailyTripKm;
    final String dailyTripLabel = '${dailyTripKm.toStringAsFixed(1)} km';

    return Container(
      height: heroHeight,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF4D4F51),
            Color(0xFF3A3C3E),
            Color(0xFF232527),
            Color(0xFF161719),
          ],
          stops: [0.0, 0.35, 0.78, 1.0],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          // Giant stacked display headline behind vehicle render layer
          Positioned(
            top: 16,
            left: 16,
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final line in heroLines)
                    Text(
                      line,
                      softWrap: false,
                      style: GoogleFonts.plusJakartaSans(
                        color: isAlarmOn
                            ? const Color(0xFFFF7675)
                            : Colors.white,
                        fontSize: headlineSize,
                        fontWeight: FontWeight.w800,
                        height: 0.92,
                        letterSpacing: -1.4,
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Top-right real-time Telemetry HUD (pure display only, non-clickable, no popup)
          Positioned(
            top: 14,
            right: 10,
            child: IgnorePointer(
              child: Builder(
                builder: (context) {
                  // APP untuk MQTT App, BIKE untuk MQTT ESP32
                  final bool appSignalHealthy = mqttService.isConnected;
                  final bool bikeSignalHealthy = mqttService.isDeviceOnline;

                  return SizedBox(
                    width: 174,
                    height: 90,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Sleek horizontal circuit with tall NE hairpin & 2 pulsing dots
                        Positioned.fill(
                          child: AnimatedBuilder(
                            animation: _hudPulseController,
                            builder: (context, _) {
                              return CustomPaint(
                                painter: _CircuitTrackPainter(
                                  pulse: _hudPulseController.value,
                                  trackGlowColor: rangeOutlineColor,
                                  appDotColor: appSignalHealthy
                                      ? rangeOutlineColor
                                      : const Color(0xFFFF7675),
                                  bikeDotColor: bikeSignalHealthy
                                      ? rangeOutlineColor
                                      : const Color(0xFFFF7675),
                                  distanceMeters: distanceMeters,
                                ),
                              );
                            },
                          ),
                        ),

                        // Top-left side-by-side telemetry: RANGE & DAILY
                        Positioned(
                          top: 6,
                          left: 10,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'RANGE:',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: distanceMeters != null &&
                                              distanceMeters >= 1000
                                          ? rangeTextColor
                                          : const Color(0xFFB4B8BE),
                                      fontSize: 8,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.35,
                                      height: 1.0,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    distanceLabel,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: rangeTextColor,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      height: 1.05,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'DAILY:',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: const Color(0xFFB4B8BE),
                                      fontSize: 8,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.35,
                                      height: 1.0,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    dailyTripLabel,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      height: 1.05,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Bottom-right inline MQTT link row shifted slightly left from edge
                        Positioned(
                          bottom: 0,
                          right: 16,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                'MQTT',
                                style: GoogleFonts.plusJakartaSans(
                                  color: const Color(0xFFB4B8BE),
                                  fontSize: 8,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.3,
                                ),
                              ),
                              const SizedBox(width: 4),
                              CustomPaint(
                                size: const Size(11, 9),
                                painter: _MiniSignalBarsPainter(
                                  active: appSignalHealthy,
                                  activeColor: const Color(0xFF60A5FA),
                                ),
                              ),
                              const SizedBox(width: 2.5),
                              Text(
                                'APP',
                                style: GoogleFonts.plusJakartaSans(
                                  color: appSignalHealthy
                                      ? Colors.white
                                      : const Color(0xFFFF7675),
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 3),
                                child: Text(
                                  '/',
                                  style: TextStyle(
                                    color: Color(0xFF8C8F94),
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              CustomPaint(
                                size: const Size(11, 9),
                                painter: _MiniSignalBarsPainter(
                                  active: bikeSignalHealthy,
                                  activeColor: const Color(0xFF60A5FA),
                                ),
                              ),
                              const SizedBox(width: 2.5),
                              Text(
                                'BIKE',
                                style: GoogleFonts.plusJakartaSans(
                                  color: bikeSignalHealthy
                                      ? Colors.white
                                      : const Color(0xFFFF7675),
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),

          // Dynamic state-driven motorcycle PNG (off, on, seat, fuel, alarm)
          // IndexedStack keeps all 5 decoded textures live for zero-lag sync with ALARM ACTIVE text
          Positioned(
            right: -4,
            bottom: 4,
            width: bikeWidth,
            height: bikeHeight,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _starterSlideController,
                builder: (context, child) {
                  final double dx = _starterSlideFactor.value * viewportWidth;
                  return Opacity(
                    opacity: _starterOpacityFactor.value,
                    child: Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    ),
                  );
                },
                child: AnimatedOpacity(
                  opacity: (isLocked &&
                          !isAlarmAnimating &&
                          !isRelayOn &&
                          !_showSeatImage &&
                          !_showFuelImage)
                      ? 0.45
                      : 1.0,
                  duration: const Duration(milliseconds: 220),
                  child: IndexedStack(
                    index: _resolveVehicleImageIndex(),
                    sizing: StackFit.expand,
                  children: [
                    for (final path in const [
                      'assets/images/off.png',
                      'assets/images/on.png',
                      'assets/images/seat.png',
                      'assets/images/fuel.png',
                      'assets/images/alarm.png',
                    ])
                      Image.asset(
                        path,
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomRight,
                        gaplessPlayback: true,
                        errorBuilder: (context, error, stackTrace) {
                          return CustomPaint(
                            size: Size(bikeWidth, bikeHeight),
                            painter: _ElectricSuvVectorPainter(
                              headlightsOn: isRelayOn || isStartActive,
                              alarmActive: isAlarmOn,
                            ),
                          );
                        },
                      ),
                  ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStateOfChargeCard(
    MQTTService mqttService, {
    double verticalPad = 15,
  }) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, verticalPad, 16, verticalPad - 2),
      decoration: BoxDecoration(
        color: const Color(0xFF252729),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: 0.85,
              minHeight: 3.5,
              backgroundColor: const Color(0xFF3E4042),
              valueColor: AlwaysStoppedAnimation<Color>(
                mqttService.isDeviceOnline
                    ? Colors.white
                    : const Color(0xFF8C8F94),
              ),
            ),
          ),
          SizedBox(height: verticalPad - 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  CustomPaint(
                    size: const Size(22, 16),
                    painter: _BatteryPackIconPainter(color: Colors.white70),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'State of Charge',
                    style: TextStyle(
                      color: Color(0xFFE5E7EB),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  children: [
                    TextSpan(
                      text: '85',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text: ' %  ',
                      style: TextStyle(
                        color: Color(0xFFD1D3D6),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    TextSpan(
                      text: '/  ',
                      style: TextStyle(
                        color: Color(0xFF8C8F94),
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    TextSpan(
                      text: '12.8',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text: ' V',
                      style: TextStyle(
                        color: Color(0xFFD1D3D6),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Five-button unit control bar directly below State of Charge.
  /// Order from left to right:
  /// 1. Lock / Unlock (iot/lock)
  /// 2. Seat          (iot/seat - hold/tapDown)
  /// 3. Starter       (iot/starter - hold/tapDown + 500ms vibration)
  /// 4. Fuel          (iot/fuel - hold/tapDown)
  /// 5. On / Off      (iot/power - toggle relay)
  Widget _buildUnitControlBar(
    MQTTService mqttService,
    bool isDeviceOffline, {
    double height = 62,
  }) {
    final bool lockDisabled = isRelayOn || isDeviceOffline;
    final bool seatDisabled = isRelayOn || isDeviceOffline;
    final bool starterDisabled = !isRelayOn || isDeviceOffline;
    final bool fuelDisabled = isRelayOn || isDeviceOffline;
    final bool powerDisabled = isLocked || isDeviceOffline;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF252729),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          // 1. Lock / Unlock (toggle)
          Expanded(
            child: _UnitTapControlButton(
              tooltip: isLocked ? 'Unlock (iot/lock)' : 'Lock (iot/lock)',
              height: height,
              isDisabled: lockDisabled,
              isActive: !isLocked,
              onTap: () {
                if (!isRelayOn && !isDeviceOffline) {
                  _vibrateInstan();
                  final newState = !isLocked;
                  mqttService.publish(
                    'iot/lock',
                    newState ? 'LOCKED' : 'UNLOCK',
                  );
                  setState(() {
                    isLocked = newState;
                    _unitStatusText = newState ? 'LOCKED' : 'UNLOCKED';
                  });
                  _saveButtonState('isLocked', newState);
                }
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _LockToggleIconPainter(
                  isLocked: isLocked,
                  color: isLocked ? Colors.white : const Color(0xFF60A5FA),
                ),
              ),
            ),
          ),

          // 2. Seat (hold trigger matching repo)
          Expanded(
            child: _UnitHoldControlButton(
              tooltip: 'Buka Jok (iot/seat)',
              height: height,
              isDisabled: seatDisabled,
              isActive: isSeatActive,
              onHoldChanged: (val) {
                if (!isRelayOn && !isDeviceOffline) {
                  if (val) {
                    _vibrateInstan();
                    mqttService.publish('iot/seat', 'TRIGGER');
                    _triggerSeatImagePreview();
                  }
                  setState(() {
                    isSeatActive = val;
                    if (val) _unitStatusText = 'SEAT';
                  });
                }
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _SeatIconPainter(
                  color: isSeatActive ? const Color(0xFFFF7675) : Colors.white,
                ),
              ),
            ),
          ),

          // 3. Starter (hold trigger + 500ms vibration, requires relay ON)
          Expanded(
            child: _UnitHoldControlButton(
              tooltip: 'Starter Mesin (iot/starter)',
              height: height,
              isDisabled: starterDisabled,
              isActive: isStartActive,
              onHoldChanged: (val) {
                if (isRelayOn && !isDeviceOffline) {
                  if (val) {
                    Vibration.vibrate(duration: 500);
                    mqttService.publish('iot/starter', 'TRIGGER');
                    _triggerStarterSlideAnimation();
                  }
                  setState(() {
                    isStartActive = val;
                    if (val) _unitStatusText = 'STARTER';
                  });
                }
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _StarterIconPainter(
                  color:
                      isStartActive ? const Color(0xFF60A5FA) : Colors.white,
                ),
              ),
            ),
          ),

          // 4. Fuel (hold trigger matching repo)
          Expanded(
            child: _UnitHoldControlButton(
              tooltip: 'Buka Tangki BBM (iot/fuel)',
              height: height,
              isDisabled: fuelDisabled,
              isActive: isFuelActive,
              onHoldChanged: (val) {
                if (!isRelayOn && !isDeviceOffline) {
                  if (val) {
                    _vibrateInstan();
                    mqttService.publish('iot/fuel', 'TRIGGER');
                    _triggerFuelImagePreview();
                  }
                  setState(() {
                    isFuelActive = val;
                    if (val) _unitStatusText = 'FUEL';
                  });
                }
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _FuelIconPainter(
                  color: isFuelActive ? const Color(0xFFFF7675) : Colors.white,
                ),
              ),
            ),
          ),

          // 5. On / Off (toggle relay, requires UNLOCKED)
          Expanded(
            child: _UnitTapControlButton(
              tooltip: isRelayOn
                  ? 'Matikan Unit (iot/power)'
                  : 'Nyalakan Unit (iot/power)',
              height: height,
              isDisabled: powerDisabled,
              isActive: isRelayOn,
              onTap: () {
                if (!isLocked && !isDeviceOffline) {
                  _vibrateInstan();
                  final newState = !isRelayOn;
                  mqttService.publish('iot/power', newState ? 'ON' : 'OFF');
                  if (newState) {
                    _seatImageTimer?.cancel();
                    _fuelImageTimer?.cancel();
                  } else {
                    _starterSlideController.reset();
                  }
                  setState(() {
                    isRelayOn = newState;
                    _unitStatusText = newState ? 'ON' : 'OFF';
                    if (newState) {
                      _showSeatImage = false;
                      _showFuelImage = false;
                    }
                  });
                  _saveButtonState('isRelayOn', newState);
                }
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _PowerOnOffIconPainter(
                  color: isRelayOn ? const Color(0xFF60A5FA) : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureCardsRow(
    MQTTService mqttService, {
    double cardHeight = 124,
  }) {
    final espPosition = _effectiveEspPosition(mqttService);
    final latlong.LatLng miniCenter = _currentPosition != null
        ? latlong.LatLng(
            (_currentPosition!.latitude + espPosition.latitude) / 2,
            (_currentPosition!.longitude + espPosition.longitude) / 2,
          )
        : espPosition;

    return Row(
      children: [
        Expanded(
          child: _FeatureTileCard(
            height: cardHeight,
            onTap: () => setState(() => _selectedNavIndex = 1),
            backgroundLayer: FlutterMap(
              mapController: _miniMapController,
              options: MapOptions(
                initialCenter: miniCenter,
                initialZoom: 15.0,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.none,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
                  subdomains: const <String>['a', 'b', 'c'],
                  userAgentPackageName: 'com.example.myapp',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      width: 34,
                      height: 34,
                      point: espPosition,
                      child: _GoogleRadarMapDot(
                        pulseAnimation: _hudPulseController,
                        color: const Color(0xFFFF5252),
                        icon: Icons.two_wheeler,
                        dotSize: 18,
                        haloSize: 34,
                        iconSize: 11,
                      ),
                    ),
                    if (_currentPosition != null)
                      Marker(
                        width: 34,
                        height: 34,
                        point: _currentPosition!,
                        child: _GoogleRadarMapDot(
                          pulseAnimation: _hudPulseController,
                          color: const Color(0xFF3B82F6),
                          icon: Icons.person,
                          dotSize: 18,
                          haloSize: 34,
                          iconSize: 11,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            icon: CustomPaint(
              size: const Size(26, 22),
              painter: _VehicleFinderIconPainter(color: Colors.white),
            ),
            title: 'Vehicle Finder',
            subtitle: '$_currentCity\n$_currentDistrict',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _FeatureTileCard(
            height: cardHeight,
            onTap: () => setState(() => _selectedNavIndex = 2),
            icon: CustomPaint(
              size: const Size(26, 22),
              painter: _RemoteCamerasIconPainter(color: Colors.white),
            ),
            title: 'Unit Telemetry',
            subtitle:
                'APP: ${mqttService.isConnected ? "Connected" : "Offline"}\nESP: ${mqttService.isDeviceOnline ? "Online" : "Offline"}',
          ),
        ),
      ],
    );
  }

  /// Live GPS Map Tab using FlutterMap + OpenStreetMap API (Tiles, Nominatim, OSRM)
  Widget _buildMapTab(BuildContext context, MQTTService mqttService) {
    final latlong.LatLng espPosition = _effectiveEspPosition(mqttService);
    final latlong.LatLng fallbackCenter = _currentPosition ?? espPosition;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: fallbackCenter,
            initialZoom: 17.0,
            onPositionChanged: (position, hasGesture) {
              if (hasGesture) {
                setState(() => _isMapFollowing = false);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: _useOsmStandardTiles
                  ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
                  : 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
              subdomains: const <String>['a', 'b', 'c'],
              userAgentPackageName: 'com.example.myapp',
            ),
            if (isRouteActive && _osmRoutePoints.isNotEmpty)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _osmRoutePoints,
                    strokeWidth: 4.5,
                    color: const Color(0xFF60A5FA),
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                if (_currentPosition != null)
                  Marker(
                    width: 56.0,
                    height: 56.0,
                    point: _currentPosition!,
                    child: _GoogleRadarMapDot(
                      pulseAnimation: _hudPulseController,
                      color: const Color(0xFF3B82F6),
                      icon: Icons.person,
                      dotSize: 28,
                      haloSize: 54,
                      iconSize: 16,
                    ),
                  ),
                Marker(
                  width: 56.0,
                  height: 56.0,
                  point: espPosition,
                  child: _GoogleRadarMapDot(
                    pulseAnimation: _hudPulseController,
                    color: const Color(0xFFFF5252),
                    icon: Icons.two_wheeler,
                    dotSize: 28,
                    haloSize: 54,
                    iconSize: 16,
                  ),
                ),
                if (_osmDestination != null)
                  Marker(
                    width: 48.0,
                    height: 48.0,
                    point: _osmDestination!,
                    child: const Icon(
                      Icons.flag_rounded,
                      color: Color(0xFFFACC15),
                      size: 32,
                    ),
                  ),
              ],
            ),
          ],
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF252729).withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.my_location,
                            color: Color(0xFF60A5FA),
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _currentAddress,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () {
                              setState(() {
                                _useOsmStandardTiles = !_useOsmStandardTiles;
                              });
                            },
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF161719),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _useOsmStandardTiles ? 'OSM' : 'DARK',
                                style: const TextStyle(
                                  color: Color(0xFF60A5FA),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 36,
                              child: TextField(
                                controller: _osmSearchController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                                textInputAction: TextInputAction.search,
                                onSubmitted: _searchOsmPlaces,
                                decoration: InputDecoration(
                                  hintText: 'Find location',
                                  hintStyle: const TextStyle(
                                    color: Color(0xFF8C8F94),
                                    fontSize: 12,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFF161719),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(4),
                                    borderSide: BorderSide.none,
                                  ),
                                  suffixIcon: _isSearchingOsm
                                      ? const Padding(
                                          padding: EdgeInsets.all(10),
                                          child: SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 1.8,
                                              color: Color(0xFF60A5FA),
                                            ),
                                          ),
                                        )
                                      : IconButton(
                                          icon: const Icon(
                                            Icons.search,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                          onPressed: () => _searchOsmPlaces(
                                            _osmSearchController.text,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_osmRouteSummary != null && isRouteActive) ...[
                        const SizedBox(height: 6),
                        Text(
                          _isLoadingOsmRoute
                              ? 'Menghitung rute OpenStreetMap...'
                              : '${_osmDestinationName ?? "Unit ESP32"} · $_osmRouteSummary',
                          style: const TextStyle(
                            color: Color(0xFF60A5FA),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (_osmSearchResults.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 190),
                    decoration: BoxDecoration(
                      color: const Color(0xFF252729).withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _osmSearchResults.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        color: Color(0xFF353739),
                      ),
                      itemBuilder: (context, index) {
                        final item = _osmSearchResults[index];
                        final name =
                            (item['display_name'] as String?) ?? 'Lokasi OSM';
                        final lat = double.tryParse('${item['lat']}');
                        final lon = double.tryParse('${item['lon']}');
                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.place_outlined,
                            color: Color(0xFF60A5FA),
                            size: 18,
                          ),
                          title: Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                            ),
                          ),
                          onTap: () {
                            if (lat != null && lon != null) {
                              final target = latlong.LatLng(lat, lon);
                              FocusScope.of(context).unfocus();
                              setState(() {
                                _isMapFollowing = false;
                                _osmDestination = target;
                                _osmDestinationName =
                                    name.split(',').first.trim();
                                _osmSearchResults = [];
                                isRouteActive = true;
                              });
                              _mapController.move(target, 16.0);
                              final origin = _currentPosition ?? fallbackCenter;
                              unawaited(_fetchOsmRoute(origin, target));
                            }
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 24,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildMapActionBtn(Icons.my_location_rounded, isFocusActive, () {
                setState(() {
                  isFocusActive = true;
                  _isMapFollowing = true;
                });
                final target = _currentPosition ?? espPosition;
                _mapController.move(target, 17.0);
                Future.delayed(
                  const Duration(milliseconds: 200),
                  () => mounted ? setState(() => isFocusActive = false) : null,
                );
              }),
              const SizedBox(width: 16),
              _buildMapActionBtn(Icons.map_rounded, isRouteActive, () {
                final nextRoute = !isRouteActive;
                setState(() {
                  isRouteActive = nextRoute;
                  if (!nextRoute) {
                    _osmRoutePoints = [];
                    _osmRouteSummary = null;
                  }
                });
                if (nextRoute) {
                  final origin = _currentPosition ?? fallbackCenter;
                  final dest = _osmDestination ?? espPosition;
                  unawaited(_fetchOsmRoute(origin, dest));
                }
              }),
              const SizedBox(width: 16),
              _buildMapActionBtn(Icons.explore_rounded, isCompassActive, () {
                setState(() => isCompassActive = true);
                _mapController.rotate(0);
                Future.delayed(
                  const Duration(milliseconds: 200),
                  () => mounted ? setState(() => isCompassActive = false) : null,
                );
              }),
            ],
          ),
        ),
        Positioned(
          right: 12,
          bottom: 12,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_showMapCredit) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF252729).withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '© OpenStreetMap · CARTO Dark',
                    style: TextStyle(
                      color: Color(0xFFD1D3D6),
                      fontSize: 10,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              InkWell(
                onTap: () => setState(() => _showMapCredit = !_showMapCredit),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF252729).withValues(alpha: 0.88),
                    shape: BoxShape.circle,
                  ),
                  child: const Text(
                    'i',
                    style: TextStyle(
                      color: Color(0xFFD1D3D6),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMapActionBtn(
    IconData icon,
    bool active,
    VoidCallback onTap,
  ) {
    return Material(
      color: const Color(0xFF252729),
      borderRadius: BorderRadius.circular(25),
      elevation: 4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(25),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            icon,
            size: 20,
            color: active ? const Color(0xFF60A5FA) : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildTelemetryTab(
    BuildContext context,
    MQTTService mqttService,
    bool isDeviceOffline,
  ) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Unit Telemetry & MQTT Topics',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            _telemetryRow('Broker', mqttService.brokerDisplay),
            _telemetryRow('Protocol', mqttService.protocolDisplay),
            _telemetryRow('App Client ID', mqttService.activeClientId),
            _telemetryRow('ESP32 Client ID', MQTTService.esp32ClientId),
            _telemetryRow(
              'App Connection',
              mqttService.isConnected ? 'CONNECTED' : 'DISCONNECTED',
            ),
            _telemetryRow(
              'ESP32 Heartbeat',
              isDeviceOffline ? 'OFFLINE' : 'ONLINE',
            ),
            _telemetryRow('Last Status Payload', mqttService.statusPower),
            _telemetryRow('Lock State', isLocked ? 'LOCKED' : 'UNLOCK'),
            _telemetryRow('Relay Power', isRelayOn ? 'ON' : 'OFF'),
            _telemetryRow(
              'Jarak App - ESP32',
              _formatDistanceLabel(_computeDistanceMeters(mqttService)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _telemetryRow(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF252729),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFFD1D3D6), fontSize: 13),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTab(BuildContext context, MQTTService mqttService) {
    return MqttSetupPage(
      service: mqttService,
      onConnected: () {
        if (!mounted) return;
        setState(() {
          _selectedNavIndex = 0;
          _unitStatusText = 'MQTT ONLINE';
        });
      },
    );
  }

  Widget _buildBottomNavBar() {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xFF161719),
        border: Border(
          top: BorderSide(color: Color(0xFF232527), width: 0.5),
        ),
      ),
      child: SizedBox(
        height: 60,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _BottomNavItem(
              isSelected: _selectedNavIndex == 0,
              onTap: () => setState(() => _selectedNavIndex = 0),
              painter: _NavCarIconPainter(
                color: _selectedNavIndex == 0
                    ? Colors.white
                    : const Color(0xFF8C8F94),
              ),
            ),
            _BottomNavItem(
              isSelected: _selectedNavIndex == 1,
              onTap: () => setState(() => _selectedNavIndex = 1),
              painter: _NavMapIconPainter(
                color: _selectedNavIndex == 1
                    ? Colors.white
                    : const Color(0xFF8C8F94),
              ),
            ),
            _BottomNavItem(
              isSelected: _selectedNavIndex == 2,
              onTap: () => setState(() => _selectedNavIndex = 2),
              painter: _NavGlobeIconPainter(
                color: _selectedNavIndex == 2
                    ? Colors.white
                    : const Color(0xFF8C8F94),
              ),
            ),
            _BottomNavItem(
              isSelected: _selectedNavIndex == 3,
              onTap: () => setState(() => _selectedNavIndex = 3),
              painter: _NavProfileIconPainter(
                color: _selectedNavIndex == 3
                    ? Colors.white
                    : const Color(0xFF8C8F94),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnitTapControlButton extends StatelessWidget {
  const _UnitTapControlButton({
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.height = 62,
    this.isActive = false,
    this.isDisabled = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  final double height;
  final bool isActive;
  final bool isDisabled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: isDisabled ? 0.35 : 1.0,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isDisabled ? null : onTap,
            borderRadius: BorderRadius.circular(4),
            splashColor: Colors.white.withValues(alpha: 0.12),
            highlightColor: Colors.white.withValues(alpha: 0.06),
            child: SizedBox(
              height: height,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  child,
                  if (isActive && !isDisabled) ...[
                    const SizedBox(height: 5),
                    Container(
                      width: 14,
                      height: 2,
                      decoration: BoxDecoration(
                        color: const Color(0xFF60A5FA),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnitHoldControlButton extends StatelessWidget {
  const _UnitHoldControlButton({
    required this.child,
    required this.onHoldChanged,
    required this.tooltip,
    this.height = 62,
    this.isActive = false,
    this.isDisabled = false,
  });

  final Widget child;
  final ValueChanged<bool> onHoldChanged;
  final String tooltip;
  final double height;
  final bool isActive;
  final bool isDisabled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: isDisabled ? 0.35 : 1.0,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            if (!isDisabled) onHoldChanged(true);
          },
          onTapUp: (_) {
            if (!isDisabled) onHoldChanged(false);
          },
          onTapCancel: () {
            if (!isDisabled) onHoldChanged(false);
          },
          child: SizedBox(
            height: height,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                child,
                if (isActive && !isDisabled) ...[
                  const SizedBox(height: 5),
                  Container(
                    width: 14,
                    height: 2,
                    decoration: BoxDecoration(
                      color: const Color(0xFF60A5FA),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureTileCard extends StatelessWidget {
  const _FeatureTileCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.height = 124,
    this.backgroundLayer,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double height;
  final Widget? backgroundLayer;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF252729),
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              if (backgroundLayer != null) ...[
                Positioned.fill(
                  child: IgnorePointer(child: backgroundLayer!),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFF161719).withValues(alpha: 0.55),
                            const Color(0xFF161719).withValues(alpha: 0.35),
                            const Color(0xFF161719).withValues(alpha: 0.85),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    icon,
                    const Spacer(),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFD1D3D6),
                        fontSize: 12,
                        height: 1.32,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoogleRadarMapDot extends StatelessWidget {
  const _GoogleRadarMapDot({
    required this.pulseAnimation,
    required this.color,
    required this.icon,
    this.dotSize = 28,
    this.haloSize = 54,
    this.iconSize = 16,
  });

  final Animation<double> pulseAnimation;
  final Color color;
  final IconData icon;
  final double dotSize;
  final double haloSize;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulseAnimation,
      builder: (context, _) {
        final double t = pulseAnimation.value;
        final double pulseScale = 0.45 + (t * 0.9);
        final double pulseAlpha = (1.0 - t) * 0.6;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: haloSize,
              height: haloSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    color.withValues(alpha: 0.36),
                    color.withValues(alpha: 0.14),
                    color.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.58, 0.82],
                ),
              ),
            ),
            Transform.scale(
              scale: pulseScale,
              child: Container(
                width: haloSize,
                height: haloSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      color.withValues(alpha: pulseAlpha),
                      color.withValues(alpha: pulseAlpha * 0.35),
                      color.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.6, 0.82],
                  ),
                ),
              ),
            ),
            Container(
              width: dotSize,
              height: dotSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.85),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: iconSize,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.isSelected,
    required this.onTap,
    required this.painter,
  });

  final bool isSelected;
  final VoidCallback onTap;
  final CustomPainter painter;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                size: const Size(24, 22),
                painter: painter,
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: isSelected ? 18 : 0,
                height: 2.5,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Paint _strokePaint(Color color, [double strokeWidth = 1.6]) {
  return Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

class _LockToggleIconPainter extends CustomPainter {
  _LockToggleIconPainter({required this.isLocked, required this.color});
  final bool isLocked;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);
    final bodyRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 10, 16, 11.5),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(bodyRect, p);
    canvas.drawLine(const Offset(12, 14), const Offset(12, 17.5), p);

    final shackle = Path();
    if (isLocked) {
      shackle.moveTo(8, 10);
      shackle.lineTo(8, 7);
      shackle.arcToPoint(const Offset(16, 7), radius: const Radius.circular(4));
      shackle.lineTo(16, 10);
    } else {
      shackle.moveTo(8, 10);
      shackle.lineTo(8, 6.5);
      shackle.arcToPoint(
        const Offset(16, 5.2),
        radius: const Radius.circular(4.2),
      );
      shackle.lineTo(18.5, 6.5);
    }
    canvas.drawPath(shackle, p);
  }

  @override
  bool shouldRepaint(covariant _LockToggleIconPainter old) =>
      old.isLocked != isLocked || old.color != color;
}

class _SeatIconPainter extends CustomPainter {
  _SeatIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7.2, 2.2, 4.6, 3.6),
        const Radius.circular(1.6),
      ),
      p,
    );

    final seatPath = Path()
      ..moveTo(6.5, 7.2)
      ..lineTo(5.2, 17.0)
      ..quadraticBezierTo(5.0, 19.5, 7.6, 19.5)
      ..lineTo(18.5, 19.5)
      ..quadraticBezierTo(20.2, 19.5, 20.0, 17.8)
      ..quadraticBezierTo(19.8, 16.5, 17.8, 16.5)
      ..lineTo(10.5, 16.5)
      ..lineTo(11.4, 8.2)
      ..quadraticBezierTo(11.6, 7.0, 9.8, 7.0)
      ..lineTo(7.4, 7.0)
      ..close();
    canvas.drawPath(seatPath, p);
    canvas.drawLine(const Offset(8, 21.8), const Offset(17.5, 21.8), p);
  }

  @override
  bool shouldRepaint(covariant _SeatIconPainter old) => old.color != color;
}

class _StarterIconPainter extends CustomPainter {
  _StarterIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 9.5),
      -math.pi * 0.35,
      math.pi * 1.7,
      false,
      p,
    );

    final bolt = Path()
      ..moveTo(13.2, 6.2)
      ..lineTo(8.8, 12.6)
      ..lineTo(12.2, 12.6)
      ..lineTo(10.8, 18.0)
      ..lineTo(15.4, 11.4)
      ..lineTo(12.0, 11.4)
      ..close();
    canvas.drawPath(bolt, p);
  }

  @override
  bool shouldRepaint(covariant _StarterIconPainter old) => old.color != color;
}

class _FuelIconPainter extends CustomPainter {
  _FuelIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.5, 3.5, 10.5, 17.5),
        const Radius.circular(1.8),
      ),
      p,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.7, 5.8, 6.1, 4.4),
        const Radius.circular(0.8),
      ),
      p,
    );
    canvas.drawLine(const Offset(3.5, 21), const Offset(16, 21), p);

    final hose = Path()
      ..moveTo(15, 9)
      ..lineTo(17.5, 9)
      ..quadraticBezierTo(19.2, 9, 19.2, 11)
      ..lineTo(19.2, 17.5)
      ..quadraticBezierTo(19.2, 19.5, 17.3, 19.5)
      ..quadraticBezierTo(15.5, 19.5, 15.5, 17.5)
      ..lineTo(15.5, 15.5);
    canvas.drawPath(hose, p);
    canvas.drawLine(const Offset(17.2, 5.0), const Offset(19.6, 7.6), p);
  }

  @override
  bool shouldRepaint(covariant _FuelIconPainter old) => old.color != color;
}

class _PowerOnOffIconPainter extends CustomPainter {
  _PowerOnOffIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);
    final center = Offset(size.width / 2, size.height / 2 + 1);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 8.5),
      -math.pi * 0.28,
      math.pi * 1.56,
      false,
      p,
    );
    canvas.drawLine(
      Offset(size.width / 2, 3.2),
      Offset(size.width / 2, 11.8),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _PowerOnOffIconPainter old) => old.color != color;
}

class _ProcessorChipIconPainter extends CustomPainter {
  _ProcessorChipIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width / 24.0;
    final double sy = size.height / 24.0;
    canvas.save();
    canvas.scale(sx, sy);

    final p = _strokePaint(color, 1.45);
    // Outer processor package
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6, 6, 12, 12),
        const Radius.circular(2),
      ),
      p,
    );
    // Inner silicon die
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(9.5, 9.5, 5, 5),
        const Radius.circular(0.8),
      ),
      p,
    );

    // Pins on all 4 sides
    for (final pos in const [9.0, 12.0, 15.0]) {
      // Top & bottom pins
      canvas.drawLine(Offset(pos, 2.8), Offset(pos, 6.0), p);
      canvas.drawLine(Offset(pos, 18.0), Offset(pos, 21.2), p);
      // Left & right pins
      canvas.drawLine(Offset(2.8, pos), Offset(6.0, pos), p);
      canvas.drawLine(Offset(18.0, pos), Offset(21.2, pos), p);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ProcessorChipIconPainter old) =>
      old.color != color;
}

class _BatteryPackIconPainter extends CustomPainter {
  _BatteryPackIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2, 3, 17, 10),
        const Radius.circular(1.5),
      ),
      p,
    );
    canvas.drawLine(const Offset(5, 1.5), const Offset(8, 1.5), p);
    canvas.drawLine(const Offset(13, 1.5), const Offset(16, 1.5), p);
    canvas.drawLine(const Offset(6, 8), const Offset(10, 8), p);
    canvas.drawLine(const Offset(12, 8), const Offset(15, 8), p);
  }

  @override
  bool shouldRepaint(covariant _BatteryPackIconPainter old) => false;
}

class _VehicleFinderIconPainter extends CustomPainter {
  _VehicleFinderIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    final car = Path()
      ..moveTo(2, 16)
      ..lineTo(3.5, 11.5)
      ..lineTo(13.5, 11.5)
      ..lineTo(15.5, 16)
      ..close();
    canvas.drawPath(car, p);
    canvas.drawCircle(const Offset(17.5, 6.5), 3.5, p);
    canvas.drawCircle(const Offset(17.5, 6.5), 1.0, p);
  }

  @override
  bool shouldRepaint(covariant _VehicleFinderIconPainter old) => false;
}

class _RemoteCamerasIconPainter extends CustomPainter {
  _RemoteCamerasIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6, 5, 13, 9.5),
        const Radius.circular(2),
      ),
      p,
    );
    canvas.drawCircle(const Offset(12.5, 9.8), 2.3, p);
    canvas.save();
    canvas.translate(12.5, 11);
    canvas.rotate(-0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 23, height: 8),
      p,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RemoteCamerasIconPainter old) => false;
}

class _NavCarIconPainter extends CustomPainter {
  _NavCarIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.5);
    final body = Path()
      ..moveTo(4, 15)
      ..lineTo(5.5, 9)
      ..lineTo(8, 5)
      ..lineTo(16, 5)
      ..lineTo(18.5, 9)
      ..lineTo(20, 15)
      ..close();
    canvas.drawPath(body, p);
    canvas.drawLine(const Offset(5.5, 10), const Offset(18.5, 10), p);
    canvas.drawLine(const Offset(6, 15), const Offset(6, 17.5), p);
    canvas.drawLine(const Offset(18, 15), const Offset(18, 17.5), p);
  }

  @override
  bool shouldRepaint(covariant _NavCarIconPainter old) => old.color != color;
}

class _NavMapIconPainter extends CustomPainter {
  _NavMapIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    final map = Path()
      ..moveTo(3, 6)
      ..lineTo(9, 4)
      ..lineTo(15, 6.5)
      ..lineTo(21, 4.5)
      ..lineTo(21, 17)
      ..lineTo(15, 19)
      ..lineTo(9, 16.5)
      ..lineTo(3, 18.5)
      ..close();
    canvas.drawPath(map, p);
    canvas.drawLine(const Offset(9, 4), const Offset(9, 16.5), p);
    canvas.drawLine(const Offset(15, 6.5), const Offset(15, 19), p);
  }

  @override
  bool shouldRepaint(covariant _NavMapIconPainter old) => old.color != color;
}

class _NavGlobeIconPainter extends CustomPainter {
  _NavGlobeIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    const center = Offset(12, 11);
    canvas.drawCircle(center, 8.5, p);
    canvas.drawOval(Rect.fromCenter(center: center, width: 8, height: 17), p);
    canvas.drawLine(const Offset(3.5, 11), const Offset(20.5, 11), p);
  }

  @override
  bool shouldRepaint(covariant _NavGlobeIconPainter old) => old.color != color;
}

class _NavProfileIconPainter extends CustomPainter {
  _NavProfileIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    canvas.drawCircle(const Offset(12, 7.2), 3.6, p);
    final shoulders = Path()
      ..moveTo(5, 18.5)
      ..quadraticBezierTo(5, 13.2, 12, 13.2)
      ..quadraticBezierTo(19, 13.2, 19, 18.5)
      ..close();
    canvas.drawPath(shoulders, p);
  }

  @override
  bool shouldRepaint(covariant _NavProfileIconPainter old) => old.color != color;
}

class _ElectricSuvVectorPainter extends CustomPainter {
  _ElectricSuvVectorPainter({
    required this.headlightsOn,
    required this.alarmActive,
  });

  final bool headlightsOn;
  final bool alarmActive;

  @override
  void paint(Canvas canvas, Size size) {
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF6F7F8), Color(0xFFC8CDD3)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final carBody = Path()
      ..moveTo(size.width * 0.12, size.height * 0.66)
      ..quadraticBezierTo(
        size.width * 0.14,
        size.height * 0.44,
        size.width * 0.34,
        size.height * 0.38,
      )
      ..lineTo(size.width * 0.52, size.height * 0.18)
      ..lineTo(size.width * 0.90, size.height * 0.18)
      ..lineTo(size.width * 0.96, size.height * 0.56)
      ..lineTo(size.width * 0.94, size.height * 0.78)
      ..lineTo(size.width * 0.16, size.height * 0.78)
      ..close();
    canvas.drawPath(carBody, bodyPaint);

    // Side window glass
    final windowPath = Path()
      ..moveTo(size.width * 0.54, size.height * 0.22)
      ..lineTo(size.width * 0.87, size.height * 0.22)
      ..lineTo(size.width * 0.91, size.height * 0.38)
      ..lineTo(size.width * 0.44, size.height * 0.38)
      ..close();
    canvas.drawPath(windowPath, Paint()..color = const Color(0xFF1D2024));

    // Dark front grille
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.18, size.height * 0.46, 26, 44),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFF1F2124),
    );

    // Headlight glow (red/coral if alarm blinking, cyan-blue if relay ON)
    final Color lightColor = alarmActive
        ? const Color(0xFFFF7675)
        : headlightsOn
            ? const Color(0xFF93C5FD)
            : const Color(0xFFE5E7EB);
    canvas.drawLine(
      Offset(size.width * 0.25, size.height * 0.45),
      Offset(size.width * 0.37, size.height * 0.43),
      _strokePaint(lightColor, 3.4),
    );

    // Wheels
    final wheelPaint = Paint()..color = const Color(0xFF15171A);
    final rimPaint = _strokePaint(const Color(0xFF9CA3AF), 1.6);
    canvas.drawCircle(
      Offset(size.width * 0.48, size.height * 0.74),
      29,
      wheelPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.48, size.height * 0.74),
      18,
      rimPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.87, size.height * 0.69),
      24,
      wheelPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.87, size.height * 0.69),
      14,
      rimPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ElectricSuvVectorPainter old) =>
      old.headlightsOn != headlightsOn || old.alarmActive != alarmActive;
}

class _MiniSignalBarsPainter extends CustomPainter {
  _MiniSignalBarsPainter({
    required this.active,
    required this.activeColor,
  });

  final bool active;
  final Color activeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final Color barColor = active ? activeColor : const Color(0xFFFF7675);
    final heights = [0.38, 0.68, 1.0];
    final double barWidth = size.width / 4.2;

    for (int i = 0; i < 3; i++) {
      paint.color = (active || i == 0)
          ? barColor
          : const Color(0xFF4B5563);
      final double h = size.height * heights[i];
      final double x = i * (barWidth + 1.4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, barWidth, h),
          const Radius.circular(0.8),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniSignalBarsPainter old) =>
      old.active != active || old.activeColor != activeColor;
}

class _CircuitTrackPainter extends CustomPainter {
  _CircuitTrackPainter({
    required this.pulse,
    required this.trackGlowColor,
    required this.appDotColor,
    required this.bikeDotColor,
    required this.distanceMeters,
  });

  final double pulse;
  final Color trackGlowColor;
  final Color appDotColor;
  final Color bikeDotColor;
  final double? distanceMeters;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 176.0, size.height / 88.0);

    // Sleek horizontal motorsport circuit matching reference silhouette
    // Shifted slightly lower so RANGE & DAILY have breathing room from top bar
    final trackPath = Path()
      ..moveTo(40, 41)
      ..lineTo(120, 41)
      ..cubicTo(132, 41, 138, 33, 146, 22)
      ..cubicTo(152, 13, 158, 10, 164, 13)
      ..cubicTo(169, 16, 168, 25, 162, 35)
      ..cubicTo(158, 42, 158, 46, 163, 52)
      ..cubicTo(169, 58, 166, 67, 154, 67)
      ..lineTo(64, 67)
      ..cubicTo(54, 67, 49, 74, 38, 74)
      ..cubicTo(31, 74, 24, 75, 17, 79)
      ..cubicTo(9, 82, 6, 76, 12, 68)
      ..lineTo(26, 49)
      ..cubicTo(31, 43, 34, 41, 40, 41)
      ..close();

    // Soft outer range glow (blue / yellow / red)
    canvas.drawPath(
      trackPath,
      Paint()
        ..color = trackGlowColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Dark outer casing border matching reference track look
    canvas.drawPath(
      trackPath,
      Paint()
        ..color = const Color(0xFF101214)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Track surface ribbon colored by range (white / yellow / red)
    canvas.drawPath(
      trackPath,
      Paint()
        ..color = trackGlowColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Strictly 2 pulsing dots along the circuit (App & Bike/ESP)
    final metric = trackPath.computeMetrics().first;
    final double totalLen = metric.length;

    final double normRange = distanceMeters == null
        ? 0.0
        : (distanceMeters! / 1000.0).clamp(0.0, 1.0);
    final Offset appPos =
        metric.getTangentForOffset(totalLen * 0.08)?.position ??
            const Offset(64, 41);
    final Offset bikePos = metric
            .getTangentForOffset(totalLen * (0.14 + 0.54 * normRange))
            ?.position ??
        const Offset(76, 41);

    _drawPulsingDot(canvas, appPos, appDotColor, pulse);
    _drawPulsingDot(canvas, bikePos, bikeDotColor, (pulse + 0.35) % 1.0);

    canvas.restore();
  }

  void _drawPulsingDot(
    Canvas canvas,
    Offset center,
    Color color,
    double phase,
  ) {
    final double haloRadius = 3.5 + (phase * 5.8);
    final double haloAlpha = (1.0 - phase) * 0.58;

    canvas.drawCircle(
      center,
      haloRadius,
      Paint()..color = color.withValues(alpha: haloAlpha),
    );
    canvas.drawCircle(
      center,
      3.8,
      Paint()..color = const Color(0xFF161719),
    );
    canvas.drawCircle(
      center,
      2.7,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _CircuitTrackPainter old) =>
      old.pulse != pulse ||
      old.trackGlowColor != trackGlowColor ||
      old.appDotColor != appDotColor ||
      old.bikeDotColor != bikeDotColor ||
      old.distanceMeters != distanceMeters;
}
