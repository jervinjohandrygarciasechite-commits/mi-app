// Minirreproductor + barra de navegación flotantes con efecto glass.
// Requiere Flutter 3.27 o superior. Sin paquetes externos.
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'audius_service.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math';
import 'package:just_audio/just_audio.dart' show LoopMode, ProcessingState;
import 'package:shared_preferences/shared_preferences.dart';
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
            child: ColoredBox(
              color: Library.flag('Reducir transparencia', false)
                  ? const Color(0xFF161616)
                  : Colors.transparent,
              child:
                  Material(type: MaterialType.transparency, child: child),
            ),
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
    final held = (_drag != null || _touched) &&
        !Library.flag('Reducir animaciones', false);
    final v = widget.visibility;
    return Stack(
      clipBehavior: Clip.none, // La gota sobresale de la barra
      fit: StackFit.expand,
      children: [
        GlassCapsule(child: const SizedBox.expand()),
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
  await Library.load();
  bentoTheme.value = Library.flag('Tema Bento', false);
  if (Library.flag('Omitir silencios', false)) {
    AudiusService.instance.player.setSkipSilenceEnabled(true);
  }
  AudiusService.verifiedOnly = Library.flag('Solo artistas verificados', false);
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
  StreamSubscription<dynamic>? _end;
  StreamSubscription<Duration>? _save;

  @override
  void initState() {
    super.initState();
    _sub = AudiusService.instance.playingStream
        .listen((v) => setState(() => _playing = v));
    _end = AudiusService.instance.playerStateStream
        .map((s) => s.processingState)
        .distinct()
        .listen((state) {
      if (state == ProcessingState.completed &&
          Library.flag('Reproducción automática', true)) {
        _next();
      }
    });
    _track.addListener(_refresh);
    // Recupera la última sesión
    if (Library.flag('Continuar donde quedé', true) && _ids.isEmpty) {
      final (songs, index, at) = Library.session();
      if (songs.isNotEmpty) {
        _queue = songs;
        _ids = [for (final s in songs) s.id];
        _tracks = [for (final s in songs) (s.title, s.artist)];
        _track.value = index;
        _resumeAt = at;
        AudiusService.instance.remember(songs);
      }
    }
    _save = AudiusService.instance.positionStream.listen((p) {
      if (p.inSeconds > 0 && p.inSeconds % 5 == 0) Library.savePosition(p);
      _fade(p);
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    _end?.cancel();
    _save?.cancel();
    _track.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {});

  Widget _body() => switch (_tab) {
        1 => GenrePage(title: 'Explorar', onPlay: _play),
        2 => GenrePage(title: 'Radio', onPlay: _play, radio: true),
        3 => LibraryPage(onPlay: _play),
        4 => SearchPage(onPlay: _play),
        _ => bentoTheme.value
            ? BentoHome(onPlay: _play)
            : SongsPage(title: 'Inicio', onPlay: _play),
      };

  void _play(List<SongModel> songs, int index) {
    _queue = List.of(songs);
    _played.clear();
    AudiusService.instance.remember(songs);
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
      child: ValueListenableBuilder<bool>(
        valueListenable: bentoTheme,
        builder: (context, bento, scaffold) => Stack(children: [
          Positioned.fill(
              child: bento && !Library.flag('Negro puro', false)
                  ? const MeshBackground()
                  : const ColoredBox(color: Colors.black)),
          scaffold!,
        ]),
        child: Scaffold(
      backgroundColor: Colors.transparent,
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
            : _body(),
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
            cover: _queue.isEmpty || _queue[track].thumbnailUrl.isEmpty
                ? null
                : NetworkImage(_queue[track].thumbnailUrl),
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

  // Letra desde LRCLIB (base comunitaria): (momento, texto)
  List<(Duration?, String)> _lines = [];
  String _status = 'Buscando letra…';
  String? _lyricsFor;
  Duration _now = Duration.zero;
  final _currentKey = GlobalKey();
  int _shown = -1;

  Future<void> _loadLyrics(SongModel song) async {
    _lyricsFor = song.id;
    _lines = [];
    _status = 'Buscando letra…';
    _shown = -1;
    String clean(String t) => t
        .split(' - ')
        .last
        .replaceAll(RegExp(r'\s(ft|feat)\.?\s.*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'^\d+\s*[-.]\s*'), '')
        .replaceAll(RegExp(r'[\(\[].*?[\)\]]'), '')
        .trim()
        .toLowerCase();
    var lines = <(Duration?, String)>[];
    try {
      Future<List> ask(Map<String, String> query) async {
        final response = await http
            .get(Uri.https('lrclib.net', '/api/search', query))
            .timeout(const Duration(seconds: 15));
        return jsonDecode(utf8.decode(response.bodyBytes)) as List;
      }

      var results = await ask(
          {'track_name': clean(song.title), 'artist_name': song.artist});
      if (results.isEmpty) {
        results = await ask({'q': '${song.artist} ${clean(song.title)}'});
      }
      // Solo se acepta si la duración se parece, para no mostrar otra letra.
      for (final item in results) {
        final seconds = (item['duration'] as num? ?? 0).toDouble();
        if ((seconds - song.duration.inSeconds).abs() > 8) continue;
        final synced = item['syncedLyrics'] as String?;
        final plain = item['plainLyrics'] as String?;
        if (synced != null) {
          final format = RegExp(r'^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$');
          for (final row in synced.split('\n')) {
            final m = format.firstMatch(row);
            if (m == null) continue;
            final ms = int.parse(m[1]!) * 60000 +
                (double.parse(m[2]!) * 1000).round();
            lines.add((Duration(milliseconds: ms), m[3]!));
          }
        } else if (plain != null) {
          lines = [for (final row in plain.split('\n')) (null, row)];
        }
        if (lines.isNotEmpty) break;
      }
    } catch (_) {
      lines = [];
    }
    if (!mounted || _lyricsFor != song.id) return;
    setState(() {
      _lines = lines;
      _status = 'Letra no disponible para esta canción';
    });
  }

  Widget _lyricsView() {
    if (_lines.isEmpty) return Center(child: Text(_status));
    final current =
        _lines.lastIndexWhere((l) => l.$1 != null && l.$1! <= _now);
    if (current != _shown) {
      _shown = current;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final line = _currentKey.currentContext;
        if (line != null) {
          Scrollable.ensureVisible(line,
              alignment: 0.35, duration: const Duration(milliseconds: 300));
        }
      });
    }
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _lines.length; i++)
            InkWell(
              key: i == current ? _currentKey : null,
              onTap: () {
                final time = _lines[i].$1;
                if (time != null) AudiusService.instance.seek(time);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  _lines[i].$2,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: _lines[i].$1 == null || i == current
                        ? Colors.white
                        : Colors.white38,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _change(int step) => setState(() {
        _skip(step);
        _progress = 0;
      });

  late final StreamSubscription<Duration> _position;

  @override
  void initState() {
    super.initState();
    _position = AudiusService.instance.positionStream.listen((p) {
      _now = p;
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

  Color? _tint;
  String _tintUrl = '';

  Future<void> _loadTint() async {
    if (!Library.flag('Colores según la portada', false) || _queue.isEmpty) {
      return;
    }
    final url = _queue[_track.value].thumbnailUrl;
    if (url.isEmpty || url == _tintUrl) return;
    _tintUrl = url;
    try {
      final scheme = await ColorScheme.fromImageProvider(
          provider: NetworkImage(url), brightness: Brightness.dark);
      if (mounted && url == _tintUrl) {
        setState(() => _tint = scheme.primaryContainer);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    _loadTint();
    if (_queue.isNotEmpty && _lyricsFor != _queue[_track.value].id) {
      _loadLyrics(_queue[_track.value]);
    }
    return Container(
      height: MediaQuery.sizeOf(context).height,
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _tint ?? const Color(0xFF122B3D),
            Color.lerp(_tint ?? const Color(0xFF39535E), Colors.black, 0.35)!,
            const Color(0xFF0C161D),
          ],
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
              child: _lyrics && _lines.isNotEmpty
                  ? KeyedSubtree(
                      key: const ValueKey('letra'), child: _lyricsView())
                  : _queue.isNotEmpty &&
                          _queue[_track.value].thumbnailUrl.isNotEmpty
                      ? Center(
                          child: AnimatedScale(
                            scale: !_playing &&
                                    Library.flag('Portada animada', false)
                                ? 0.85
                                : 1,
                            duration: const Duration(milliseconds: 350),
                            child: AspectRatio(
                              aspectRatio:
                                  Library.flag('Portada alta', false) ? 3 / 4 : 1,
                              child: Image.network(
                                  _queue[_track.value].thumbnailUrl,
                                  fit: BoxFit.cover),
                            ),
                          ))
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
          if (Library.flag('Visualizador', true) &&
                !Library.flag('Reducir animaciones', false))
            AudioVisualizer(playing: _playing),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_tracks[_track.value].$1,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(_tracks[_track.value].$2),
            trailing: _queue.isEmpty
                ? null
                : _icon(
                    Library.isFav(_queue[_track.value])
                        ? Icons.favorite
                        : Icons.favorite_border,
                    26,
                    () => setState(
                        () => Library.toggle(_queue[_track.value]))),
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
            _volumeLevel = v;
            AudiusService.instance.player.setVolume(v);
          }),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            if (_lines.isNotEmpty && Library.flag('Mostrar letras', true))
              _icon(_lyrics ? Icons.chat : Icons.chat_outlined, 24,
                  () => setState(() => _lyrics = !_lyrics)),
            _icon(_shuffle ? Icons.shuffle_on_outlined : Icons.shuffle, 24,
                () => setState(() => _shuffle = !_shuffle)),
            _icon(_repeat ? Icons.repeat_one_on_outlined : Icons.repeat, 24, () {
              setState(() => _repeat = !_repeat);
              AudiusService.instance.player
                  .setLoopMode(_repeat ? LoopMode.one : LoopMode.off);
            }),
            PopupMenuButton<int>(
              icon: const Icon(Icons.bedtime_outlined, color: Colors.white),
              onSelected: (min) {
                _sleep?.cancel();
                if (min > 0) {
                  _sleep = Timer(Duration(minutes: min),
                      () => AudiusService.instance.pause());
                }
              },
              itemBuilder: (_) => [
                for (final m in [0, 15, 30, 60])
                  PopupMenuItem(
                      value: m,
                      child: Text(m == 0 ? 'Sin temporizador' : '$m minutos')),
              ],
            ),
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
      (Icons.history, 'Continuar donde quedé', 'Recuerda canción y minuto', true),
      (Icons.playlist_play, 'Reproducción automática', 'Pasa a la siguiente', true),
      (Icons.auto_awesome, 'Música similar', 'Al terminar la lista', true),
      (Icons.verified_outlined, 'Solo artistas verificados', 'Menos resultados', false),
      (Icons.lyrics_outlined, 'Mostrar letras', 'Si la canción tiene', true),
      (Icons.dashboard_outlined, 'Tema Bento', 'Cristal y degradado', false),
      (Icons.graphic_eq, 'Visualizador', 'Animación al reproducir', true),
    ],
    [
      (Icons.source_outlined, 'Fuentes', '', ''),
      (Icons.play_circle_outline, 'Reproducción', '', ''),
      (Icons.brush_outlined, 'Apariencia', '', ''),
      (Icons.shield_outlined, 'Privacidad', '', ''),
    ],
  ],
  'Fuentes': [[
    (Icons.graphic_eq, 'Audius', 'Fuente de música en uso', 'Activo'),
  ]],
  'Reproducción': [[
    (Icons.compare_arrows, 'Fundido entre canciones', 'Sube y baja el volumen', false),
    (Icons.fast_forward, 'Omitir silencios', 'Salta partes mudas', false),
    (Icons.headphones, 'Pausa al desconectar audífonos', 'Siempre activa', ''),
  ]],
  'Apariencia': [[
    (Icons.palette_outlined, 'Colores según la portada', 'En el reproductor', false),
    (Icons.aspect_ratio, 'Portada alta', 'Formato 3:4', false),
    (Icons.animation, 'Portada animada', 'Se encoge al pausar', false),
    (Icons.contrast, 'Negro puro', 'Apaga el fondo de colores', false),
    (Icons.blur_off, 'Reducir transparencia', 'Barras opacas', false),
    (Icons.motion_photos_off_outlined, 'Reducir animaciones', 'Sin gota ni visualizador', false),
  ]],
  'Privacidad': [[
    (Icons.history_toggle_off, 'Pausar historial de escucha', 'No guarda recientes', false),
    (Icons.manage_search, 'Pausar historial de búsqueda', 'No guarda búsquedas', false),
    (Icons.delete_outline, 'Borrar historial', 'Escucha y búsquedas', ''),
  ]],
};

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
        value: Library.flag(title, control),
        onChanged: (v) => setState(() => Library.setFlag(title, v)),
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
      onTap: () {
        if (_settings.containsKey(title)) {
          widget.onOpen(title);
          return;
        }
        final clear = title == 'Borrar historial';
        if (clear) Library.clearHistory();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(clear ? 'Historial borrado' : 'Siempre activo')));
      },
    );
  }
}

// ---------------- Cola y gestos ----------------

var _tracks = <(String, String)>[('Elige una canción', 'Pestaña Buscar')];
var _ids = <String>[];
final _track = ValueNotifier<int>(0);

var _queue = <SongModel>[];
var _shuffle = false;
var _resumeAt = Duration.zero;
final _played = <int>{};
var _repeat = false;
var _volumeLevel = 1.0;

/// Sube el volumen al empezar y lo baja en los últimos 3 segundos.
void _fade(Duration position) {
  if (!Library.flag('Fundido entre canciones', false)) return;
  final player = AudiusService.instance.player;
  final total = player.duration;
  if (total == null) return;
  final edge = min(position.inMilliseconds,
      total.inMilliseconds - position.inMilliseconds);
  player.setVolume((edge / 3000).clamp(0.05, 1.0) * _volumeLevel);
}
Timer? _sleep;

void _skip(int step) {
  if (_shuffle && step > 0) {
    _played.add(_track.value);
    var left = [
      for (var i = 0; i < _tracks.length; i++)
        if (!_played.contains(i)) i
    ];
    if (left.isEmpty) {
      _played.clear();
      left = [for (var i = 0; i < _tracks.length; i++) i];
    }
    _track.value = left[Random().nextInt(left.length)];
  } else {
    _track.value = (_track.value + step) % _tracks.length;
  }
  _start(_track.value);
}

/// Avanza; si la lista se acabó, antes añade canciones parecidas.
Future<void> _next() async {
  final ended = _shuffle
      ? _played.length >= _tracks.length - 1
      : _track.value == _tracks.length - 1;
  if (ended && !_repeat && Library.flag('Música similar', true)) {
    await _addSimilar();
  }
  _skip(1);
}

/// Mismo artista y mismo género, sin repetir las de la lista.
Future<void> _addSimilar() async {
  if (_queue.isEmpty) return;
  final song = _queue[_track.value];
  final audio = AudiusService.instance;
  try {
    final found = [
      ...(await audio.searchSongs(song.artist)).take(10),
      if (song.genre.isNotEmpty)
        ...((await audio.trending(song.genre))..shuffle()).take(15),
    ];
    final seen = {for (final s in _queue) s.id};
    final fresh = [
      for (final s in found)
        if (seen.add(s.id)) s
    ];
    if (fresh.isEmpty) return;
    audio.remember(fresh);
    _queue = [..._queue, ...fresh];
    _ids = [for (final s in _queue) s.id];
    _tracks = [for (final s in _queue) (s.title, s.artist)];
  } catch (e) {
    debugPrint('Sin canciones similares: $e');
  }
}

Future<void> _start(int index) async {
  if (_ids.isEmpty) return;
  if (index < _queue.length) {
    Library.addRecent(_queue[index]);
    Library.saveSession(_queue, index);
  }
  _resumeAt = Duration.zero;
  try {
    await AudiusService.instance.playSong(_ids[index]);
  } catch (e) {
    debugPrint('No se pudo reproducir: $e');
  }
}

void _toggle() {
  final audio = AudiusService.instance;
  if (audio.player.audioSource == null) {
    final at = _resumeAt;
    _start(_track.value).then((_) => audio.seek(at));
  } else if (audio.player.playing) {
    Library.savePosition(audio.player.position);
    audio.pause();
  } else {
    audio.resume();
  }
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
  List<(String, String, String)> _artists = [];
  Timer? _typing;
  (String, String, String)? _profile;
  int _request = 0; // Descarta respuestas atrasadas

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  /// Busca solo, medio segundo después de dejar de escribir.
  void _suggest(String text) {
    _typing?.cancel();
    if (text.trim().length < 2) return;
    _typing = Timer(const Duration(milliseconds: 500), () => _search(text));
  }

  Future<void> _openArtist(String id, String name) async {
    _typing?.cancel();
    final request = ++_request;
    setState(() => _message = 'Abriendo artista…');
    try {
      final audio = AudiusService.instance;
      final own = await audio.artistSongs(id);
      final albums = await audio.searchAlbums(name);
      final photo = [..._artists, if (_profile != null) _profile!]
          .where((a) => a.$1 == id)
          .firstOrNull
          ?.$3;
      if (!mounted || request != _request) return;
      setState(() {
        _profile = (id, name, photo ?? '');
        _artists = [];
        _albums = albums.where((a) => a.artist == name).toList();
        _songs = [
          ...own,
        ];
        _message = '$name · ${_songs.length} canciones';
      });
    } catch (_) {
      if (mounted) setState(() => _message = 'Error de conexión');
    }
  }
  String _message = 'Escribe y toca buscar';

  Future<void> _search(String text) async {
    final request = ++_request;
    setState(() => _message = 'Buscando…');
    try {
      final artists = await AudiusService.instance.searchArtists(text);
      final songs = await AudiusService.instance.searchSongs(text);
      final albums = await AudiusService.instance.searchAlbums(text);
      // Si lo escrito es un artista, primero va su perfil y su música
      final query = text.trim().toLowerCase();
      final match = artists
              .where((a) => a.$2.toLowerCase() == query)
              .firstOrNull ??
          artists.where((a) => a.$2.toLowerCase().startsWith(query)).firstOrNull;
      final own = match == null
          ? <SongModel>[]
          : await AudiusService.instance.artistSongs(match.$1);
      final ids = {for (final s in own) s.id};
      if (!mounted || request != _request) return;
      setState(() {
        _profile = match;
        _artists = artists.where((a) => a.$1 != match?.$1).toList();
        _songs = [...own, ...songs.where((s) => !ids.contains(s.id))];
        _albums = albums;
        _message = _songs.isEmpty && albums.isEmpty && artists.isEmpty
            ? 'Sin resultados'
            : '';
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
          onSubmitted: (text) {
            Library.addSearch(text);
            _search(text);
          },
          onChanged: _suggest,
          decoration: const InputDecoration(
            hintText: 'Buscar canciones',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        if (_message.isNotEmpty)
          Padding(padding: const EdgeInsets.all(24), child: Text(_message)),
        if (_songs.isEmpty && _profile == null)
          Wrap(spacing: 8, children: [
            for (final text in Library.searches)
              ActionChip(label: Text(text), onPressed: () => _search(text)),
          ]),
        if (_profile case (final id, final name, final photo)) ...[
          const SizedBox(height: 16),
          InkWell(
            onTap: () => _openArtist(id, name),
            child: Column(children: [
              CircleAvatar(
                radius: 64,
                backgroundImage: photo.isEmpty ? null : NetworkImage(photo),
                child: photo.isEmpty ? const Icon(Icons.person, size: 56) : null,
              ),
              const SizedBox(height: 10),
              Text(name,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800)),
              const Text('Artista'),
            ]),
          ),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < _songs.length; i++)
          songTile(_songs, i, widget.onPlay),
        for (final album in _albums)
          ListTile(
            leading: album.art.isEmpty
                ? const Icon(Icons.album)
                : Image.network(album.art, width: 56, height: 56),
            title: Text(album.title),
            subtitle: Text('Álbum · ${album.artist}'),
            onTap: () => _openAlbum(album),
          ),
        for (final (id, name, photo) in _artists)
          ListTile(
            leading: CircleAvatar(
              radius: 28,
              backgroundImage: photo.isEmpty ? null : NetworkImage(photo),
              child: photo.isEmpty ? const Icon(Icons.person) : null,
            ),
            title: Text(name),
            subtitle: const Text('Artista'),
            onTap: () => _openArtist(id, name),
          ),
      ],
    );
  }
}

// ---------------- Guardado ----------------

class Library {
  static late SharedPreferences _prefs;
  static var favorites = <SongModel>[];
  static var recent = <SongModel>[];

  static Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    favorites = _read('favorites');
    recent = _read('recent');
  }

  static List<SongModel> _read(String key) => [
        for (final text in _prefs.getStringList(key) ?? <String>[])
          _decode(jsonDecode(text) as Map<String, dynamic>)
      ];

  static SongModel _decode(Map<String, dynamic> m) => SongModel(
      id: m['id'],
      title: m['title'],
      artist: m['artist'],
      thumbnailUrl: m['art'],
      duration: Duration(seconds: m['seconds']),
      genre: m['genre'] ?? '');

  static void _save(String key, List<SongModel> songs) =>
      _prefs.setStringList(key, [
        for (final s in songs)
          jsonEncode({
            'id': s.id,
            'title': s.title,
            'artist': s.artist,
            'art': s.thumbnailUrl,
            'seconds': s.duration.inSeconds,
            'genre': s.genre,
          })
      ]);

  static bool isFav(SongModel s) => favorites.any((f) => f.id == s.id);

  static void toggle(SongModel s) {
    isFav(s) ? favorites.removeWhere((f) => f.id == s.id) : favorites.insert(0, s);
    _save('favorites', favorites);
  }

  static bool flag(String key, Object fallback) =>
      _prefs.getBool(key) ?? fallback == true;

  static void setFlag(String key, bool value) {
    final player = AudiusService.instance.player;
    if (key == 'Omitir silencios') player.setSkipSilenceEnabled(value);
    if (key == 'Fundido entre canciones' && !value) player.setVolume(_volumeLevel);
    _prefs.setBool(key, value);
    if (key == 'Tema Bento') bentoTheme.value = value;
    if (key == 'Solo artistas verificados') AudiusService.verifiedOnly = value;
  }

  static void saveSession(List<SongModel> songs, int index) {
    final from = index > 25 ? index - 25 : 0;
    _save('session', songs.skip(from).take(50).toList());
    _prefs.setInt('index', index - from);
    _prefs.setInt('position', 0);
  }

  static void savePosition(Duration p) => _prefs.setInt('position', p.inSeconds);

  static (List<SongModel>, int, Duration) session() {
    final songs = _read('session');
    final index = _prefs.getInt('index') ?? 0;
    return (
      songs,
      index < songs.length ? index : 0,
      Duration(seconds: _prefs.getInt('position') ?? 0)
    );
  }

  static List<String> get searches => _prefs.getStringList('searches') ?? [];

  static void addSearch(String text) {
    final value = text.trim();
    if (value.isEmpty || flag('Pausar historial de búsqueda', false)) return;
    _prefs.setStringList('searches',
        [value, ...searches.where((s) => s != value)].take(10).toList());
  }

  static void clearHistory() {
    _prefs.remove('searches');
    recent.clear();
    _prefs.remove('recent');
    _prefs.remove('session');
  }

  static void addRecent(SongModel s) {
    if (flag('Pausar historial de escucha', false)) return;
    recent.removeWhere((r) => r.id == s.id);
    recent.insert(0, s);
    if (recent.length > 30) recent.removeLast();
    _save('recent', recent);
  }
}

// ---------------- Pantallas ----------------

typedef OnPlay = void Function(List<SongModel>, int);

Widget songTile(List<SongModel> songs, int i, OnPlay onPlay) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox.square(
          dimension: 58,
          child: songs[i].thumbnailUrl.isEmpty
              ? const Icon(Icons.music_note)
              : Image.network(songs[i].thumbnailUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.music_note)),
        ),
      ),
      title: Text(songs[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(songs[i].artist),
      onTap: () => onPlay(songs, i),
    );

Widget pageList(BuildContext context, String title, List<Widget> children) =>
    ListView(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.paddingOf(context).top + 56, 16, 140),
      children: [
        Text(title,
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        ...children,
      ],
    );

class SongsPage extends StatefulWidget {
  const SongsPage(
      {super.key, required this.title, required this.onPlay, this.genre});
  final String title;
  final String? genre;
  final OnPlay onPlay;

  @override
  State<SongsPage> createState() => _SongsPageState();
}

class _SongsPageState extends State<SongsPage> {
  late var _future = AudiusService.instance.trending(widget.genre);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SongModel>>(
        future: _future,
        builder: (context, snap) {
          final songs = snap.data ?? [];
          return pageList(context, widget.title, [
            if (snap.connectionState != ConnectionState.done)
              const LinearProgressIndicator()
            else if (snap.hasError)
              TextButton(
                onPressed: () => setState(() {
                  _future = AudiusService.instance.trending(widget.genre);
                }),
                child: const Text('Error de conexión. Reintentar'),
              ),
            if (songs.isNotEmpty)
              FilledButton.icon(
                icon: const Icon(Icons.shuffle),
                label: const Text('Mezclar'),
                onPressed: () => widget.onPlay(List.of(songs)..shuffle(), 0),
              ),
            for (var i = 0; i < songs.length; i++)
              songTile(songs, i, widget.onPlay),
          ]);
        },
      );
}

class GenrePage extends StatelessWidget {
  const GenrePage(
      {super.key, required this.title, required this.onPlay, this.radio = false});
  final String title;
  final OnPlay onPlay;
  final bool radio;

  static const _genres = [
    ('Latina', 'Latin'), ('Hip hop', 'Hip-Hop/Rap'), ('Pop', 'Pop'),
    ('Rock', 'Rock'), ('Electrónica', 'Electronic'), ('R&B y soul', 'R&B/Soul'),
    ('Reggae', 'Reggae'), ('Metal', 'Metal'), ('Jazz', 'Jazz'),
    ('Clásica', 'Classical'), ('Lo-Fi', 'Lo-Fi'), ('Country', 'Country'),
  ];

  Future<void> _open(BuildContext context, String name, String genre) async {
    if (!radio) {
      await Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (c) => Scaffold(
                    appBar: AppBar(backgroundColor: Colors.transparent),
                    body: SongsPage(
                        title: name,
                        genre: genre,
                        onPlay: (songs, i) => onPlay(songs, i)),
                  )));
      return;
    }
    try {
      final songs = await AudiusService.instance.trending(genre);
      if (songs.isNotEmpty) onPlay(songs..shuffle(), 0);
    } catch (e) {
      debugPrint('Radio: $e');
    }
  }

  @override
  Widget build(BuildContext context) => pageList(context, title, [
        GridView.count(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          childAspectRatio: 1.7,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (final (i, g) in _genres.indexed)
              Material(
                color: Colors.primaries[(i * 5) % Colors.primaries.length]
                    .shade700,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () => _open(context, g.$1, g.$2),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: radio
                        ? _RadioLabel(name: g.$1, genre: g.$2)
                        : Text(g.$1,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
          ],
        ),
      ]);
}

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key, required this.onPlay});
  final OnPlay onPlay;

  @override
  Widget build(BuildContext context) => pageList(context, 'Biblioteca', [
        for (final (name, songs) in [
          ('Favoritos', Library.favorites),
          ('Escuchado recientemente', Library.recent),
        ]) ...[
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(name,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          ),
          if (songs.isEmpty) const Text('Todavía no hay canciones'),
          for (var i = 0; i < songs.length; i++)
            songTile(List.of(songs), i, onPlay),
        ],
      ]);
}

class _RadioLabel extends StatefulWidget {
  const _RadioLabel({required this.name, required this.genre});
  final String name, genre;

  @override
  State<_RadioLabel> createState() => _RadioLabelState();
}

class _RadioLabelState extends State<_RadioLabel> {
  late final _top = AudiusService.instance
      .trending(widget.genre)
      .then<SongModel?>((l) => l.isEmpty ? null : l.first)
      .catchError((_) => null);

  @override
  Widget build(BuildContext context) => FutureBuilder<SongModel?>(
        future: _top,
        builder: (context, snap) {
          final song = snap.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.name,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
              const Spacer(),
              if (song != null)
                Row(children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundImage: song.thumbnailUrl.isEmpty
                        ? null
                        : NetworkImage(song.thumbnailUrl),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(song.artist,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ]),
            ],
          );
        },
      );
}

// ---------------- Tema Bento ----------------

final bentoTheme = ValueNotifier<bool>(false);

/// Degradado de malla (manchas de color) con grano.
class MeshBackground extends StatelessWidget {
  const MeshBackground({super.key});

  @override
  Widget build(BuildContext context) => const RepaintBoundary(
        child: CustomPaint(painter: _MeshPainter(), size: Size.infinite),
      );
}

class _MeshPainter extends CustomPainter {
  const _MeshPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(area, Paint()..color = const Color(0xFF0B0820));
    const blobs = [
      (Alignment(-0.9, -0.8), Color(0xFF7C3AED)),
      (Alignment(1.0, -0.3), Color(0xFF06B6D4)),
      (Alignment(-0.8, 0.5), Color(0xFFDB2777)),
      (Alignment(0.8, 1.0), Color(0xFF2563EB)),
    ];
    for (final (where, color) in blobs) {
      final center = where.alongSize(size);
      final rect = Rect.fromCircle(center: center, radius: size.width * 0.9);
      canvas.drawRect(
        area,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.75), color.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }
    final random = Random(7); // Semilla fija: el grano no parpadea
    final grain = [
      for (var i = 0; i < 9000; i++)
        Offset(random.nextDouble() * size.width,
            random.nextDouble() * size.height)
    ];
    canvas.drawPoints(
      PointMode.points,
      grain,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.13)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BentoHome extends StatefulWidget {
  const BentoHome({super.key, required this.onPlay});
  final OnPlay onPlay;

  @override
  State<BentoHome> createState() => _BentoHomeState();
}

class _BentoHomeState extends State<BentoHome> {
  var _future = AudiusService.instance.trending();

  Widget _tile(List<SongModel> songs, int i, double height) {
    if (i >= songs.length) return SizedBox(height: height);
    final song = songs[i];
    final radius = BorderRadius.circular(24);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Material(
          color: Colors.white.withValues(alpha: 0.10),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: InkWell(
            onTap: () => widget.onPlay(songs, i),
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: song.thumbnailUrl.isEmpty
                            ? const Center(child: Icon(Icons.music_note))
                            : Image.network(song.thumbnailUrl,
                                width: double.infinity, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SongModel>>(
        future: _future,
        builder: (context, snap) {
          final songs = snap.data ?? [];
          const gap = SizedBox(width: 10, height: 10);
          return pageList(context, 'Inicio', [
            if (snap.connectionState != ConnectionState.done)
              const LinearProgressIndicator()
            else if (snap.hasError)
              TextButton(
                onPressed: () => setState(() {
                  _future = AudiusService.instance.trending();
                }),
                child: const Text('Error de conexión. Reintentar'),
              ),
            // Bloques de cinco: grande, dos pequeños y dos medianos
            for (var i = 0; i < songs.length && i < 25; i += 5) ...[
              _tile(songs, i, 300),
              gap,
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: _tile(songs, i + 1, 230)),
                gap,
                Expanded(flex: 2, child: _tile(songs, i + 2, 230)),
              ]),
              gap,
              Row(children: [
                Expanded(child: _tile(songs, i + 3, 180)),
                gap,
                Expanded(child: _tile(songs, i + 4, 180)),
              ]),
              gap,
            ],
          ]);
        },
      );
}

// ---------------- Visualizador ----------------

/// Cápsula de cristal con cuatro barras y olas de colores.
/// Es una animación: no analiza el sonido real.
class AudioVisualizer extends StatefulWidget {
  const AudioVisualizer({super.key, required this.playing});
  final bool playing;

  @override
  State<AudioVisualizer> createState() => _AudioVisualizerState();
}

class _AudioVisualizerState extends State<AudioVisualizer>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
      vsync: this, duration: const Duration(seconds: 4));

  void _sync() => widget.playing ? _clock.repeat() : _clock.stop();

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(AudioVisualizer old) {
    super.didUpdateWidget(old);
    if (old.playing != widget.playing) _sync();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(48),
        child: Container(
          height: 96,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.black26,
            borderRadius: BorderRadius.circular(48),
            border: Border.all(color: Colors.white24),
          ),
          child: RepaintBoundary(
            child: CustomPaint(painter: _VisualizerPainter(_clock)),
          ),
        ),
      );
}

class _VisualizerPainter extends CustomPainter {
  _VisualizerPainter(this.clock) : super(repaint: clock);
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 2 * pi;
    const colors = [Color(0xFF2563EB), Color(0xFF22C55E), Color(0xFFFACC15),
      Color(0xE6FFFFFF)];
    for (var w = 0; w < colors.length; w++) {
      final path = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += 6) {
        final k = x / size.width;
        final wave = sin(k * (5 + w) + t * (w.isEven ? 2 : -3) + w) +
            sin(k * 11 - t * (w + 1));
        final y = size.height * (0.72 + w * 0.05) -
            wave * 9 * sin(k * pi);
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = colors[w]);
    }
    final bar = Paint()..color = const Color(0xFFBDF4FF);
    for (var i = 0; i < 4; i++) {
      final level = 0.5 + 0.5 * sin(t * (3 + i) + i * 1.7);
      final height = 16 + 30 * level;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(size.width / 2 + (i - 1.5) * 28, 34),
              width: 18,
              height: height),
          const Radius.circular(9),
        ),
        bar,
      );
    }
  }

  @override
  bool shouldRepaint(_VisualizerPainter old) => false;
}
