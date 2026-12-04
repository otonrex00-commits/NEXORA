import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

/// Requires device authentication before the crypto wallet route is opened.
/// biometricOnly=false allows the OS to fall back to the device PIN,
/// pattern, password or iOS passcode when biometrics are unavailable.
class CryptoWalletAuth {
  CryptoWalletAuth._();

  static final LocalAuthentication _localAuth = LocalAuthentication();

  static Future<bool> authenticate(BuildContext context) async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (!supported) {
        if (context.mounted) {
          _showFailure(context,
            'Set a device screen lock (PIN, password or passcode) before opening the crypto wallet.');
        }
        return false;
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Authenticate to access your NEXORA Crypto Wallet',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
      if (!authenticated && context.mounted) {
        _showFailure(context, 'Authentication was not completed. Your wallet remains locked.');
      }
      return authenticated;
    } on PlatformException catch (error) {
      if (context.mounted) {
        final message = error.code == 'NotAvailable' || error.code == 'no_fragment_activity'
            ? 'Device authentication is unavailable. Check that a screen lock is configured.'
            : 'Authentication could not be completed. Your wallet remains locked.';
        _showFailure(context, message);
      }
      return false;
    } catch (_) {
      if (context.mounted) {
        _showFailure(context, 'Authentication could not be completed. Your wallet remains locked.');
      }
      return false;
    }
  }

  static void _showFailure(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
