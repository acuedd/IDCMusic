import 'package:church_of_christ/player/tone/tone_player.dart';

/// Reproductor de tonos falso: anota lo que se le pide.
class FakeTonePlayer implements TonePlayer {
  final played = <List<int>>[];
  int stops = 0;

  @override
  Future<void> playNotes(List<int> midi, {double a4 = 440}) async => played.add(midi);
  @override
  Future<void> stop() async => stops++;
  @override
  Future<void> dispose() async {}
}
