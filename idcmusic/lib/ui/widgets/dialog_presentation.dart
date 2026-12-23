import 'package:church_of_christ/ui/widgets/dialog_round.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';

const List<String> _patreons = [
  'Edward Acu',
  'Jonatán Lux'
];

class PresentationDialog extends StatelessWidget{
  final String title;
  final Widget body;
  final VoidCallback? onPressed;
  final String? textButton;
  final bool showPatreon;
  const PresentationDialog({
    super.key,
    required this.body,
    this.onPressed,
    this.textButton,
    this.showPatreon = true,
    this.title = "",
  });
  


  factory PresentationDialog.goStore(BuildContext context, VoidCallback onPressed, String textButton, String title, bool showPatreon){
    return PresentationDialog(
      onPressed: onPressed,
      textButton: textButton,
      title: title,
      showPatreon: showPatreon,
      body: _rowLayout(
        padding: EdgeInsets.symmetric(horizontal: 24),
        children: <Widget>[
          Text("¡Existe una nueva actualización! \n\nPara que tengas una mejor experiencia actualiza tu app",
            style: Theme.of(context).textTheme.titleLarge!.copyWith(
              fontWeight: FontWeight.normal,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),),
      ]),
    );
  }

  factory PresentationDialog.home(BuildContext context, VoidCallback onPressed, String textButton){
    return PresentationDialog(
      onPressed: onPressed,
      textButton: textButton,
      body: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          Icon(
            Icons.cake,
            size: 50,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
          Icon(
            Icons.arrow_forward,
            size: 30,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
          Icon(
            Icons.sentiment_satisfied,
            size: 50,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
        ],
      ),
    );
  }

  factory PresentationDialog.about(BuildContext context, VoidCallback onPressed, String textButton) {
    return PresentationDialog(
      onPressed: onPressed,
      textButton: textButton,
      body: _rowLayout(children: <Widget>[
        Text("También reporta fallos o solicita nuevas funciones",
          style: Theme.of(context).textTheme.titleLarge!.copyWith(
            fontWeight: FontWeight.normal,
            color: Theme.of(context).textTheme.bodySmall?.color,
        ),),
        Text("Agradecemos a nuestros patrocinadores del proyecto",
          style: Theme.of(context).textTheme.titleLarge!.copyWith(
            fontWeight: FontWeight.normal,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),),
        for (String patreon in _patreons)
          Text(
            patreon,
            style: Theme.of(context).textTheme.titleLarge!.copyWith(
              fontWeight: FontWeight.normal,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
      ]),
    );
  }


  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    bool screenAspectRatio = true;    
    if(screenWidth <= 350){
      screenAspectRatio = false;
    }

    if(showPatreon)
      return RoundDialog(
        title: "Seamos comunidad",
        children: <Widget>[
          _rowLayout(
            padding: EdgeInsets.symmetric(horizontal: 24),
            children: <Widget>[
              Text(
                Url.patreon,
                textAlign: TextAlign.justify,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
              body, 
              Align(
                alignment: Alignment.centerLeft,
                child: 
                  (screenAspectRatio) ?
                  Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    TextButton(
                      child: Text(
                        "MÁS TARDE",
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      onPressed: ()=> Navigator.pop(context,false),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Theme.of(context).textTheme.titleLarge?.color ?? Colors.grey),
                      ),
                      child: Text(textButton ?? ''),
                      onPressed: onPressed,
                    )
                  ],
                )
                : Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: <Widget>[                    
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Theme.of(context).textTheme.titleLarge?.color ?? Colors.grey),
                      ),
                      child: Text(textButton ?? ''),
                      onPressed: onPressed,
                    ),
                    TextButton(
                      child: Text(
                        "MÁS TARDE",
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      onPressed: ()=> Navigator.pop(context,false),
                    ),
                  ],
                )
              ),
            ],
          ),
        ],
      );
    else 
      return RoundDialog(
      title: title,
      children: <Widget>[        
        _rowLayout(
          padding: EdgeInsets.symmetric(horizontal: 5),
          children: <Widget>[
            body,             
              Align(
                alignment: Alignment.centerRight,
                child:
                  (screenAspectRatio) ?
                  Row( mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    TextButton(
                      child: Text(
                        "MÁS TARDE",
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      onPressed: ()=> Navigator.pop(context,false),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Theme.of(context).textTheme.titleLarge?.color ?? Colors.grey),
                      ),
                      child: Text(textButton ?? ''),
                      onPressed: onPressed,
                    )
                  ],
                )
                : Column(children: [
                    TextButton(
                      child: Text(
                        "MÁS TARDE",
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      onPressed: ()=> Navigator.pop(context,false),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Theme.of(context).textTheme.titleLarge?.color ?? Colors.grey),
                      ),
                      child: Text(textButton ?? ''),
                      onPressed: onPressed,
                    )
                ]),
              ),
          ] 
        )   
      ]);
  }

}
/// Replacement for row_collection's RowLayout: a padded Column with 12px between children.
Widget _rowLayout({
  required List<Widget> children,
  EdgeInsetsGeometry padding = EdgeInsets.zero,
  double space = 12,
}) {
  final spaced = <Widget>[];
  for (var i = 0; i < children.length; i++) {
    if (i > 0) spaced.add(SizedBox(height: space));
    spaced.add(children[i]);
  }
  return Padding(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: spaced,
    ),
  );
}
