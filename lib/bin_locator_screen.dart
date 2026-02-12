import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:permission_handler/permission_handler.dart';
import 'disposal_service.dart';

class BinLocatorScreen extends StatefulWidget {
  const BinLocatorScreen({super.key});

  @override
  State<BinLocatorScreen> createState() => _BinLocatorScreenState();
}

class _BinLocatorScreenState extends State<BinLocatorScreen> {
  GoogleMapController? _mapController;
  Position? _currentPosition;
  Set<Marker> _markers = {};
  bool _isLoading = true;
  String? _errorMessage;
  String? _selectedBinId;

  // Default location (Kuala Lumpur, Malaysia)
  static const LatLng _defaultLocation = LatLng(3.1390, 101.6869);

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _initializeMap() async {
    try {
      await _requestLocationPermission();
      await _getCurrentLocation();
      await _loadBinMarkers();
      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e, stackTrace) {
      debugPrint('Map initialization error: $e');
      debugPrint('Stack trace: $stackTrace');
      if (mounted) {
        setState(() {
          if (e.toString().contains('API key')) {
            _errorMessage =
                'Google Maps API key not configured.\n\nPlease see MAPS_SETUP.md for setup instructions.';
          } else if (e.toString().contains('permission')) {
            _errorMessage =
                'Location permission denied.\n\nPlease grant location permission in app settings.';
          } else {
            _errorMessage = 'Failed to load map: ${e.toString()}';
          }
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _requestLocationPermission() async {
    final status = await Permission.location.request();
    if (!status.isGranted) {
      throw Exception('Location permission denied');
    }
  }

  Future<void> _getCurrentLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      setState(() => _currentPosition = position);

      // Move camera to current location
      if (_mapController != null) {
        _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(position.latitude, position.longitude),
            15.0,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error getting location: $e');
      // Use default location if GPS fails
    }
  }

  Future<void> _loadBinMarkers() async {
    try {
      final binsSnapshot = await FirebaseFirestore.instance
          .collection('bins')
          .get();

      debugPrint('Found ${binsSnapshot.docs.length} bins in Firestore');

      final markers = <Marker>{};

      for (var doc in binsSnapshot.docs) {
        final data = doc.data();
        final lat = data['latitude'] as double?;
        final lng = data['longitude'] as double?;

        debugPrint('Bin ${doc.id}: lat=$lat, lng=$lng, data=$data');

        if (lat != null && lng != null) {
          debugPrint('Adding marker for ${doc.id} at $lat, $lng');
          final binType = data['binType'] ?? data['type'] ?? 'Unknown';
          final marker = Marker(
            markerId: MarkerId(doc.id),
            position: LatLng(lat, lng),
            infoWindow: InfoWindow(
              title: '$binType Bin',
              snippet: data['location'] ?? 'Unknown location',
            ),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              _getMarkerColor(data['type'] as String?),
            ),
            onTap: () {
              setState(() => _selectedBinId = doc.id);
            },
          );
          markers.add(marker);
        } else {
          debugPrint('Skipping ${doc.id} - missing coordinates');
        }
      }

      debugPrint('Total markers created: ${markers.length}');

      // Add current location marker
      if (_currentPosition != null) {
        markers.add(
          Marker(
            markerId: const MarkerId('current_location'),
            position: LatLng(
              _currentPosition!.latitude,
              _currentPosition!.longitude,
            ),
            infoWindow: const InfoWindow(title: 'Your Location'),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueAzure,
            ),
          ),
        );
      }

      setState(() => _markers = markers);

      // Move camera to first bin if markers exist
      if (markers.isNotEmpty && _mapController != null) {
        final firstBinMarker = markers.firstWhere(
          (m) => m.markerId.value != 'current_location',
          orElse: () => markers.first,
        );
        _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(
            firstBinMarker.position,
            17.0, // Zoom closer to see the markers
          ),
        );
        debugPrint('Camera moved to ${firstBinMarker.position}');
      }
    } catch (e) {
      debugPrint('Error loading bin markers: $e');
    }
  }

  double _getMarkerColor(String? type) {
    switch (type?.toLowerCase()) {
      case 'recyclable':
        return BitmapDescriptor.hueGreen;
      default:
        return BitmapDescriptor.hueRed;
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    if (_currentPosition != null) {
      controller.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
          15.0,
        ),
      );
    }
  }

  Future<void> _centerOnCurrentLocation() async {
    if (_currentPosition != null && _mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
          15.0,
        ),
      );
    } else {
      await _getCurrentLocation();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2DD4BF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2DD4BF),
        foregroundColor: Colors.white,
        title: const Text('Bin Locator'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _isLoading = true);
              _loadBinMarkers();
              setState(() => _isLoading = false);
            },
            tooltip: 'Refresh bins',
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Info banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: Colors.white.withOpacity(0.1),
                child: const Text(
                  'Tap on markers to see bin details and status',
                  style: TextStyle(color: Colors.white, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ),
              // Map
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 16),
                            Text(
                              'Loading map...',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      )
                    : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: Colors.white,
                                size: 48,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Error: $_errorMessage',
                                style: const TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: () {
                                  setState(() {
                                    _errorMessage = null;
                                    _isLoading = true;
                                  });
                                  _initializeMap();
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF2DD4BF),
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : GoogleMap(
                        onMapCreated: _onMapCreated,
                        initialCameraPosition: CameraPosition(
                          target: _currentPosition != null
                              ? LatLng(
                                  _currentPosition!.latitude,
                                  _currentPosition!.longitude,
                                )
                              : _defaultLocation,
                          zoom: 15.0,
                        ),
                        markers: _markers,
                        myLocationEnabled: true,
                        myLocationButtonEnabled: false,
                        zoomControlsEnabled: false,
                        mapToolbarEnabled: false,
                      ),
              ),
              // Legend and controls removed per request
            ],
          ),
          // Bin details card overlay
          if (_selectedBinId != null)
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: _buildBinDetailsCard(),
            ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildBinDetailsCard() {
    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header with close button
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFF2DD4BF),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.delete_outline, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bin $_selectedBinId',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => setState(() => _selectedBinId = null),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
          // Bin details from Firestore
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('bins')
                .doc(_selectedBinId)
                .snapshots(),
            builder: (context, firestoreSnapshot) {
              if (firestoreSnapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Error: ${firestoreSnapshot.error}'),
                );
              }

              if (!firestoreSnapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                );
              }

              final binData =
                  firestoreSnapshot.data!.data() as Map<String, dynamic>?;
              if (binData == null) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Bin not found'),
                );
              }

              final binType = binData['type'] ?? 'Unknown';
              final location = binData['location'] ?? 'Unknown location';
              // Use deviceId from Firestore if available, otherwise fall back to doc.id
              final String rtdbBinId =
                  binData['deviceId'] ?? _selectedBinId ?? '';
              debugPrint(
                '🔍 Bin Locator: Firestore doc=$_selectedBinId, RTDB path=bins/$rtdbBinId',
              );

              // Bin details UI (realtime ESP32 status panel removed)
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bin info
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          color: Colors.grey[600],
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            location,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.category, color: Colors.grey[600], size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Type: $binType',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Online status indicator
                    StreamBuilder<bool>(
                      stream: DisposalService()
                          .getBinStatus(_selectedBinId!)
                          .map((status) => status['isOnline'] ?? false),
                      builder: (context, onlineSnapshot) {
                        final isOnline = onlineSnapshot.data ?? false;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isOnline
                                ? Colors.green.withOpacity(0.1)
                                : Colors.grey.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isOnline ? Colors.green : Colors.grey,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: isOnline ? Colors.green : Colors.grey,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isOnline ? 'Bin Online' : 'Bin Offline',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isOnline
                                      ? Colors.green[700]
                                      : Colors.grey[700],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
