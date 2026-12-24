# TODO · Activar «Invítame un café» en Google Play

El código ya está en develop (PR #26): tarjeta en Ajustes, hoja con 1/3/5 cafés, pantalla de
gracias, insignia «Colaborador» y recordatorio en Inicio cada 30 días de uso. Hasta completar
estos pasos en Play Console la hoja dirá «Google Play no está disponible» y no se cobra nada.

## En Play Console

- [ ] **Perfil de pagos (Merchant Center)**: Play Console → Configuración → Perfil de pagos.
      Pide datos fiscales y cuenta bancaria. Google tarda unos días en verificarlo y bloquea
      la creación de productos hasta entonces.
- [ ] **Productos integrados (consumibles)**: app Acaplayer → Monetizar → Productos →
      Productos integrados → Crear producto. Deben llamarse exactamente así (constante
      `SupportModel.products` en `idcmusic/lib/model/support_model.dart`):

  | ID del producto | Nombre sugerido | Descripción sugerida            | Precio   |
  |-----------------|-----------------|---------------------------------|----------|
  | `cafe_1`        | 1 café          | Gracias por apoyar Acaplayer    | [PRECIO] |
  | `cafe_3`        | 3 cafés         | Una semana de servidor          | [PRECIO] |
  | `cafe_5`        | 5 cafés         | Un mes de hosting               | [PRECIO] |

  Ponerlos en estado **Activo**. El precio base se fija en la moneda del perfil y Play
  convierte al resto de países; la app muestra el precio que devuelva Play.
- [ ] **Testers de licencia**: Play Console (nivel cuenta) → Configuración → Pruebas de
      licencia → añadir el correo de las cuentas Google que probarán. Las compras de testers
      no se cobran.
- [ ] **Declaraciones**: revisar que en Contenido de la app no haya que actualizar nada por
      vender productos integrados (política de pagos) y que la ficha de Data Safety siga
      siendo correcta (Play Billing no añade datos recogidos por la app).

## Para probar

- [ ] Subir una build firmada (`flutter build appbundle --release`) a **pruebas internas**; las
      compras no responden en una build local sin publicar.
- [ ] Instalar desde el enlace de pruebas internas con una cuenta tester, abrir
      Ajustes → Apoya Acaplayer, comprar «1 café» y comprobar:
  - [ ] se abre la hoja de pago de Google Play con el precio correcto;
  - [ ] tras pagar aparece la pantalla «¡Gracias por el café!»;
  - [ ] en Información sale la insignia «Colaborador» con el recuento;
  - [ ] cancelar el pago vuelve a la hoja sin error;
  - [ ] se puede volver a comprar el mismo producto (consumible).

## Decisiones ya tomadas

- Solo Google Play Billing; sin enlaces a Ko-fi/PayPal dentro de la app (política de pagos de
  Play). El enlace «acaplayer.info/apoyo» del mockup se omitió porque la página no existe.
- iOS no muestra nada de esto (no hay pruebas iOS ni productos en App Store).
