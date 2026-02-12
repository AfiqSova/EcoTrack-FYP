import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';

/// Service UUIDs and characteristic UUIDs for ESP32 BLE communication.
/// Update these to match your ESP32 Arduino code.
const String kServiceUUID = '12345678-1234-5678-1234-56789abcdef0';
const String kRxCharacteristicUUID =
    '87654321-4321-8765-4321-0fedcba98765'; // Write to ESP32
const String kTxCharacteristicUUID =
    '11223344-5566-7788-99aa-bbccddeeff00'; // Read/Notify from ESP32

class ArduinoService {
  final FlutterReactiveBle _ble = FlutterReactiveBle();

  StreamSubscription<DiscoveredDevice>? _scanSubscription;
  StreamSubscription<ConnectionStateUpdate>? _connectionSubscription;
  QualifiedCharacteristic? _rxCharacteristic;
  QualifiedCharacteristic? _txCharacteristic;

  String? _connectedDeviceId;

  /// Stream of discovered BLE devices
  Stream<DiscoveredDevice> get scanResults {
    return _ble.scanForDevices(
      withServices: [Uuid.parse(kServiceUUID)],
      scanMode: ScanMode.lowLatency,
    );
  }

  /// Start scanning for ESP32 devices
  void startScan() {
    _scanSubscription = scanResults.listen((_) {});
  }

  /// Stop scanning
  void stopScan() {
    _scanSubscription?.cancel();
  }

  /// Connect to a discovered device
  Future<void> connectToDevice(String deviceId) async {
    _connectionSubscription = _ble
        .connectToDevice(
          id: deviceId,
          servicesWithCharacteristicsToDiscover: {
            Uuid.parse(kServiceUUID): [
              Uuid.parse(kRxCharacteristicUUID),
              Uuid.parse(kTxCharacteristicUUID),
            ],
          },
        )
        .listen(
          (connectionUpdate) {
            if (connectionUpdate.connectionState ==
                DeviceConnectionState.connected) {
              _connectedDeviceId = deviceId;
              _setupCharacteristics(deviceId);
            } else if (connectionUpdate.connectionState ==
                DeviceConnectionState.disconnected) {
              _connectedDeviceId = null;
            }
          },
          onError: (error) {
            debugPrint('Connection error: $error');
            _connectedDeviceId = null;
          },
        );
  }

  /// Setup characteristic references after connection
  void _setupCharacteristics(String deviceId) {
    _rxCharacteristic = QualifiedCharacteristic(
      serviceId: Uuid.parse(kServiceUUID),
      characteristicId: Uuid.parse(kRxCharacteristicUUID),
      deviceId: deviceId,
    );
    _txCharacteristic = QualifiedCharacteristic(
      serviceId: Uuid.parse(kServiceUUID),
      characteristicId: Uuid.parse(kTxCharacteristicUUID),
      deviceId: deviceId,
    );
  }

  /// Subscribe to notifications from ESP32 (TX characteristic)
  Stream<List<int>> subscribeToNotifications() {
    if (_txCharacteristic == null) {
      return Stream.error('Not connected to device');
    }
    return _ble.subscribeToCharacteristic(_txCharacteristic!);
  }

  /// Write data to ESP32 (RX characteristic)
  Future<void> writeToDevice(List<int> data) async {
    if (_rxCharacteristic == null) {
      throw Exception('Not connected to device');
    }
    await _ble.writeCharacteristicWithResponse(_rxCharacteristic!, value: data);
  }

  /// Write a string command to ESP32
  Future<void> sendCommand(String command) async {
    await writeToDevice(command.codeUnits);
  }

  /// Disconnect from the device
  Future<void> disconnect() async {
    if (_connectedDeviceId != null) {
      await _ble.deinitialize();
      _connectedDeviceId = null;
    }
    _connectionSubscription?.cancel();
    _scanSubscription?.cancel();
  }

  /// Check if currently connected
  bool get isConnected => _connectedDeviceId != null;
  String? get connectedDeviceId => _connectedDeviceId;
}
