import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class PaymentGatewayOption {
  final String name;
  final String type; // 'mpesa', 'equity', 'kcb', 'dtb', 'coop', 'ncba', 'absa', 'stk'
  final String ussdCode;
  final String appPackage;
  final String description;

  const PaymentGatewayOption({
    required this.name,
    required this.type,
    required this.ussdCode,
    required this.appPackage,
    required this.description,
  });
}

class PaymentLauncherService {
  static const MethodChannel _channel = MethodChannel('com.budgetmind.app/notifications');

  static const List<PaymentGatewayOption> availableGateways = [
    PaymentGatewayOption(
      name: 'Safaricom M-PESA (*334#)',
      type: 'mpesa',
      ussdCode: '*334#',
      appPackage: 'com.safaricom.mpesa.lifestyle',
      description: 'M-PESA Menu, Send Money, Paybill & Buy Goods',
    ),
    PaymentGatewayOption(
      name: 'M-PESA SIM Toolkit (STK)',
      type: 'stk',
      ussdCode: '*334#',
      appPackage: 'com.android.stk',
      description: 'Direct SIM Toolkit launcher on your phone',
    ),
    PaymentGatewayOption(
      name: 'Equity Bank (EazzyBanking)',
      type: 'equity',
      ussdCode: '*247#',
      appPackage: 'com.equitybank.equitymobile',
      description: 'Dial *247# or open Equity Mobile',
    ),
    PaymentGatewayOption(
      name: 'DTB Bank (Diamond Trust)',
      type: 'dtb',
      ussdCode: '*382#',
      appPackage: 'ke.co.dtbafrica.mobilebanking',
      description: 'Dial *382# or open DTB Mobile App',
    ),
    PaymentGatewayOption(
      name: 'KCB Bank (M-Banking)',
      type: 'kcb',
      ussdCode: '*522#',
      appPackage: 'com.kcb.b2c.mbanking',
      description: 'Dial *522# or open KCB App',
    ),
    PaymentGatewayOption(
      name: 'Co-op Bank (MCo-op Cash)',
      type: 'coop',
      ussdCode: '*667#',
      appPackage: 'com.coopbank.mcoopcash',
      description: 'Dial *667# or open MCo-op Cash',
    ),
    PaymentGatewayOption(
      name: 'NCBA Bank / Loop',
      type: 'ncba',
      ussdCode: '*488#',
      appPackage: 'com.cba.loop',
      description: 'Dial *488# or open NCBA Loop',
    ),
    PaymentGatewayOption(
      name: 'Absa Bank Kenya',
      type: 'absa',
      ussdCode: '*224#',
      appPackage: 'com.barclays.absa.kenya',
      description: 'Dial *224# or open Absa Kenya',
    ),
  ];

  static Future<bool> launchApp(String packageName) async {
    try {
      final bool launched = await _channel.invokeMethod('launchApp', {'packageName': packageName}) ?? false;
      return launched;
    } catch (e) {
      debugPrint('Native app launch error: $e');
      return false;
    }
  }

  static Future<bool> launchUssd(String ussdCode) async {
    // 1. Try native dialer intent first
    try {
      final bool success = await _channel.invokeMethod('dialUssd', {'ussdCode': ussdCode}) ?? false;
      if (success) return true;
    } catch (_) {}

    // 2. Fallback to url_launcher tel intent
    try {
      final encoded = Uri.encodeComponent(ussdCode);
      final uri = Uri.parse('tel:$encoded');
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('url_launcher USSD error: $e');
    }
    return false;
  }

  static Future<bool> launchAppOrUssd(PaymentGatewayOption gateway) async {
    // If it's SIM toolkit or banking app, try launching package first
    if (gateway.appPackage.isNotEmpty) {
      final bool appLaunched = await launchApp(gateway.appPackage);
      if (appLaunched) return true;
    }

    // Fall back to direct USSD dialer
    return await launchUssd(gateway.ussdCode);
  }
}
