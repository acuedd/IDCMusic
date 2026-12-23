import 'package:church_of_christ/provider/view_state.dart';
import 'package:church_of_christ/ui/widgets/loader.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';

class ViewStateBusyWidget extends StatelessWidget {
  const ViewStateBusyWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        const SizedBox(height: 50.0),
        const Center(child: Text("Cargando...")),
        Loader(),
      ],
    );
  }
}

class ViewStateWidget extends StatelessWidget {
  final String? title;
  final String? message;
  final Widget? image;
  final Widget? buttonText;
  final String? buttonTextData;
  final VoidCallback onPressed;

  const ViewStateWidget({
    super.key,
    this.image,
    this.title,
    this.message,
    this.buttonText,
    required this.onPressed,
    this.buttonTextData,
  });

  @override
  Widget build(BuildContext context) {
    final titleStyle =
        (Theme.of(context).textTheme.titleLarge ?? const TextStyle()).copyWith(color: Colors.grey);
    final messageStyle = titleStyle.copyWith(
        color: (titleStyle.color ?? Colors.grey).withValues(alpha: 0.7), fontSize: 14);

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          image ?? Icon(IconFonts.pageError, size: 80, color: Colors.grey[500]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 30),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.start,
              children: <Widget>[
                Text(title ?? 'No se pudo cargar', style: titleStyle),
                const SizedBox(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200, minHeight: 150),
                  child: SingleChildScrollView(
                    child: Text(message ?? '', style: messageStyle),
                  ),
                ),
              ],
            ),
          ),
          Center(
            child: ViewStateButton(
              textData: buttonTextData,
              onPressed: onPressed,
              child: buttonText,
            ),
          ),
        ],
      ),
    );
  }
}

class ViewStateErrorWidget extends StatelessWidget {
  final ViewStateError error;
  final String? title;
  final String? message;
  final Widget? image;
  final Widget? buttonText;
  final String? buttonTextData;
  final VoidCallback onPressed;

  const ViewStateErrorWidget({
    super.key,
    required this.error,
    this.image,
    this.title,
    this.message,
    this.buttonText,
    this.buttonTextData,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    Widget defaultImage;
    String defaultTitle;
    String? errorMessage = error.message;
    const defaultTextData = 'Reintentar';
    switch (error.errorType) {
      case ErrorType.networkError:
        defaultImage = Transform.translate(
          offset: const Offset(-50, 0),
          child: const Icon(IconFonts.pageNetworkError, size: 100, color: Colors.grey),
        );
        defaultTitle = "No se pudo cargar, revisa tu conexión";
        errorMessage = '';
        break;
      case ErrorType.defaultError:
        defaultImage = const Icon(IconFonts.pageError, size: 100, color: Colors.grey);
        defaultTitle = "No se pudo cargar";
        break;
    }

    return ViewStateWidget(
      onPressed: onPressed,
      image: image ?? defaultImage,
      title: title ?? defaultTitle,
      message: message ?? errorMessage,
      buttonTextData: buttonTextData ?? defaultTextData,
      buttonText: buttonText,
    );
  }
}

class ViewStateEmptyWidget extends StatelessWidget {
  final String? message;
  final Widget? image;
  final Widget? buttonText;
  final VoidCallback onPressed;

  const ViewStateEmptyWidget({
    super.key,
    this.image,
    this.message,
    this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ViewStateWidget(
      onPressed: onPressed,
      image: image ?? const Icon(IconFonts.pageEmpty, size: 100, color: Colors.grey),
      title: message ?? "No hay nada por aquí",
      buttonText: buttonText,
      buttonTextData: "Actualizar",
    );
  }
}

class ViewStateButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget? child;
  final String? textData;

  const ViewStateButton({super.key, required this.onPressed, this.child, this.textData})
      : assert(child == null || textData == null);

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.grey,
        side: BorderSide(color: Theme.of(context).splashColor),
      ),
      onPressed: onPressed,
      child: child ?? Text(textData ?? "Reintentar", style: const TextStyle(wordSpacing: 5)),
    );
  }
}
