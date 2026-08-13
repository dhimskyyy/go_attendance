import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Compact Google Map showing the school geofence and (optionally) the
/// teacher's current position. Camera follows the user location in real-time.
class MiniMap extends StatefulWidget {
  const MiniMap({
    required this.schoolLat,
    required this.schoolLng,
    required this.schoolName,
    required this.allowedRadiusM,
    this.userLat,
    this.userLng,
    this.height = 200,
    super.key,
  });

  final double schoolLat;
  final double schoolLng;
  final String schoolName;
  final int allowedRadiusM;
  final double? userLat;
  final double? userLng;
  final double height;

  @override
  State<MiniMap> createState() => _MiniMapState();
}

class _MiniMapState extends State<MiniMap> {
  GoogleMapController? _controller;

  @override
  void didUpdateWidget(covariant MiniMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller != null) {
      final LatLng? newLatLng =
          (widget.userLat != null && widget.userLng != null)
          ? LatLng(widget.userLat!, widget.userLng!)
          : null;
      final LatLng? oldLatLng =
          (oldWidget.userLat != null && oldWidget.userLng != null)
          ? LatLng(oldWidget.userLat!, oldWidget.userLng!)
          : null;

      if (newLatLng != null && newLatLng != oldLatLng) {
        _controller!.animateCamera(CameraUpdate.newLatLng(newLatLng));
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LatLng schoolLatLng = LatLng(widget.schoolLat, widget.schoolLng);
    final LatLng? userLatLng =
        (widget.userLat != null && widget.userLng != null)
        ? LatLng(widget.userLat!, widget.userLng!)
        : null;

    final LatLng initialTarget = userLatLng ?? schoolLatLng;

    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: <Widget>[
            GoogleMap(
              initialCameraPosition: CameraPosition(
                target: initialTarget,
                zoom: 16,
              ),
              zoomControlsEnabled: false,
              myLocationButtonEnabled: false,
              liteModeEnabled:
                  false, // Set to false to allow programmatical camera moves
              scrollGesturesEnabled: false,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
              zoomGesturesEnabled: false,
              onMapCreated: (GoogleMapController controller) {
                _controller = controller;
              },
              markers: <Marker>{
                Marker(
                  markerId: const MarkerId('school'),
                  position: schoolLatLng,
                  infoWindow: InfoWindow(title: widget.schoolName),
                ),
                if (userLatLng != null)
                  Marker(
                    markerId: const MarkerId('user'),
                    position: userLatLng,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueAzure,
                    ),
                  ),
              },
              circles: <Circle>{
                Circle(
                  circleId: const CircleId('school_geofence'),
                  center: schoolLatLng,
                  radius: widget.allowedRadiusM.toDouble(),
                  fillColor: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.12),
                  strokeColor: Theme.of(context).colorScheme.primary,
                  strokeWidth: 2,
                ),
              },
            ),
            // Subtle hint that the map is non-interactive in this view.
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.surface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Geofence ${widget.allowedRadiusM}m',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
