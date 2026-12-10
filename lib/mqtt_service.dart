import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MQTTService with ChangeNotifier {
  static const String defaultBrokerHost =
      'sf1d606c.ala.asia-southeast1.emqxsl.com';
  static const int defaultWssPort = 8084;
  static const String defaultWssUrl =
      'wss://sf1d606c.ala.asia-southeast1.emqxsl.com/mqtt';
  static const String defaultUsername = 'cwmefby@gmail.com';
  static const String defaultPassword = 'Arema1987.';
  static const String esp32ClientId = 'ESP32_Smartlock_Mefby';

  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage?>>>?
      _updatesSubscription;
  bool _isConnecting = false;
  bool _isConnected = false;
  bool _isDeviceOnline = false; // Status ESP32

  String _activeClientId = generateClientId();
  String _statusPower = "OFF";
  double? _espLatitude;
  double? _espLongitude;
  double? _espDailyTripKm;

  bool get isConnected => _isConnected;
  bool get isDeviceOnline => _isDeviceOnline;
  String get activeClientId => _activeClientId;
  String get brokerDisplay => '$defaultBrokerHost:$defaultWssPort';
  String get statusPower => _statusPower;
  double? get espLatitude => _espLatitude;
  double? get espLongitude => _espLongitude;
  double? get espDailyTripKm => _espDailyTripKm;

  Timer? _heartbeatTimer;

  static String generateClientId() {
    final int ts = DateTime.now().millisecondsSinceEpoch;
    final int rand = math.Random().nextInt(9000) + 1000;
    return 'flutter_mefby_${ts}_$rand';
  }

  String _normalizeWssServer(String server) {
    final trimmed = server.trim();
    if (trimmed.isEmpty) return defaultWssUrl;
    if (trimmed.startsWith('wss://') || trimmed.startsWith('ws://')) {
      final uri = Uri.parse(trimmed);
      if (uri.path.isEmpty || uri.path == '/') {
        return uri.replace(path: '/mqtt').toString();
      }
      return trimmed;
    }
    return 'wss://$trimmed/mqtt';
  }

  Future<void> connect([
    String server = defaultWssUrl,
    String? clientIdentifier,
    int port = defaultWssPort,
    String username = defaultUsername,
    String password = defaultPassword,
  ]) async {
    if (_isConnecting) return;
    _isConnecting = true;

    try {
      await _updatesSubscription?.cancel();
      _updatesSubscription = null;
      _client?.disconnect();

      final String resolvedUrl = _normalizeWssServer(server);
      final String resolvedClientId = (clientIdentifier == null ||
              clientIdentifier.trim().isEmpty ||
              clientIdentifier.trim() == esp32ClientId)
          ? generateClientId()
          : clientIdentifier.trim();
      _activeClientId = resolvedClientId;

      final client = MqttServerClient.withPort(
        resolvedUrl,
        resolvedClientId,
        port,
      );
      client.useWebSocket = true;
      client.websocketProtocols = MqttClientConstants.protocolsSingleDefault;
      client.logging(on: false);
      client.setProtocolV311();
      client.keepAlivePeriod = 20;
      client.autoReconnect = true;
      client.resubscribeOnAutoReconnect = true;

      client.onConnected = onConnected;
      client.onDisconnected = onDisconnected;
      client.onAutoReconnect = onAutoReconnect;
      client.onAutoReconnected = onAutoReconnected;

      final connMess = MqttConnectMessage()
          .withClientIdentifier(resolvedClientId)
          .keepAliveFor(20)
          .startClean()
          .withWillQos(MqttQos.atLeastOnce);
      client.connectionMessage = connMess;

      _client = client;

      await _loadLastStatus();

      await client.connect(username, password);

      if (client.connectionStatus?.state != MqttConnectionState.connected) {
        throw StateError(
          'MQTT connection did not reach the connected state '
          '(state: ${client.connectionStatus?.state})',
        );
      }
    } catch (error, stackTrace) {
      _logConnectionFailure(error, stackTrace, username, password);
      disconnect();
    } finally {
      _isConnecting = false;
    }
  }

  void _listenForUpdates() {
    if (_updatesSubscription != null) return;
    final updates = _client?.updates;
    if (updates == null) {
      throw StateError('MQTT updates stream was not initialized');
    }

    _updatesSubscription = updates.listen(
      (List<MqttReceivedMessage<MqttMessage?>>? c) {
        if (c == null || c.isEmpty) return;
        final MqttPublishMessage recMess =
            c[0].payload as MqttPublishMessage;
        final String payload = MqttPublishPayload.bytesToStringAsString(
          recMess.payload.message,
        );
        final String topic = c[0].topic;
        final String normalizedPayload = payload.trim().toUpperCase();

        if (topic == 'iot/status/power') {
          _statusPower = payload.trim();
          _saveLastStatus('lastStatus', _statusPower);
        }

        if (topic == 'iot/status/device') {
          if (normalizedPayload == 'ONLINE') {
            _isDeviceOnline = true;
            _heartbeatTimer?.cancel();
            _heartbeatTimer = Timer(const Duration(seconds: 15), () {
              _isDeviceOnline = false;
              notifyListeners();
            });
          } else if (normalizedPayload == 'OFFLINE') {
            _heartbeatTimer?.cancel();
            _isDeviceOnline = false;
          }
        }

        if (topic == 'iot/gps' ||
            topic == 'iot/location' ||
            topic == 'iot/status/gps') {
          _parseEspCoordinates(payload);
        }

        if (topic == 'iot/trip' || topic == 'iot/status/trip') {
          _parseEspDailyTrip(payload);
        }
        notifyListeners();
      },
    );
  }

  void _logConnectionFailure(
    Object error,
    StackTrace stackTrace,
    String username,
    String password,
  ) {
    var safeError = error.toString();
    var safeStackTrace = stackTrace.toString();
    for (final secret in [username, password]) {
      if (secret.isNotEmpty) {
        safeError = safeError.replaceAll(secret, '[REDACTED]');
        safeStackTrace = safeStackTrace.replaceAll(secret, '[REDACTED]');
      }
    }
    debugPrint('MQTT connection failed: $safeError');
    debugPrint('MQTT connection stack trace:\n$safeStackTrace');
  }

  Future<void> _loadLastStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _statusPower = prefs.getString('lastStatus') ?? "OFF";
    notifyListeners();
  }

  Future<void> _saveLastStatus(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  void disconnect() {
    _heartbeatTimer?.cancel();
    _updatesSubscription?.cancel();
    _updatesSubscription = null;
    _client?.disconnect();
    _isConnected = false;
    _isDeviceOnline = false;
    notifyListeners();
  }

  void publish(String topic, String message) {
    if (_client?.connectionStatus?.state == MqttConnectionState.connected) {
      final builder = MqttClientPayloadBuilder();
      builder.addString(message);
      _client?.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
    }
  }

  void _parseEspCoordinates(String payload) {
    final trimmed = payload.trim();
    if (trimmed.isEmpty) return;
    try {
      if (trimmed.startsWith('{')) {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final rawLat = decoded['lat'] ?? decoded['latitude'];
          final rawLng = decoded['lng'] ?? decoded['lon'] ?? decoded['longitude'];
          final parsedLat = rawLat is num
              ? rawLat.toDouble()
              : double.tryParse(rawLat?.toString() ?? '');
          final parsedLng = rawLng is num
              ? rawLng.toDouble()
              : double.tryParse(rawLng?.toString() ?? '');
          if (parsedLat != null && parsedLng != null) {
            _espLatitude = parsedLat;
            _espLongitude = parsedLng;
            return;
          }
        }
      }
      final matches = RegExp(r'-?\d+(?:\.\d+)?').allMatches(trimmed).toList();
      if (matches.length >= 2) {
        final parsedLat = double.tryParse(matches[0].group(0) ?? '');
        final parsedLng = double.tryParse(matches[1].group(0) ?? '');
        if (parsedLat != null &&
            parsedLng != null &&
            parsedLat.abs() <= 90 &&
            parsedLng.abs() <= 180) {
          _espLatitude = parsedLat;
          _espLongitude = parsedLng;
        }
      }
    } catch (_) {
      // Abaikan payload GPS yang tidak valid
    }
  }

  void _parseEspDailyTrip(String payload) {
    final trimmed = payload.trim();
    if (trimmed.isEmpty) return;
    try {
      if (trimmed.startsWith('{')) {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final rawTrip =
              decoded['trip'] ?? decoded['dailyTrip'] ?? decoded['km'];
          final parsed = rawTrip is num
              ? rawTrip.toDouble()
              : double.tryParse(rawTrip?.toString() ?? '');
          if (parsed != null && parsed >= 0) {
            _espDailyTripKm = parsed;
            return;
          }
        }
      }
      final match = RegExp(r'\d+(?:\.\d+)?').firstMatch(trimmed);
      if (match != null) {
        final parsed = double.tryParse(match.group(0) ?? '');
        if (parsed != null && parsed >= 0) {
          _espDailyTripKm = parsed;
        }
      }
    } catch (_) {
      // Abaikan payload trip yang tidak valid
    }
  }

  void onAutoReconnect() {
    _isConnected = false;
    _isDeviceOnline = false;
    _heartbeatTimer?.cancel();
    notifyListeners();
  }

  void onConnected() {
    _listenForUpdates();
    _isConnected = true;
    // Subscribe ke semua topik status, GPS, dan trip ESP32
    _client?.subscribe('iot/status/device', MqttQos.atLeastOnce);
    _client?.subscribe('iot/status/power', MqttQos.atLeastOnce);
    _client?.subscribe('iot/status/alarm', MqttQos.atLeastOnce);
    _client?.subscribe('iot/status/seat', MqttQos.atLeastOnce);
    _client?.subscribe('iot/status/fuel', MqttQos.atLeastOnce);
    _client?.subscribe('iot/status/starter', MqttQos.atLeastOnce);
    _client?.subscribe('iot/gps', MqttQos.atLeastOnce);
    _client?.subscribe('iot/location', MqttQos.atLeastOnce);
    _client?.subscribe('iot/status/gps', MqttQos.atLeastOnce);
    _client?.subscribe('iot/trip', MqttQos.atLeastOnce);
    _client?.subscribe('iot/status/trip', MqttQos.atLeastOnce);
    notifyListeners();
  }

  void onAutoReconnected() {
    _isConnected = true;
    notifyListeners();
  }

  void onDisconnected() {
    _heartbeatTimer?.cancel();
    _isConnected = false;
    _isDeviceOnline = false;
    notifyListeners();
  }
}
