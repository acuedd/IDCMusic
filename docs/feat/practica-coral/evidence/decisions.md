# Decisiones

- D1 `ChoralTrack.parse` trabaja sobre una versión del título sin acentos y en minúsculas que conserva la longitud, para cortar voz/canto sobre el texto original con los índices de la coincidencia.
- D2 Clave de canto: `id_collection`; si falta, `album:<álbum normalizado sin sufijo>`; si tampoco hay álbum, `song:<canto normalizado>`.
- D3 `Song.isChoralPractice` / `choralTrack` es una extensión con caché `Expando` por objeto (el título no se modifica).
- D4 «alto» también cuenta como Contralto; una voz sin nombre se muestra como «Voz» (grupo otra).
- D2 (revisada) Clave de canto = `normalize(songTitle)` de `search_index.dart`; si queda vacía, `song:<songid>`. Sustituye a la clave por `id_collection`.
- D5 Consecuencia de la regla del título: con el fixture real salen «Ven adorar» (álbum «Ven a adorar» no coincide con la clave «ven adorar») y «Jesucrito conmigo va» (álbum «Jesucristo…» tampoco). La spec pone «Ven a adorar» como ejemplo de nombre bonito, pero la regla escrita da «Ven adorar»; se siguió la regla. Si se quiere el nombre del álbum también en esos casos, haría falta una comparación difusa (fuera de alcance).
- D6 La posición se sigue con `SongModel.snapshots` (stream del motor), no con `addListener`: `SongModel` no notifica en cada cambio de posición. Sigue sin haber temporizadores de sondeo; `addListener` no hace falta.
- D7 `SongModel.open` gana `position` y `autoplay` (por defecto el comportamiento de siempre) para cambiar de voz cargando la pista nueva en la misma posición y sin arrancarla si estaba en pausa. Cola de una sola pista (`setQueue([pista])`).
- D8 `JustAudioEngine.setPitch` lanza `UnsupportedError` fuera de Android y convierte `PlatformException`/`MissingPluginException` en `UnsupportedError`. just_audio 0.10.6 expone `setPitch`. Al cambiar de voz se vuelve a aplicar el tono.
- D9 Velocidad del modo práctica: 0.5–1.5 recortado en el modelo; al salir vuelve la velocidad previa (pasa por `SongModel.setSpeed`, así que también se guarda la previa).
- D10 En `SongItem` la línea principal muestra «Voz · Canto» y la insignia «PRÁCTICA CORAL» va delante del artista; `song.title` no se modifica.
- D11 «Cambiar de voz…» del menú contextual abre el modo práctica con la voz elegida (la voz pedida explícitamente gana a la guardada). Desde la lista de cantos se abre con la voz guardada / el último grupo / la primera.
- D12 Con «Agrupar por canto» apagado, «Práctica coral» abre la lista plana. La búsqueda no agrupaba cantos antes, así que no hubo nada que desactivar allí.
- D13 La cuenta de entrada pausa si sonaba, muestra 1–4 (1 s / velocidad cada pulso, con háptica) y luego hace seek(A o la posición actual) + play. Tocar el número la cancela.
- D5 (revisada, revisión de la sesión principal) El nombre del álbum también se usa cuando el álbum lleva el sufijo « - Vox estudio» (álbum dedicado al canto) y su nombre normalizado está a distancia de edición ≤ 3 de la clave: así «Ven adorar» → «Ven a adorar» y «Jesucrito conmigo va» → «Jesucristo conmigo va». Un álbum dedicado con varios cantos conserva el nombre de la pista para los que no se parecen. Suite completa en verde tras el cambio (+347).
