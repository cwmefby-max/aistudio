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
  MqttServerClient? _listeningClient;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage?>>>?
      _updatesSubscription;
  bool _isConnecting = false;
  bool _isConnected = false;
  bool _isDeviceOnline = false; // Status ESP32
  bool _hasSubscribedInitial = false;

  String _activeClientId = generateClientId();
  String _statusPower = "OFF";
  String _statusAlarm = "OFF";
  String _statusSeat = "OFF";
  String _statusFuel = "OFF";
  String _statusStarter = "OFF";
  String? _lastError;
  double? _espLatitude;
  double? _espLongitude;
  double? _espDailyTripKm;

  bool get isConnected => _isConnected;
  bool get isDeviceOnline => _isDeviceOnline;
  String get activeClientId => _activeClientId;
  String get brokerDisplay => '$defaultBrokerHost:$defaultWssPort';
  String get statusPower => _statusPower;
  String get statusAlarm => _statusAlarm;
  String get statusSeat => _statusSeat;
  String get statusFuel => _statusFuel;
  String get statusStarter => _statusStarter;
  String? get lastError => _lastError;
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

  void _detachClientCallbacks(MqttServerClient? client) {
    if (client == null) return;
    client.onConnected = null;
    client.onDisconnected = null;
    client.onAutoReconnect = null;
    client.onAutoReconnected = null;
  }

  void _attachUpdatesListener(MqttServerClient? client) {
    if (client == null) return;
    if (identical(_listeningClient, client) && _updatesSubscription != null) {
      return;
    }
    final updates = client.updates;
    if (updates == null) return;
    _updatesSubscription?.cancel();
    _updatesSubscription = updates.listen(_handleUpdates);
    _listeningClient = client;
  }

  void _subscribeAllTopics(MqttServerClient? client) {
    if (client == null ||
        client.connectionStatus?.state != MqttConnectionState.connected) {
      return;
    }
    client.subscribe('iot/status/device', MqttQos.atLeastOnce);
    client.subscribe('iot/status/power', MqttQos.atLeastOnce);
    client.subscribe('iot/status/alarm', MqttQos.atLeastOnce);
    client.subscribe('iot/status/seat', MqttQos.atLeastOnce);
    client.subscribe('iot/status/fuel', MqttQos.atLeastOnce);
    client.subscribe('iot/status/starter', MqttQos.atLeastOnce);
    client.subscribe('iot/gps', MqttQos.atLeastOnce);
    client.subscribe('iot/location', MqttQos.atLeastOnce);
    client.subscribe('iot/status/gps', MqttQos.atLeastOnce);
    client.subscribe('iot/trip', MqttQos.atLeastOnce);
    client.subscribe('iot/status/trip', MqttQos.atLeastOnce);
    _hasSubscribedInitial = true;
  }

  void _handleUpdates(List<MqttReceivedMessage<MqttMessage?>>? messages) {
    if (messages == null || messages.isEmpty) return;

    for (final msg in messages) {
      final payloadMessage = msg.payload;
      if (payloadMessage is! MqttPublishMessage) continue;

      final String payload = MqttPublishPayload.bytesToStringAsString(
        payloadMessage.payload.message,
      );
      final String topic = msg.topic;
      final String trimmedPayload = payload.trim();
      final String normalizedPayload = trimmedPayload.toUpperCase();

      if (topic == 'iot/status/power') {
        _statusPower = trimmedPayload;
        _saveLastStatus('lastStatus', _statusPower);
      } else if (topic == 'iot/status/alarm') {
        _statusAlarm = trimmedPayload;
      } else if (topic == 'iot/status/seat') {
        _statusSeat = trimmedPayload;
      } else if (topic == 'iot/status/fuel') {
        _statusFuel = trimmedPayload;
      } else if (topic == 'iot/status/starter') {
        _statusStarter = trimmedPayload;
      }

      // Logika untuk status online/offline device ESP32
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

      // Real-time koordinat GPS dari ESP32
      if (topic == 'iot/gps' ||
          topic == 'iot/location' ||
          topic == 'iot/status/gps') {
        _parseEspCoordinates(payload);
      }

      // Real-time Daily Trip (km) dari ESP32
      if (topic == 'iot/trip' || topic == 'iot/status/trip') {
        _parseEspDailyTrip(payload);
      }
    }

    notifyListeners();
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
    _lastError = null;

    try {
      await _loadLastStatus();

      await _updatesSubscription?.cancel();
      _updatesSubscription = null;
      _listeningClient = null;
      _hasSubscribedInitial = false;

      final previousClient = _client;
      _detachClientCallbacks(previousClient);
      previousClient?.disconnect();
      _client = null;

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
      client.connectTimeoutPeriod = 15000;
      client.connectionTimeout = 10000;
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

      if (username.isNotEmpty) {
        connMess.authenticateAs(username, password);
      }
      client.connectionMessage = connMess;

      _client = client;

      await client.connect();

      final status = client.connectionStatus;
      if (status?.state != MqttConnectionState.connected) {
        _lastError =
            'Connection failed: state=${status?.state}, returnCode=${status?.returnCode}';
        debugPrint('[MQTTService] $_lastError');
        disconnect();
        return;
      }

      _attachUpdatesListener(client);
      if (!_hasSubscribedInitial) {
        _subscribeAllTopics(client);
      }
    } on NoConnectionException catch (e, st) {
      _lastError =
          'NoConnectionException: $e (state=${_client?.connectionStatus?.state}, returnCode=${_client?.connectionStatus?.returnCode})';
      debugPrint('[MQTTService] $_lastError\n$st');
      _resetDisconnectedState();
    } catch (e, st) {
      _lastError = 'MQTT connect error (${e.runtimeType}): $e';
      debugPrint('[MQTTService] $_lastError\n$st');
      _resetDisconnectedState();
    } finally {
      _isConnecting = false;
    }
  }

  void _resetDisconnectedState() {
    _heartbeatTimer?.cancel();
    _updatesSubscription?.cancel();
    _updatesSubscription = null;
    _listeningClient = null;
    _hasSubscribedInitial = false;
    final client = _client;
    _detachClientCallbacks(client);
    try {
      client?.disconnect();
    } catch (_) {}
    _client = null;
    _isConnected = false;
    _isDeviceOnline = false;
    notifyListeners();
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
    _resetDisconnectedState();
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
    notifyListeners();
  }

  void onAutoReconnected() {
    _isConnected = true;
    _lastError = null;
    _attachUpdatesListener(_client);
    if (!_hasSubscribedInitial) {
      _subscribeAllTopics(_client);
    }
    notifyListeners();
  }

  void onConnected() {
    _isConnected = true;
    _lastError = null;
    _attachUpdatesListener(_client);
    if (!_hasSubscribedInitial) {
      _subscribeAllTopics(_client);
    }
    notifyListeners();
  }

  void onDisconnected() {
    _heartbeatTimer?.cancel();
    _isConnected = false;
    _isDeviceOnline = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    _updatesSubscription?.cancel();
    _updatesSubscription = null;
    _listeningClient = null;
    _detachClientCallbacks(_client);
    _client?.disconnect();
    _client = null;
    super.dispose();
  }
}
