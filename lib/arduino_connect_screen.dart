import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'arduino_service.dart';

class ArduinoConnectScreen extends StatefulWidget {
  const ArduinoConnectScreen({super.key});

  @override
  State<ArduinoConnectScreen> createState() => _ArduinoConnectScreenState();
}

class _ArduinoConnectScreenState extends State<ArduinoConnectScreen> {
  final ArduinoService _arduinoService = ArduinoService();
  late Stream<DiscoveredDevice> _scanStream;
  bool _isScanning = false;
  String? _connectedDeviceName;
  List<int> _sensorReading = [];
  int _servoAngle = 90;

  @override
  void initState() {
    super.initState();
    _scanStream = _arduinoService.scanResults;
  }

  @override
  void dispose() {
    _arduinoService.stopScan();
    _arduinoService.disconnect();
    super.dispose();
  }

  void _startScan() {
    setState(() => _isScanning = true);
    _arduinoService.startScan();
  }

  void _stopScan() {
    setState(() => _isScanning = false);
    _arduinoService.stopScan();
  }

  Future<void> _connectToDevice(DiscoveredDevice device) async {
    _stopScan();
    try {
      await _arduinoService.connectToDevice(device.id);
      setState(() => _connectedDeviceName = device.name);

      // Subscribe to sensor notifications
      _arduinoService.subscribeToNotifications().listen((data) {
        setState(() => _sensorReading = data);
      });

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Connected to ${device.name}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to connect: $e')));
      }
    }
  }

  Future<void> _sendServoCommand(int angle) async {
    try {
      await _arduinoService.sendCommand('SERVO:$angle');
      setState(() => _servoAngle = angle);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to send command: $e')));
      }
    }
  }

  Future<void> _disconnectDevice() async {
    await _arduinoService.disconnect();
    setState(() => _connectedDeviceName = null);
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Disconnected')));
    }
  }

  String _formatSensorData(List<int> data) {
    if (data.isEmpty) return 'No data';
    return String.fromCharCodes(data);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Device Control'),
        backgroundColor: Colors.green.shade600,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Connection Status
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Connection Status',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _arduinoService.isConnected
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _arduinoService.isConnected
                              ? 'Connected to ${_connectedDeviceName ?? 'Device'}'
                              : 'Disconnected',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                    if (_arduinoService.isConnected) ...[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _disconnectDevice,
                        icon: const Icon(Icons.link_off),
                        label: const Text('Disconnect'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Device Scan Section
            if (!_arduinoService.isConnected) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Available Devices',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _isScanning ? _stopScan : _startScan,
                            icon: Icon(_isScanning ? Icons.stop : Icons.search),
                            label: Text(_isScanning ? 'Stop' : 'Scan'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isScanning
                                  ? Colors.orange
                                  : Colors.blue,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      StreamBuilder<DiscoveredDevice>(
                        stream: _scanStream,
                        builder: (context, snapshot) {
                          if (!_isScanning) {
                            return const Text(
                              'Press "Scan" to find nearby devices',
                              style: TextStyle(color: Colors.grey),
                            );
                          }
                          if (snapshot.hasError) {
                            return Text(
                              'Error: ${snapshot.error}',
                              style: const TextStyle(color: Colors.red),
                            );
                          }
                          if (!snapshot.hasData) {
                            return const CircularProgressIndicator();
                          }

                          final device = snapshot.data!;
                          return ListTile(
                            title: Text(
                              device.name.isNotEmpty
                                  ? device.name
                                  : 'Unknown Device',
                            ),
                            subtitle: Text(device.id),
                            trailing: ElevatedButton(
                              onPressed: () => _connectToDevice(device),
                              child: const Text('Connect'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Servo Control
            if (_arduinoService.isConnected)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Servo Control (SG90)',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Angle: $_servoAngle°',
                        style: const TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Slider(
                        value: _servoAngle.toDouble(),
                        min: 0,
                        max: 180,
                        onChanged: (value) {
                          setState(() => _servoAngle = value.toInt());
                        },
                        onChangeEnd: (value) {
                          _sendServoCommand(value.toInt());
                        },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          ElevatedButton(
                            onPressed: () => _sendServoCommand(0),
                            child: const Text('0°'),
                          ),
                          ElevatedButton(
                            onPressed: () => _sendServoCommand(90),
                            child: const Text('90°'),
                          ),
                          ElevatedButton(
                            onPressed: () => _sendServoCommand(180),
                            child: const Text('180°'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

            if (_arduinoService.isConnected) const SizedBox(height: 16),

            // Sensor Display
            if (_arduinoService.isConnected)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'HC-SR04 Ultrasonic Sensor',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.sensors, size: 32),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _formatSensorData(_sensorReading),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 24),

            // Setup Instructions
            ExpansionTile(
              title: const Text('Setup Instructions'),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '1. Device Code Setup:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        '- Install BLEServer library in Arduino IDE\n'
                        '- Update service UUIDs in arduino_service.dart to match your sketch\n'
                        '- Program your device with BLE GATT server\n'
                        '- Advertise service UUID: 12345678-1234-5678-1234-56789abcdef0',
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '2. Connections:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'HC-SR04 (Ultrasonic):\n'
                        '  VCC → 5V, GND → GND\n'
                        '  TRIG → GPIO 5, ECHO → GPIO 18\n\n'
                        'SG90 Servo:\n'
                        '  VCC → 5V, GND → GND\n'
                        '  SIG → GPIO 4 (PWM)',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
