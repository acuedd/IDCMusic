# Decisiones

- D1 `ChoralTrack.parse` trabaja sobre una versión del título sin acentos y en minúsculas que conserva la longitud, para cortar voz/canto sobre el texto original con los índices de la coincidencia.
- D2 Clave de canto: `id_collection`; si falta, `album:<álbum normalizado sin sufijo>`; si tampoco hay álbum, `song:<canto normalizado>`.
- D3 `Song.isChoralPractice` / `choralTrack` es una extensión con caché `Expando` por objeto (el título no se modifica).
- D4 «alto» también cuenta como Contralto; una voz sin nombre se muestra como «Voz» (grupo otra).
