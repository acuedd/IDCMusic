
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class RadioCell<T> extends StatelessWidget{

  final String title;
  final T? groupValue;
  final T value;
  final ValueChanged<T?>? onChanged;

  const RadioCell({
    super.key,
    required this.title,
    this.groupValue,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return RadioListTile<T>(
      title: Text(
        title,
        style: TextStyle(fontSize: 16),
      ),
      dense: true,
      groupValue: groupValue,
      activeColor: Theme.of(context).colorScheme.secondary,
      value: value,
      onChanged: onChanged,
    );
  }
}