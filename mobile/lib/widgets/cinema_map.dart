import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/models.dart';
import '../data/places.dart';
import '../theme.dart';
import 'film_widgets.dart' show openLink;
import '../l10n/tr.dart';

/// The map with the cinemas numbered as in the list, and where the user is. The cinemas
/// without a place are not on it.
class CinemaMap extends StatefulWidget {
  const CinemaMap({
    super.key,
    required this.source,
    required this.cinemas,
    required this.followed,
    required this.selected,
    required this.onSelect,
    required this.onUnavailable,
    this.me,
  });

  final MapSource source;
  final List<Cinema> cinemas; // in the order of the list: the first is number 1
  final Set<String> followed; // the others are grey
  final String? selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onUnavailable; // no image arrived: there is nothing to look at
  final Place? me;

  /// Where the images come from in the tests; otherwise from the network, with a copy kept on the phone.
  @visibleForTesting
  static TileProvider Function()? testTiles;

  @override
  State<CinemaMap> createState() => _CinemaMapState();
}

class _CinemaMapState extends State<CinemaMap> {
  static const _touch = 30.0; // how far from a pin a touch still counts
  final _camera = MapController();
  late final TileProvider _tiles = CinemaMap.testTiles?.call() ?? NetworkTileProvider();
  bool _seen = false; // at least one image arrived
  bool _failed = false;
  late Timer _wait = Timer(const Duration(seconds: 12), _giveUp);

  @override
  void initState() {
    super.initState();
    _wait; // it starts here
  }

  @override
  void dispose() {
    _wait.cancel();
    _camera.dispose();
    super.dispose();
  }

  void _giveUp() {
    if (mounted && !_seen) widget.onUnavailable();
  }

  /// One image missing is a hole in the map; none at all, a moment after the first error, is no network.
  void _onError() {
    if (_seen || _failed) return;
    _failed = true;
    _wait.cancel();
    _wait = Timer(const Duration(seconds: 4), _giveUp);
  }

  static LatLng _point(Place p) => LatLng(p.lat, p.lon);

  /// Only the cinemas: with the user too, the images asked for would tell where they are.
  CameraFit get _fit => CameraFit.coordinates(
        coordinates: [
          for (final c in widget.cinemas)
            if (c.place case final p?) _point(p),
        ],
        padding: const EdgeInsets.all(36),
        maxZoom: 15,
      );

  /// The pin nearest to the touch: two cinemas of Cosenza are so close that the pins overlap.
  void _onTap(TapPosition touch, LatLng _) {
    final at = touch.relative;
    if (at == null) return;
    String? nearest;
    var distance = _touch;
    for (final c in widget.cinemas) {
      if (c.place == null) continue;
      final d = (_camera.camera.latLngToScreenOffset(_point(c.place!)) - at).distance;
      if (d <= distance) (nearest, distance) = (c.slug, d);
    }
    if (nearest != null) widget.onSelect(nearest);
  }

  @override
  Widget build(BuildContext context) {
    final pins = [
      for (final (i, c) in widget.cinemas.indexed)
        if (c.place != null) (number: i + 1, cinema: c),
    ];
    // The chosen one is drawn last, above the others
    pins.sort((a, b) => (a.cinema.slug == widget.selected ? 1 : 0) - (b.cinema.slug == widget.selected ? 1 : 0));
    return ClipRRect(
      borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            mapController: _camera,
            options: MapOptions(
              initialCameraFit: _fit,
              minZoom: 8,
              maxZoom: 18,
              backgroundColor: CnvColors.surface,
              onTap: _onTap,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                keyboardOptions: KeyboardOptions.disabled(),
              ),
            ),
            children: [
              ColorFiltered(
                colorFilter: CnvColors.light ? _soft : _dark,
                child: TileLayer(
                  urlTemplate: widget.source.tiles,
                  userAgentPackageName: 'it.stardustxyz.cnv',
                  maxNativeZoom: 18,
                  tileProvider: _tiles,
                  errorTileCallback: (_, _, _) => _onError(),
                  tileBuilder: (_, image, tile) {
                    if (!_seen && tile.imageInfo != null && !tile.loadError) {
                      _seen = true;
                      _wait.cancel();
                    }
                    return image;
                  },
                ),
              ),
              MarkerLayer(
                markers: [
                  if (widget.me case final me?)
                    Marker(point: _point(me), width: 34, height: 34, child: const _Me()),
                  for (final p in pins)
                    Marker(
                      point: _point(p.cinema.place!),
                      width: p.cinema.slug == widget.selected ? 34 : 24,
                      height: p.cinema.slug == widget.selected ? 34 : 24,
                      child: Semantics(
                        button: true,
                        selected: p.cinema.slug == widget.selected,
                        label: tr.onTheMap(p.number, p.cinema.nameOnly),
                        excludeSemantics: true,
                        onTap: () => widget.onSelect(p.cinema.slug),
                        child: IgnorePointer(
                          child: CinemaNumber(
                            p.number,
                            on: widget.followed.contains(p.cinema.slug),
                            selected: p.cinema.slug == widget.selected,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          // Always there: it is what the authors of the map ask for in exchange
          Positioned(
            right: 0,
            bottom: 0,
            child: Material(
              color: CnvColors.background.withValues(alpha: 0.85),
              child: InkWell(
                onTap: widget.source.credit.contains('OpenStreetMap')
                    ? () => openLink(context, 'https://www.openstreetmap.org/copyright')
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  child: Text(widget.source.credit, style: CnvText.small.copyWith(color: CnvColors.text, height: 1.2)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The colours of the map turned dark, as the rest of the app: upside down, with the hues
/// put back in place, and a little softer.
const _dark = ColorFilter.matrix([
  0.50, -1.24, -0.12, 0, 232, //
  -0.37, -0.37, -0.12, 0, 230, //
  -0.37, -1.24, 0.74, 0, 226, //
  0, 0, 0, 1, 0, //
]);

/// On a light page the map keeps its colours, a little paler.
const _soft = ColorFilter.matrix([
  0.72, 0.18, 0.02, 0, 22, //
  0.05, 0.85, 0.02, 0, 22, //
  0.05, 0.18, 0.69, 0, 22, //
  0, 0, 0, 1, 0, //
]);

/// The number of a cinema, the same on the map and in the list; grey when it is off.
class CinemaNumber extends StatelessWidget {
  const CinemaNumber(this.number, {super.key, required this.on, this.selected = false});

  final int number;
  final bool on;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? CnvColors.accent : CnvColors.textMuted,
          border: Border.all(color: selected ? CnvColors.text : CnvColors.background, width: 2),
        ),
        child: Text(
          '$number',
          textScaler: TextScaler.noScaling, // the circle does not grow
          style: CnvText.number.copyWith(fontSize: selected ? 19 : 14, color: CnvColors.background),
        ),
      );
}

/// The blue dot of who is looking at the map.
class _Me extends StatelessWidget {
  const _Me();

  static const _blue = Color(0xFF5AA9FF);

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr.yourPosition,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: _blue.withValues(alpha: 0.25)),
            child: Center(
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _blue,
                  border: Border.all(color: Colors.white, width: 3),
                ),
              ),
            ),
          ),
        ),
      );
}
