import 'package:flutter/material.dart';

/// Widget used in vehicle & launch lists to display items.
class ListCell extends StatelessWidget {
  final Widget? leading, trailing;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final EdgeInsets contentPadding;

  const ListCell({
    super.key,
    this.leading,
    this.trailing,
    required this.title,
    this.subtitle,
    this.onTap,
    this.contentPadding = const EdgeInsets.symmetric(
      vertical: 2,
      horizontal: 16,
    ),
  });

  factory ListCell.image({
    required BuildContext context,
    required String image,
    Widget? trailing,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
  }) {
    return ListCell(
      leading: Image.asset(        
        image,        
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        color: Theme.of(context).brightness == Brightness.light
            ? Colors.black45
            : null,
      ),      
      trailing: trailing,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }

  factory ListCell.icon({
    required BuildContext context,
    required IconData icon,
    Widget? trailing,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
  }) {
    
    var iconColor = Theme.of(context).colorScheme.secondary; 
    return ListCell(
      leading: Icon(icon, size: 30, color: iconColor,),
      trailing: trailing,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: leading,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontFamily: 'Lato',
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
          SizedBox(height: 4),
        ],
      ),
      subtitle: subtitle == null ? null : Text(
        subtitle!,
        style: TextStyle(
          fontSize: 15,
          fontFamily: 'Lato',
          color: Theme.of(context).textTheme.bodySmall?.color,
        ),
      ),
      trailing: trailing,
      contentPadding: contentPadding,
      onTap: onTap,
    );
  }
}

/// MISSION NUMBER WIDGET
/// Trailing widget which displays the number of a specific mission.
class MissionNumber extends StatelessWidget {
  final String number;

  const MissionNumber(this.number, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      number,
      style: TextStyle(
        fontSize: 15,
        fontFamily: 'Lato',
        color: Theme.of(context).textTheme.bodySmall?.color,
      ),
      textAlign: TextAlign.end,
    );
  }
}
