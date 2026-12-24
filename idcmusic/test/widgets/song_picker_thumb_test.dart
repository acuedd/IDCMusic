import 'package:church_of_christ/ui/widgets/playlists/song_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('la miniatura del selector decodifica a 44 px lógicos × dpr', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(devicePixelRatio: 3),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: SongPickerThumb(pic: 'https://x/a.png')),
      ),
    ));
    final provider = tester.widget<Image>(find.byType(Image)).image;
    expect(provider, isA<ResizeImage>());
    expect((provider as ResizeImage).width, 132);
    expect(tester.getSize(find.byType(SongPickerThumb)), const Size(44, 44));
  });
}
