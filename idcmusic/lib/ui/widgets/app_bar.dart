import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';

class AppBarCarrousel extends StatelessWidget{
  final String title;
  final bool iconBottom;
  final VoidCallback? onPressed;
  /// Widget a la derecha; por defecto, el icono "más" inerte de siempre.
  final Widget? trailing;
  const AppBarCarrousel({super.key, required this.title, this.iconBottom = false, this.onPressed, this.trailing});

  @override
  Widget build(BuildContext context) {
    double screenHeight = MediaQuery.of(context).size.height;
    bool screenAspectRatio = false;
    if(screenHeight>800){
      screenAspectRatio = true;
    }    
    else if(screenHeight <= 600){
      screenAspectRatio = false;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          IconButton(
            tooltip: (this.iconBottom == true) ? 'Cerrar' : 'Atrás',
            icon: Icon(
              (this.iconBottom == true)
                ? Icons.arrow_drop_down
                : Icons.arrow_back_ios,
              size: (this.iconBottom == true)?50.0:25.0,
              color: Colors.grey,
            ),
            onPressed: () => {
              if(onPressed != null){
                onPressed!()
              }
              else{
                FocusScope.of(context).unfocus(),
                Navigator.pop(context),
              }              
            },
          ),
          // Encoge si no cabe: con letra grande el título desbordaba.
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 0),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(title,
                  textAlign: TextAlign.left,
                  style: (screenAspectRatio)?GetTextStyle.XL(context):GetTextStyle.L(context),
                ),
              ),
            ),
          ),
          // Sin acciones no hay botón: un icono sin función solo confunde a
          // quien usa TalkBack. Se reserva el ancho para que el título no salte.
          trailing ?? const SizedBox(width: 48),
        ],
      ),
    );
  }
}