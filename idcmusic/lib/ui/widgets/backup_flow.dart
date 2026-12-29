import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/service/backup_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:church_of_christ/utils/app_share.dart';
import 'package:share_plus/share_plus.dart';

enum _ImportMode { merge, replace }

/// Exportar e importar el respaldo de favoritas, listas y notas desde Ajustes.
class BackupFlow {
  BackupFlow._();

  /// Escribe el respaldo en un archivo temporal y abre el menú de compartir
  /// para guardarlo (Drive, correo, WhatsApp…).
  static Future<void> exportBackup(BuildContext context) async {
    final favorites = context.read<FavoriteModel>();
    final playlists = context.read<PlaylistsModel>();
    final notes = context.read<SongNotesModel>();
    final daily = context.read<DailyMessageModel?>();
    final repertoires = context.read<RepertoiresModel?>();
    final musicData = context.read<SongMusicDataModel?>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await favorites.load();
      // El provider de listas es perezoso: puede no haberse cargado aún.
      if (!playlists.isLoaded) await playlists.load();
      if (!notes.isLoaded) await notes.load();
      if (repertoires != null && !repertoires.isLoaded) await repertoires.load();
      await musicData?.ready;
      final now = DateTime.now();
      final json = BackupService.encode(
        favorites: favorites.favoriteSong,
        playlists: playlists.playlists,
        notes: notes.notes,
        messages: daily?.saved ?? const [],
        repertoires: repertoires?.repertoires ?? const [],
        musicData: musicData?.toBackupJson(),
        now: now,
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${BackupService.fileName(now)}');
      await file.writeAsString(json);
      final nf = favorites.favoriteSong.length;
      final nl = playlists.length;
      await AppShare.share(ShareParams(
        subject: 'Respaldo de Acaplayer',
        text: 'Respaldo de Acaplayer: ${_count(nf, 'favorita', 'favoritas')} y '
            '${_count(nl, 'lista', 'listas')}. Ábrelo desde General › Historial y respaldo › Importar respaldo.',
        files: [XFile(file.path, mimeType: 'application/json')],
      ));
    } catch (e) {
      debugPrint('exportar respaldo: $e');
      messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo crear el respaldo')));
    }
  }

  /// Elige un archivo, lo valida y pregunta si combinar o reemplazar.
  static Future<void> importBackup(BuildContext context) async {
    final favorites = context.read<FavoriteModel>();
    final playlists = context.read<PlaylistsModel>();
    final notes = context.read<SongNotesModel>();
    final daily = context.read<DailyMessageModel?>();
    final repertoires = context.read<RepertoiresModel?>();
    final musicData = context.read<SongMusicDataModel?>();
    final messenger = ScaffoldMessenger.of(context);
    void toast(String msg) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));

    final BackupData data;
    try {
      // FileType.any: varios selectores de Android no marcan los .json con
      // su tipo y los dejarían en gris; el contenido se valida al leerlo.
      final picked = await FilePicker.platform.pickFiles(type: FileType.any);
      final file = picked?.files.single;
      if (file == null) return;
      final raw = file.path != null
          ? await File(file.path!).readAsString()
          : utf8.decode(file.bytes ?? const []);
      data = BackupService.decode(raw);
    } on BackupFormatException catch (e) {
      toast(e.message);
      return;
    } catch (e) {
      debugPrint('importar respaldo: $e');
      toast('No se pudo leer el archivo');
      return;
    }
    if (data.isEmpty) {
      toast('El respaldo está vacío');
      return;
    }
    if (!context.mounted) return;

    final mode = await _askMode(context, data);
    if (mode == null || !context.mounted) return;
    await favorites.load();
    if (!playlists.isLoaded) await playlists.load();
    if (!notes.isLoaded) await notes.load();
    if (repertoires != null && !repertoires.isLoaded) await repertoires.load();
    await musicData?.ready;

    if (mode == _ImportMode.replace) {
      if (!context.mounted || !await _confirmReplace(context)) return;
      favorites.setFavorites(List.of(data.favorites));
      await favorites.saveData();
      await playlists.replaceAll(data.playlists);
      // Un respaldo anterior a las notas no las trae: se conservan las del teléfono.
      if (data.notes.isNotEmpty) await notes.replaceAll(data.notes);
      if (data.messages.isNotEmpty) await daily?.replaceSaved(data.messages);
      if (data.repertoires.isNotEmpty) await repertoires?.replaceAll(data.repertoires);
      final music = data.musicData;
      if (music != null && music.isNotEmpty) await musicData?.replaceWithBackup(music);
      toast('Restauradas ${_count(data.favorites.length, 'favorita', 'favoritas')}, '
          '${_count(data.playlists.length, 'lista', 'listas')} '
          'y ${_count(data.notes.length, 'nota', 'notas')}');
      return;
    }

    final r = BackupService.merge(
      favorites: favorites.favoriteSong,
      playlists: playlists.playlists,
      notes: notes.notes,
      messages: daily?.saved ?? const [],
      repertoires: repertoires?.repertoires ?? const [],
      musicData: musicData?.toBackupJson() ?? const {},
      incoming: data,
    );
    favorites.setFavorites(r.favorites);
    await favorites.saveData();
    await playlists.replaceAll(r.playlists);
    if (r.importedNotes > 0) await notes.replaceAll(r.notes);
    if (r.importedMessages > 0) await daily?.replaceSaved(r.messages);
    if (r.importedRepertoires > 0) await repertoires?.replaceAll(r.repertoires);
    if (r.importedMusicData > 0) await musicData?.mergeBackup(r.musicData);
    toast(r.addedFavorites == 0 &&
            r.importedPlaylists == 0 &&
            r.importedNotes == 0 &&
            r.importedMessages == 0 &&
            r.importedRepertoires == 0 &&
            r.importedMusicData == 0
        ? 'Ya tenías todo lo que trae el respaldo'
        : 'Importadas ${_count(r.addedFavorites, 'favorita', 'favoritas')}, '
            '${_count(r.importedPlaylists, 'lista', 'listas')} '
            'y ${_count(r.importedNotes, 'nota', 'notas')}'
            '${r.importedMessages == 0 ? '' : ' (más ${_count(r.importedMessages, 'mensaje guardado', 'mensajes guardados')})'}'
            '${r.importedRepertoires == 0 ? '' : ' y ${_count(r.importedRepertoires, 'repertorio', 'repertorios')}'}'
            '${r.importedMusicData == 0 ? '' : ' y datos musicales de ${_count(r.importedMusicData, 'canto', 'cantos')}'}');
  }

  static Future<_ImportMode?> _askMode(BuildContext context, BackupData data) {
    return showDialog<_ImportMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importar respaldo'),
        content: Text(
            'El respaldo trae ${_count(data.favorites.length, 'favorita', 'favoritas')} y '
            '${_count(data.playlists.length, 'lista', 'listas')}'
            '${data.notes.isEmpty ? '' : ' y ${_count(data.notes.length, 'nota', 'notas')}'}.\n\n'
            'Combinar agrega lo que falta sin borrar nada. '
            'Reemplazar deja solo lo que trae el respaldo.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, _ImportMode.replace),
              child: const Text('Reemplazar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, _ImportMode.merge),
              child: const Text('Combinar')),
        ],
      ),
    );
  }

  static Future<bool> _confirmReplace(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Reemplazar todo?'),
        content: const Text(
            'Se borrarán tus favoritas y listas actuales y quedarán solo las del respaldo. '
            'Esto no se puede deshacer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reemplazar'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  static String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
}
