// Minirreproductor + barra de navegación flotantes con efecto glass.
// Requiere Flutter 3.27 o superior. Sin paquetes externos.
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'audius_service.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/rendering.dart' show ScrollDirection;

const _ease = Curves.easeOutCubic;

/// Cristal sencillo y transparente con relieve 3D.
class GlassCapsule extends StatelessWidget {
  const GlassCapsule({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(100);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 16, offset: Offset(0, 7)),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.12, 1],
                colors: [
                  const Color(0xFF2A2A2A).withValues(alpha: 0.72),
                  const Color(0xFF0E0E0E).withValues(alpha: 0.74),
                  const Color(0xFF0E0E0E).withValues(alpha: 0.80),
                ],
              ),
            ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

/// Barra completa. Con [collapsed] se convierte en: Inicio · reproductor · Buscar.
class PlayerDock extends StatelessWidget {
  const PlayerDock({
    super.key,
    required this.collapsed,
    required this.currentIndex,
    required this.onChanged,
    required this.title,
    required this.artist,
    required this.isPlaying,
    required this.onPlayPause,
    required this.onNext,
    this.cover,
    this.onOpen,
    required this.onPrevious,
  });

  final VoidCallback? onOpen;
  final VoidCallback onPrevious;
  final bool collapsed, isPlaying;
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final String title, artist;
  final VoidCallback onPlayPause, onNext;
  final ImageProvider? cover;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: collapsed ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOutCubic,
      builder: (context, t, _) => LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          return SizedBox(
            height: lerpDouble(114, 48, t),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 56 * t,
                  right: 56 * t,
                  top: 0,
                  height: 48,
                  child: _miniPlayer(t),
                ),
                Positioned(
                  left: 0,
                  bottom: 0,
                  width: lerpDouble(w, 48, t),
                  height: lerpDouble(58, 48, t),
                  child: t < 0.5
                      ? _LiquidTabs(
                          currentIndex: currentIndex,
                          onChanged: onChanged,
                          visibility: 1 - t * 2,
                        )
                      : _circle(Icons.home_filled, 'Inicio', 0),
                ),
                if (t > 0.5)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    width: 48,
                    height: 48,
                    child: Transform.scale(
                      scale: (t - 0.5) * 2,
                      child: _circle(Icons.search, 'Buscar', 4),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _circle(IconData icon, String label, int index) => GlassCapsule(
        child: IconButton(
          tooltip: label,
          color: Colors.white,
          icon: Icon(icon),
          onPressed: () => onChanged(index),
        ),
      );

  Widget _miniPlayer(double t) {
    return GestureDetector(
      onTap: onOpen,
      onHorizontalDragEnd: (d) => _swipe(d, onNext, onPrevious),
      child: GlassCapsule(
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 2),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: SizedBox.square(
                dimension: 32,
                child: cover != null
                    ? Image(image: cover!, fit: BoxFit.cover)
                    : const ColoredBox(
                        color: Color(0xFF29506B),
                        child: Icon(Icons.music_note, size: 18),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.explicit, size: 13, color: Colors.white60),
                    const SizedBox(width: 3),
                    Flexible(child: _text(title, Colors.white, FontWeight.w700)),
                  ]),
                  _text(artist, const Color(0xFFCCCCCC), FontWeight.w400),
                ],
              ),
            ),
            _button(isPlaying ? Icons.pause : Icons.play_arrow,
                isPlaying ? 'Pausar' : 'Reproducir', onPlayPause),
            if (t < 0.5)
              _button(Icons.fast_forward, 'Siguiente pista', onNext),
          ],
        ),
      ),
    ),
    );
  }

  Widget _text(String value, Color color, FontWeight weight) => Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
            color: color, fontSize: 12, height: 1.25, fontWeight: weight),
      );

  Widget _button(IconData icon, String label, VoidCallback onTap) => IconButton(
        tooltip: label,
        color: Colors.white,
        visualDensity: VisualDensity.compact,
        iconSize: 26,
        icon: Icon(icon),
        onPressed: onTap,
      );
}

/// Pestañas con una "gota" que se desliza y crece al arrastrarla.
class _LiquidTabs extends StatefulWidget {
  const _LiquidTabs({
    required this.currentIndex,
    required this.onChanged,
    required this.visibility,
  });
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final double visibility;

  @override
  State<_LiquidTabs> createState() => _LiquidTabsState();
}

class _LiquidTabsState extends State<_LiquidTabs> {
  double? _drag; // Posición de la gota mientras se arrastra (0 a 4)
  bool _touched = false; // El efecto líquido solo vive al tocar
  int _touchCount = 0;

  void _touch() {
    _touchCount++;
    if (!_touched) setState(() => _touched = true);
  }

  Future<void> _fade() async {
    final count = _touchCount;
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (mounted && count == _touchCount && _drag == null) {
      setState(() => _touched = false);
    }
  }

  static const _items = [
    ('Inicio', Icons.home_filled),
    ('Explorar', Icons.grid_view_rounded),
    ('Radio', Icons.sensors),
    ('Biblioteca', Icons.library_music),
    ('Buscar', Icons.search),
  ];

  void _move(double dx, double tabWidth) =>
      setState(() => _drag = (dx / tabWidth - 0.5).clamp(0.0, 4.0));

  void _release() {
    if (_drag == null) return;
    final index = _drag!.round();
    setState(() => _drag = null);
    widget.onChanged(index);
    _fade();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final tabWidth = (box.maxWidth - 8) / 5;
      final target = _drag ?? widget.currentIndex.toDouble();
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _touch(),
        onTapCancel: _fade,
        onTapUp: (d) {
          widget.onChanged(
              ((d.localPosition.dx - 4) / tabWidth).floor().clamp(0, 4));
          _fade();
        },
        onHorizontalDragStart: (d) {
          _touch();
          _move(d.localPosition.dx - 4, tabWidth);
        },
        onHorizontalDragUpdate: (d) => _move(d.localPosition.dx - 4, tabWidth),
        onHorizontalDragEnd: (_) => _release(),
        onHorizontalDragCancel: _release,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: target),
          duration: Duration(milliseconds: _drag == null ? 420 : 110),
          curve: _drag == null ? Curves.easeOutBack : _ease,
          builder: (_, x, __) => _liquid(x, target, tabWidth),
        ),
      );
    });
  }

  Widget _liquid(double x, double target, double tabWidth) {
    // Cuanto más lejos está del destino, más se estira la gota.
    final stretch = (target - x).abs().clamp(0.0, 1.0);
    final held = _drag != null || _touched;
    final v = widget.visibility;
    return Stack(
      clipBehavior: Clip.none, // La gota sobresale de la barra
      fit: StackFit.expand,
      children: [
        const GlassCapsule(child: SizedBox.expand()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Opacity(
            opacity: v,
            child: Row(children: [
              for (var i = 0; i < 5; i++)
                Expanded(
                  child: Transform.scale(
                    // Efecto lupa sobre el icono bajo la gota
                    scale: 1 +
                        (held ? 0.24 : 0.0) *
                            (1 - (i - x).abs()).clamp(0.0, 1.0),
                    child: _tab(i, target),
                  ),
                ),
            ]),
          ),
        ),
        Positioned(
          left: 2 + x * tabWidth,
          width: tabWidth + 4,
          top: 4,
          bottom: 4,
          child: IgnorePointer(
            child: AnimatedScale(
              scale: held ? 1.34 : 1,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              child: Transform.scale(
                scaleX: 1 + (held ? 0.25 * stretch : 0),
                scaleY: 1 - (held ? 0.08 * stretch : 0),
                child: Opacity(
                  opacity: v.clamp(0.0, 1.0),
                  child: Stack(fit: StackFit.expand, children: [
                    // Franjas de color en el borde, como un lente
                    _rim(const Offset(-1.2, 0),
                        const Color(0xFFFF9A3C), held ? 0.55 : 0),
                    _rim(const Offset(1.2, 0),
                        const Color(0xFF3C7BFF), held ? 0.55 : 0),
                    _rim(Offset.zero, Colors.white, held ? 0.45 : 0,
                        fill: held ? 0.03 : 0.13),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _rim(Offset offset, Color color, double alpha, {double fill = 0}) =>
      Transform.translate(
        offset: offset,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(100),
            color: Colors.white.withValues(alpha: fill),
            border: Border.all(color: color.withValues(alpha: alpha)),
          ),
        ),
      );

  Widget _tab(int i, double target) {
    final selected = i == target.round();
    final color = selected ? Colors.white : const Color(0xFFB4B4B4);
    return Semantics(
      button: true,
      selected: selected,
      label: _items[i].$1,
      excludeSemantics: true,
      onTap: () => widget.onChanged(i),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(_items[i].$2, color: color, size: 23),
          const SizedBox(height: 2),
          Text(
            _items[i].$1,
            maxLines: 1,
            softWrap: false,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

// ---------------- Demo ----------------

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AudiusService.init();
  runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: const DemoScreen(),
      ),
    );
}

class DemoScreen extends StatefulWidget {
  const DemoScreen({super.key});

  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> {
  int _tab = 0;
  bool _playing = false;
  bool _collapsed = false;
  final List<String> _pages = []; // Ajustes abiertos
  late final StreamSubscription<bool> _sub;

  @override
  void initState() {
    super.initState();
    _sub = AudiusService.instance.playingStream
        .listen((v) => setState(() => _playing = v));
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  void _play(List<SongModel> songs, int index) {
    _ids = [for (final s in songs) s.id];
    _tracks = [for (final s in songs) (s.title, s.artist)];
    setState(() => _track.value = index);
    _start(index);
  }

  void _openPage(String page) => setState(() {
        _pages.add(page);
        _collapsed = true;
      });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _pages.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _pages.removeLast());
      },
      child: Scaffold(
      backgroundColor: Colors.black,
      extendBody: true, // El contenido pasa por detrás: así se ve el blur
      // Al bajar se contrae; al subir se expande.
      body: NotificationListener<UserScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis != Axis.vertical) return false;
          if (n.direction == ScrollDirection.idle) return false;
          final down = n.direction == ScrollDirection.reverse;
          if (down != _collapsed) setState(() => _collapsed = down);
          return false;
        },
        child: _pages.isNotEmpty
            ? SettingsPage(
                key: ValueKey(_pages.last),
                title: _pages.last,
                onOpen: _openPage,
                onBack: () => setState(() => _pages.removeLast()),
              )
            : _tab == 4
                ? SearchPage(onPlay: _play)
                : ListView.builder(
        itemCount: 20,
        itemBuilder: (_, i) => Container(
          height: 90,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          decoration: BoxDecoration(
            color: Colors.primaries[i % Colors.primaries.length],
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: ValueListenableBuilder<int>(
            valueListenable: _track,
            builder: (context, track, _) => PlayerDock(
            collapsed: _collapsed,
            onOpen: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => NowPlaying(
                playing: _playing,
                onPlayPause: _toggle,
              ),
            ),
            currentIndex: _tab,
            onChanged: (i) => setState(() {
              _tab = i;
              _pages.clear();
              _collapsed = false;
            }),
            title: _tracks[track].$1,
            artist: _tracks[track].$2,
            isPlaying: _playing,
            onPlayPause: _toggle,
            onNext: () => _skip(1),
            onPrevious: () => _skip(-1),
          ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      floatingActionButton: _pages.isEmpty
          ? FloatingActionButton.small(
              tooltip: 'Ajustes',
              shape: const CircleBorder(),
              onPressed: () => _openPage('Ajustes'),
              child: const Icon(Icons.person),
            )
          : null,
      ),
    );
  }
}

// ---------------- Reproductor completo y letra ----------------

class NowPlaying extends StatefulWidget {
  const NowPlaying({super.key, required this.playing, required this.onPlayPause});
  final bool playing;
  final VoidCallback onPlayPause;

  @override
  State<NowPlaying> createState() => _NowPlayingState();
}

class _NowPlayingState extends State<NowPlaying> {
  late bool _playing = widget.playing;
  bool _lyrics = false;
  double _progress = 0, _volume = 1;

  // Texto de ejemplo: carga aquí la letra desde tu fuente con licencia.
  final _lines = List.generate(8, (i) => 'Línea de ejemplo ${i + 1} de la letra');

  void _change(int step) => setState(() {
        _skip(step);
        _progress = 0;
      });

  late final StreamSubscription<Duration> _position;

  @override
  void initState() {
    super.initState();
    _position = AudiusService.instance.positionStream.listen((p) {
      final total = AudiusService.instance.player.duration?.inMilliseconds ?? 0;
      if (total > 0) {
        setState(() => _progress = (p.inMilliseconds / total).clamp(0.0, 1.0));
      }
    });
  }

  @override
  void dispose() {
    _position.cancel();
    super.dispose();
  }

  Widget _icon(IconData i, double size, VoidCallback onTap) => IconButton(
      color: Colors.white, iconSize: size, icon: Icon(i), onPressed: onTap);

  Widget _slider(double v, ValueChanged<double> f) => SliderTheme(
        data: const SliderThemeData(
          trackHeight: 5,
          thumbShape: RoundSliderThumbShape(enabledThumbRadius: 0),
          activeTrackColor: Colors.white70,
          inactiveTrackColor: Colors.white24,
        ),
        child: Slider(value: v, onChanged: (x) => setState(() => f(x))),
      );

  @override
  Widget build(BuildContext context) {
    final current = (_progress * (_lines.length - 1)).round();
    return Container(
      height: MediaQuery.sizeOf(context).height,
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF122B3D), Color(0xFF39535E), Color(0xFF0C161D)],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: [
          _icon(Icons.keyboard_arrow_down, 30, () => Navigator.pop(context)),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragEnd: (d) =>
                  _swipe(d, () => _change(1), () => _change(-1)),
              child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _lyrics
                  ? ListView(
                      key: const ValueKey('letra'),
                      children: [
                        for (var i = 0; i < _lines.length; i++)
                          InkWell(
                            onTap: () => setState(
                                () => _progress = i / (_lines.length - 1)),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(
                                _lines[i],
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: i == current
                                      ? Colors.white
                                      : Colors.white38,
                                ),
                              ),
                            ),
                          ),
                      ],
                    )
                  : const Center(
                      child: AspectRatio(
                        aspectRatio: 3 / 4, // Portada alta
                        child: ColoredBox(
                          color: Color(0xFF29506B),
                          child: Icon(Icons.music_note, size: 96),
                        ),
                      ),
                    ),
            ),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_tracks[_track.value].$1,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(_tracks[_track.value].$2),
            trailing: const Icon(Icons.more_horiz),
          ),
          _slider(_progress, (v) {
            _progress = v;
            final total = AudiusService.instance.player.duration;
            if (total != null) AudiusService.instance.seek(total * v);
          }),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _icon(Icons.fast_rewind, 44, () => _change(-1)),
            _icon(_playing ? Icons.pause : Icons.play_arrow, 56, () {
              widget.onPlayPause();
              setState(() => _playing = !_playing);
            }),
            _icon(Icons.fast_forward, 44, () => _change(1)),
          ]),
          _slider(_volume, (v) {
            _volume = v;
            AudiusService.instance.player.setVolume(v);
          }),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _icon(_lyrics ? Icons.chat : Icons.chat_outlined, 24,
                () => setState(() => _lyrics = !_lyrics)),
            _icon(Icons.speaker_group_outlined, 24, () {}),
            _icon(Icons.queue_music, 24, () {}),
          ]),
        ]),
      ),
    );
  }
}

// ---------------- Ajustes ----------------

// (icono, título, descripción, control): bool = interruptor,
// String = valor con flecha. Cada lista interna es una tarjeta.
const _settings = <String, List<List<(IconData, String, String, Object)>>>{
  'Ajustes': [
    [
      (Icons.person_outline, 'Cuenta e integraciones', '', ''),
      (Icons.computer, 'Conectar con el PC', 'Por Wi-Fi o USB', ''),
    ],
    [
      (Icons.source_outlined, 'Fuentes', 'Origen del audio y prioridad', ''),
      (Icons.wifi, 'Con Wi-Fi', '', 'Sin pérdida'),
      (Icons.signal_cellular_alt, 'Con datos móviles', '', 'Sin pérdida'),
      (Icons.surround_sound, 'Dolby Atmos', 'Sonido envolvente', true),
    ],
    [
      (Icons.download_outlined, 'Descargas', '', ''),
      (Icons.lock_outline, 'Pantalla de bloqueo', '', ''),
    ],
    [
      (Icons.play_circle_outline, 'Reproducción', '', ''),
      (Icons.brush_outlined, 'Apariencia', '', ''),
      (Icons.storage, 'Almacenamiento', '', ''),
      (Icons.shield_outlined, 'Privacidad', '', ''),
    ],
  ],
  'Reproducción': [
    [
      (Icons.compare_arrows, 'Fundido entre canciones', 'Mezcla el final con el inicio', false),
      (Icons.all_inclusive, 'Sin pausas', 'Útil en álbumes continuos', true),
      (Icons.equalizer, 'Normalizar volumen', 'Mismo nivel en todas', true),
      (Icons.fast_forward, 'Omitir silencios', '', false),
    ],
    [
      (Icons.playlist_play, 'Reproducción automática', 'Sigue con música similar', true),
      (Icons.headphones, 'Pausar al desconectar audífonos', '', true),
    ],
  ],
  'Apariencia': [
    [
      (Icons.palette_outlined, 'Colores según la portada', '', true),
      (Icons.contrast, 'Negro puro', 'Ahorra batería en OLED', false),
      (Icons.blur_off, 'Reducir transparencia', 'Mejora la legibilidad', false),
      (Icons.motion_photos_off_outlined, 'Reducir animaciones', '', false),
    ],
  ],
  'Almacenamiento': [
    [
      (Icons.folder_outlined, 'Guardar en caché', 'Al escuchar canciones', true),
      (Icons.sd_storage_outlined, 'Limpiar caché automáticamente', '', false),
    ],
  ],
  'Privacidad': [
    [
      (Icons.history_toggle_off, 'Pausar historial de escucha', '', false),
      (Icons.manage_search, 'Pausar historial de búsqueda', '', false),
    ],
  ],
  'Descargas': [
    [
      (Icons.download_outlined, 'Calidad de descarga', '', 'Sin pérdida'),
      (Icons.wifi, 'Descargar solo con Wi-Fi', '', true),
      (Icons.ios_share, 'Exportar descargas compatibles', '', false),
      (Icons.sync, 'Mantener playlists actualizadas', '', false),
      (Icons.favorite_border, 'Descargar lo que te gusta', '', false),
    ],
  ],
  'Pantalla de bloqueo': [
    [
      (Icons.lock_outline, 'Reproductor en pantalla de bloqueo', '', true),
      (Icons.pause_circle_outline, 'Mostrar en pausa', '', false),
      (Icons.animation, 'Portada animada', '', true),
      (Icons.aspect_ratio, 'Portada alta', 'Formato 3:4', true),
      (Icons.light_mode_outlined, 'Mantener pantalla encendida', '', false),
    ],
  ],
  'Conectar con el PC': [
    [
      (Icons.wifi, 'Visible para tu PC', 'En esta red', true),
      (Icons.smartphone, 'Nombre', '', 'Mi teléfono'),
    ],
  ],
  'Fuentes': [
    [
      (Icons.graphic_eq, 'JioSaavn', 'Fuente opcional', false),
      (Icons.play_circle_outline, 'YouTube Music', '', 'Siempre activo'),
      (Icons.add, 'Añadir un complemento', '', ''),
    ],
  ],
};

final _switches = <String, bool>{}; // Se conserva mientras la app esté abierta

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.title,
    required this.onOpen,
    required this.onBack,
  });
  final String title;
  final ValueChanged<String> onOpen;
  final VoidCallback onBack;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.paddingOf(context).top + 8, 16, 140),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton.filledTonal(
            tooltip: 'Atrás',
            icon: const Icon(Icons.chevron_left),
            onPressed: widget.onBack,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(widget.title,
              style:
                  const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        ),
        for (final group in _settings[widget.title]!)
          Card(
            color: const Color(0xFF1C1C1E),
            margin: const EdgeInsets.only(bottom: 12),
            child: Column(children: [for (final row in group) _row(row)]),
          ),
      ],
    );
  }

  Widget _row((IconData, String, String, Object) row) {
    final (icon, title, sub, control) = row;
    final subtitle = sub.isEmpty ? null : Text(sub);
    if (control is bool) {
      return SwitchListTile(
        secondary: Icon(icon),
        title: Text(title),
        subtitle: subtitle,
        activeTrackColor: const Color(0xFF34C759),
        value: _switches[title] ?? control,
        onChanged: (v) => setState(() => _switches[title] = v),
      );
    }
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$control', style: const TextStyle(color: Colors.white54)),
        const Icon(Icons.chevron_right, color: Colors.white38),
      ]),
      onTap: _settings.containsKey(title) ? () => widget.onOpen(title) : null,
    );
  }
}

// ---------------- Cola y gestos ----------------

var _tracks = <(String, String)>[('Elige una canción', 'Pestaña Buscar')];
var _ids = <String>[];
final _track = ValueNotifier<int>(0);

void _skip(int step) {
  _track.value = (_track.value + step) % _tracks.length;
  _start(_track.value);
}

Future<void> _start(int index) async {
  if (_ids.isEmpty) return;
  try {
    await AudiusService.instance.playSong(_ids[index]);
  } catch (e) {
    debugPrint('No se pudo reproducir: $e');
  }
}

void _toggle() {
  final audio = AudiusService.instance;
  audio.player.playing ? audio.pause() : audio.resume();
}

/// Deslizar a la izquierda: siguiente. A la derecha: anterior.
void _swipe(DragEndDetails d, VoidCallback next, VoidCallback previous) {
  final velocity = d.primaryVelocity ?? 0;
  if (velocity.abs() < 200) return; // Ignora toques y arrastres lentos
  HapticFeedback.lightImpact();
  velocity < 0 ? next() : previous();
}

// ---------------- Buscar ----------------

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.onPlay});
  final void Function(List<SongModel>, int) onPlay;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  List<SongModel> _songs = [];
  List<AlbumModel> _albums = [];
  String _message = 'Escribe y toca buscar';

  Future<void> _search(String text) async {
    setState(() => _message = 'Buscando…');
    try {
      final songs = await AudiusService.instance.searchSongs(text);
      final albums = await AudiusService.instance.searchAlbums(text);
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _albums = albums;
        _message = songs.isEmpty && albums.isEmpty ? 'Sin resultados' : '';
      });
    } catch (_) {
      if (mounted) setState(() => _message = 'Error de conexión');
    }
  }

  Future<void> _openAlbum(AlbumModel album) async {
    setState(() => _message = 'Abriendo álbum…');
    try {
      final songs = await AudiusService.instance.albumSongs(album.id);
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _albums = [];
        _message = songs.isEmpty ? 'Álbum sin canciones disponibles' : album.title;
      });
    } catch (_) {
      if (mounted) setState(() => _message = 'Error de conexión');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.paddingOf(context).top + 64, 16, 140),
      children: [
        TextField(
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          decoration: const InputDecoration(
            hintText: 'Buscar canciones',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        if (_message.isNotEmpty)
          Padding(padding: const EdgeInsets.all(24), child: Text(_message)),
        for (final album in _albums)
          ListTile(
            leading: const Icon(Icons.album),
            title: Text(album.title),
            subtitle: Text('Álbum · ${album.artist}'),
            onTap: () => _openAlbum(album),
          ),
        for (var i = 0; i < _songs.length; i++)
          ListTile(
            title: Text(_songs[i].title),
            subtitle: Text(_songs[i].artist),
            onTap: () => widget.onPlay(_songs, i),
          ),
      ],
    );
  }
}
