import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// Google's own sign-in button. On web, Google Identity Services only signs in
/// from a button it draws itself; the result arrives on `AuthService.signIns`.
Widget googleWebButton(double width) => SizedBox(
  height: 44,
  child: web.renderButton(
    configuration: web.GSIButtonConfiguration(
      theme: web.GSIButtonTheme.outline,
      size: web.GSIButtonSize.large,
      text: web.GSIButtonText.continueWith,
      shape: web.GSIButtonShape.rectangular,
      minimumWidth: width.clamp(200, 400),
    ),
  ),
);
