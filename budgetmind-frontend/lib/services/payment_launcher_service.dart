import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

class PaymentGatewayOption {
  final String name;
  final String type; // 'mpesa', 'equity', 'kcb', 'dtb', 'coop', 'ncba', 'absa'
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
  static const List<PaymentGatewayOption> availableGateways = [
    PaymentGatewayOption(
      name: 'Safaricom M-PESA',
      type: 'mpesa',
      ussdCode: '*334#',
      appPackage: 'com.safaricom.mpesa.lifestyle',
      description: 'Launch M-PESA menu, Paybill, Buy Goods, or Send Money',
    ),
    PaymentGatewayOption(
      name: 'Equity Bank (EazzyBanking)',
      type: 'equity',
      ussdCode: '*247#',
      appPackage: 'com.equitybank.equitymobile',
      description: 'Dial *247# or open Equity Mobile for transfers & bills',
    ),
    PaymentGatewayOption(
      name: 'DTB Bank (Diamond Trust)',
      type: 'dtb',
      ussdCode: '*382#',
      appPackage: 'ke.co.dtbafrica.mobilebanking',
      description: 'Dial *382# or open DTB Mobile Banking',
    ),
    PaymentGatewayOption(
      name: 'KCB Bank (M-Banking)',
      type: 'kcb',
      ussdCode: '*522#',
      appPackage: 'com.kcb.b2c.mbanking',
      description: 'Dial *522# or open KCB App for payments',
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
      description: 'Dial *224# or open Absa Kenya app',
    ),
  ];

  static Future<bool> launchUssd(String ussdCode) async {
    // URL-encode '#' as '%23' for standard tel: intent
    final encodedUssd = Uri.encodeComponent(ussdCode);
    final uri = Uri.parse('tel:$encodedUssd');
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('Failed to launch USSD: $e');
    }
    return false;
  }

  static Future<bool> launchAppOrUssd(PaymentGatewayOption gateway) async {
    // 1. Try launching the app package if on Android
    final marketUri = Uri.parse('android-app://${gateway.appPackage}');
    try {
      if (await canLaunchUrl(marketUri)) {
        return await launchUrl(marketUri);
      }
    } catch (_) {}

    // 2. Fallback to direct USSD dialer
    return await launchUssd(gateway.ussdCode);
  }
}
