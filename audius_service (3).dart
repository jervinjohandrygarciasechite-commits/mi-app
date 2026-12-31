// Búsqueda y reproducción en segundo plano con el catálogo de Audius.
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

class SongModel {
  const SongModel({
    required this.id,
    required this.title,
    required this.artist,
    required this.thumbnailUrl,
    required this.duration,
    this.genre = '',
  });

  final String genre;

  final String id;
  final String title;
  final String artist;
  final String thumbnailUrl; // Vacío si la canción no tiene portada
  final Duration duration;
}

class AlbumModel {
  const AlbumModel(this.id, this.title, this.artist, this.art);
  final String id, title, artist, art;
}

class AudiusService {
  AudiusService._();
  static final AudiusService instance = AudiusService._();

  static const _gateway = 'https://api.audius.co'; // Base oficial
  static const _appName = 'MiAppMusica';
  static const _apiKey = ''; // Opcional: clave gratuita de Audius
  static const _maxDuration = Duration(minutes: 10);

  /// Llamar una vez en main(), antes de runApp().
  static Future<void> init() => JustAudioBackground.init(
        androidNotificationChannelId: 'com.example.app.audio',
        androidNotificationChannelName: 'Reproducción de música',
        androidNotificationOngoing: true,
      );

  static final _notOriginal = RegExp(
    r'\b(remix|rmx|mix|edit|bootleg|mashup|cover|karaoke|flip|sped up|slowed|nightcore)\b',
    caseSensitive: false,
  );

  String? _host;
  static bool verifiedOnly = false;

  /// Pide la lista de nodos y elige uno al azar. Si no llega una lista,
  /// usa la base oficial de la API.
  Future<String> _resolveHost() async {
    return _gateway;
    try {
      final response = await http
          .get(Uri.parse(_gateway))
          .timeout(const Duration(seconds: 8));
      final hosts = (jsonDecode(response.body)['data'] as List)
          .whereType<String>()
          .where((h) => h.startsWith('https://'))
          .toList();
      return _host = hosts[Random().nextInt(hosts.length)];
    } catch (_) {
      return _host = _gateway;
    }
  }

  Uri _url(String host, String path, [Map<String, String> query = const {}]) =>
      Uri.parse('$host$path')
          .replace(queryParameters: {...query, 'app_name': _appName});

  final AudioPlayer player = AudioPlayer();
  final Map<String, SongModel> _known = {};

  Stream<Duration> get positionStream => player.positionStream;
  Stream<Duration> get bufferedPositionStream => player.bufferedPositionStream;
  Stream<Duration?> get durationStream => player.durationStream;
  Stream<bool> get playingStream => player.playingStream;
  Stream<PlayerState> get playerStateStream => player.playerStateStream;

  /// Lanza una excepción si falla la red: captúrala en tu widget.
  Future<List> _get(String path, [Map<String, String> query = const {}]) async {
    final response = await http.get(
      _url(await _resolveHost(), path, query),
      headers: {if (_apiKey.isNotEmpty) 'x-api-key': _apiKey},
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      _host = null; // En el próximo intento se elige otro host
      throw Exception('Error de búsqueda (${response.statusCode})');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    return body['data'] as List? ?? const [];
  }

  Future<List<SongModel>> searchSongs(String query) async {
    final text = query.trim();
    if (text.isEmpty) return [];
    final songs = _parse(await _get('/v1/tracks/search', {'query': text, 'limit': '100'}));
    // Primero las subidas por el propio cantante y las cuentas verificadas.
    final wanted = text.toLowerCase();
    int score(SongModel s) =>
        (s.artist.toLowerCase().contains(wanted) ? 2 : 0) +
        (_verified.contains(s.id) ? 1 : 0);
    return [
      for (var points = 3; points >= 0; points--)
        ...songs.where((s) => score(s) == points),
    ];
  }

  Future<List<AlbumModel>> searchAlbums(String query) async {
    final text = query.trim();
    if (text.isEmpty) return [];
    final items = await _get('/v1/playlists/search', {'query': text});
    return [
      for (final item in items)
        if (item['is_album'] == true)
          AlbumModel(
            '${item['id']}',
            '${item['playlist_name'] ?? 'Álbum'}',
            '${item['user']?['name'] ?? ''}',
            '${item['artwork']?['150x150'] ?? ''}',
          ),
    ];
  }

  Future<List<SongModel>> albumSongs(String albumId) async =>
      _parse(await _get('/v1/playlists/$albumId/tracks'));

  Future<List<SongModel>> trending([String? genre]) async => _parse(await _get(
      '/v1/tracks/trending', {'limit': '100', if (genre != null) 'genre': genre}));

  /// Para canciones guardadas: así la notificación muestra sus datos.
  void remember(List<SongModel> songs) {
    for (final s in songs) {
      _known[s.id] = s;
    }
  }

  /// Cada artista es (id, nombre).
  Future<List<(String, String, String)>> searchArtists(String query) async => [
        for (final u in (await _get('/v1/users/search', {'query': query.trim()}))
            .take(5))
          ('${u['id']}', '${u['name']}', '${u['profile_picture']?['150x150'] ?? ''}'),
      ];

  Future<List<SongModel>> artistSongs(String userId) async =>
      _parse(await _get('/v1/users/$userId/tracks', {'limit': '100'}));

  final Set<String> _verified = {};

  List<SongModel> _parse(List items) {
    final songs = <SongModel>[];
    final others = <SongModel>[];
    final seen = <String>{}; // Evita canciones repetidas
    for (final item in items) {
      if (item['is_streamable'] == false) continue;
      // Remix marcado por el autor o indicado en el título.
      final parents = item['remix_of']?['tracks'] as List?;
      if (parents != null && parents.isNotEmpty) continue;
      if (_notOriginal.hasMatch('${item['title']}')) continue;
      final duration = Duration(seconds: (item['duration'] as num? ?? 0).round());
      if (duration == Duration.zero || duration > _maxDuration) continue;

      final song = SongModel(
        id: '${item['id']}',
        title: '${item['title'] ?? 'Sin título'}',
        artist: '${item['user']?['name'] ?? 'Artista desconocido'}',
        thumbnailUrl: '${item['artwork']?['480x480'] ?? ''}',
        duration: duration,
        genre: '${item['genre'] ?? ''}',
      );
      _known[song.id] = song;
      if (item['user']?['is_verified'] == true) _verified.add(song.id);
      if (!seen.add('${song.title}|${song.artist}'.toLowerCase().trim())) continue;
      (item['user']?['is_verified'] == true ? songs : others).add(song);
    }
    // Primero las de artistas verificados
    return [...songs, if (!verifiedOnly) ...others];
  }

  /// Recibe el id de un SongModel devuelto por searchSongs.
  Future<void> playSong(String songId) async {
    final song = _known[songId];
    final uri = _url(await _resolveHost(), '/v1/tracks/$songId/stream');

    await player.setAudioSource(
      AudioSource.uri(
        uri,
        tag: MediaItem(
          id: songId,
          title: song?.title ?? 'Canción',
          artist: song?.artist,
          duration: song?.duration,
          artUri: (song?.thumbnailUrl.isNotEmpty ?? false)
              ? Uri.parse(song!.thumbnailUrl)
              : null,
        ),
      ),
    );
    // play() termina al acabar la canción, por eso no se espera.
    player.play();
  }

  Future<void> pause() => player.pause();
  Future<void> resume() => player.play();
  Future<void> seek(Duration position) => player.seek(position);
  Future<void> dispose() => player.dispose();
}
