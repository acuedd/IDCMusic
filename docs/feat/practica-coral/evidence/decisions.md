# Decisiones

- D1 `ChoralTrack.parse` trabaja sobre una versión del título sin acentos y en minúsculas que conserva la longitud, para cortar voz/canto sobre el texto original con los índices de la coincidencia.
- D2 Clave de canto: `id_collection`; si falta, `album:<álbum normalizado sin sufijo>`; si tampoco hay álbum, `song:<canto normalizado>`.
- D3 `Song.isChoralPractice` / `choralTrack` es una extensión con caché `Expando` por objeto (el título no se modifica).
- D4 «alto» también cuenta como Contralto; una voz sin nombre se muestra como «Voz» (grupo otra).
- D2 (revisada) Clave de canto = `normalize(songTitle)` de `search_index.dart`; si queda vacía, `song:<songid>`. Sustituye a la clave por `id_collection`.
- D5 Consecuencia de la regla del título: con el fixture real salen «Ven adorar» (álbum «Ven a adorar» no coincide con la clave «ven adorar») y «Jesucrito conmigo va» (álbum «Jesucristo…» tampoco). La spec pone «Ven a adorar» como ejemplo de nombre bonito, pero la regla escrita da «Ven adorar»; se siguió la regla. Si se quiere el nombre del álbum también en esos casos, haría falta una comparación difusa (fuera de alcance).
