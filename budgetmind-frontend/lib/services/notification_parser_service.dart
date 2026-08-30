import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ParsedTransactionSuggestion {
  final String id;
  final String rawText;
  final String type; // 'income', 'expense', 'transfer', 'loan_received', 'loan_repayment'
  final double amount;
  final double fee;
  final String merchantOrSender;
  final String? fromSource;
  final String? toSource;
  final String referenceCode;
  final double? carrierBalance;
  final DateTime timestamp;
  final String suggestedCategory;
  final String description;

  const ParsedTransactionSuggestion({
    required this.id,
    required this.rawText,
    required this.type,
    required this.amount,
    this.fee = 0.0,
    required this.merchantOrSender,
    this.fromSource,
    this.toSource,
    required this.referenceCode,
    this.carrierBalance,
    required this.timestamp,
    required this.suggestedCategory,
    required this.description,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'rawText': rawText,
      'type': type,
      'amount': amount,
      'fee': fee,
      'merchantOrSender': merchantOrSender,
      'fromSource': fromSource,
      'toSource': toSource,
      'referenceCode': referenceCode,
      'carrierBalance': carrierBalance,
      'timestamp': timestamp.toIso8601String(),
      'suggestedCategory': suggestedCategory,
      'description': description,
    };
  }
}

class NotificationParserService extends ChangeNotifier {
  static final NotificationParserService _instance = NotificationParserService._internal();
  factory NotificationParserService() => _instance;
  NotificationParserService._internal();

  static const MethodChannel _methodChannel = MethodChannel('com.budgetmind.app/notifications');
  static const EventChannel _eventChannel = EventChannel('com.budgetmind.app/notification_events');

  final List<ParsedTransactionSuggestion> _pendingSuggestions = [];
  bool _isListening = false;
  bool _hasPermission = false;
  StreamSubscription? _eventSubscription;

  List<ParsedTransactionSuggestion> get pendingSuggestions => List.unmodifiable(_pendingSuggestions);
  bool get isListening => _isListening;
  bool get hasPermission => _hasPermission;
  bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (!isAndroid) return;
    await checkPermission();
    if (_hasPermission) {
      startListening();
    }
  }

  Future<bool> checkPermission() async {
    if (!isAndroid) {
      _hasPermission = false;
      return false;
    }
    try {
      final bool result = await _methodChannel.invokeMethod('checkPermission') ?? false;
      _hasPermission = result;
      if (_hasPermission && !_isListening) {
        startListening();
      }
      notifyListeners();
      return _hasPermission;
    } catch (e) {
      _hasPermission = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> requestPermission() async {
    if (!isAndroid) return;
    try {
      await _methodChannel.invokeMethod('requestPermission');
    } catch (_) {}
  }

  void startListening() {
    if (!isAndroid || _isListening) return;
    try {
      _eventSubscription = _eventChannel.receiveBroadcastStream().listen((dynamic event) {
        if (event is Map) {
          final text = (event['text'] ?? '').toString();
          if (text.isNotEmpty) {
            final suggestion = parseMessage(text);
            if (suggestion != null) {
              addSuggestion(suggestion);
            }
          }
        }
      }, onError: (err) {
        debugPrint('Notification event error: $err');
      });
      _isListening = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to start notification listener: $e');
    }
  }

  void stopListening() {
    _eventSubscription?.cancel();
    _eventSubscription = null;
    _isListening = false;
    notifyListeners();
  }

  void addSuggestion(ParsedTransactionSuggestion suggestion) {
    if (_pendingSuggestions.any((s) => s.referenceCode == suggestion.referenceCode && s.referenceCode.isNotEmpty)) {
      return;
    }
    _pendingSuggestions.insert(0, suggestion);
    notifyListeners();
  }

  void dismissSuggestion(String id) {
    _pendingSuggestions.removeWhere((s) => s.id == id);
    notifyListeners();
  }

  // --- Kenyan SMS & Notification Parser ---

  ParsedTransactionSuggestion? parseMessage(String message) {
    final clean = message.replaceAll('\n', ' ').trim();

    // 1. Money Received
    // e.g. "RK45HY7890 Confirmed. You have received Ksh2,500.00 from JOHN DOE 0712345678 on 29/8/26 at 10:15 PM. New M-PESA balance is Ksh15,400.00."
    final receivedRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+You have received\s+Ksh\s*([\d,]+\.?\d*)\s+from\s+([^0-9]+?)(?:\s+(\d{9,12}))?\s+on\s+(.+?)\.\s*(?:New (?:M-PESA|account) balance is Ksh\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchRecv = receivedRegex.firstMatch(clean);
    if (matchRecv != null) {
      final ref = matchRecv.group(1) ?? '';
      final amt = _parseAmount(matchRecv.group(2));
      final senderName = (matchRecv.group(3) ?? 'Sender').trim();
      final senderPhone = matchRecv.group(4) ?? '';
      final balance = _parseAmount(matchRecv.group(6));

      return ParsedTransactionSuggestion(
        id: ref.isNotEmpty ? ref : DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: clean,
        type: 'income',
        amount: amt,
        fee: 0.0,
        merchantOrSender: senderPhone.isNotEmpty ? '$senderName ($senderPhone)' : senderName,
        referenceCode: ref,
        carrierBalance: balance > 0 ? balance : null,
        timestamp: DateTime.now(),
        suggestedCategory: 'Income / Remittance',
        description: 'Received Ksh $amt from $senderName',
      );
    }

    // 2. Money Sent (P2P)
    // e.g. "SL34TY1289 Confirmed. Ksh1,200.00 sent to JANE DOE 0722334455 on 29/8/26 at 8:30 PM. Transaction cost, Ksh15.00. New M-PESA balance is Ksh14,185.00."
    final sentRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+Ksh\s*([\d,]+\.?\d*)\s+sent to\s+([^0-9]+?)(?:\s+(\d{9,12}))?\s+on\s+(.+?)\.\s*(?:Transaction cost,?\s*Ksh\s*([\d,]+\.?\d*)\.?)?\s*(?:New (?:M-PESA|account) balance is Ksh\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchSent = sentRegex.firstMatch(clean);
    if (matchSent != null) {
      final ref = matchSent.group(1) ?? '';
      final amt = _parseAmount(matchSent.group(2));
      final recipient = (matchSent.group(3) ?? 'Recipient').trim();
      final phone = matchSent.group(4) ?? '';
      final fee = _parseAmount(matchSent.group(6));
      final balance = _parseAmount(matchSent.group(7));

      return ParsedTransactionSuggestion(
        id: ref.isNotEmpty ? ref : DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: clean,
        type: 'expense',
        amount: amt,
        fee: fee,
        merchantOrSender: phone.isNotEmpty ? '$recipient ($phone)' : recipient,
        referenceCode: ref,
        carrierBalance: balance > 0 ? balance : null,
        timestamp: DateTime.now(),
        suggestedCategory: 'Transfers / Family',
        description: 'Sent Ksh $amt to $recipient',
      );
    }

    // 3. Pay Bill / Buy Goods (Merchant Payments)
    // e.g. "TL99JK4412 Confirmed. Ksh450.00 paid to NAIVAS SUPERMARKET on 29/8/26 at 3:12 PM. Transaction cost, Ksh0.00. New M-PESA balance is Ksh13,735.00."
    final paybillRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+Ksh\s*([\d,]+\.?\d*)\s+paid to\s+(.+?)(?:\s+for account\s+(.+?))?\s+on\s+(.+?)\.\s*(?:Transaction cost,?\s*Ksh\s*([\d,]+\.?\d*)\.?)?\s*(?:New (?:M-PESA|account) balance is Ksh\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchPay = paybillRegex.firstMatch(clean);
    if (matchPay != null) {
      final ref = matchPay.group(1) ?? '';
      final amt = _parseAmount(matchPay.group(2));
      final merchant = (matchPay.group(3) ?? 'Merchant').trim();
      final account = matchPay.group(4) ?? '';
      final fee = _parseAmount(matchPay.group(6));
      final balance = _parseAmount(matchPay.group(7));

      return ParsedTransactionSuggestion(
        id: ref.isNotEmpty ? ref : DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: clean,
        type: 'expense',
        amount: amt,
        fee: fee,
        merchantOrSender: account.isNotEmpty ? '$merchant ($account)' : merchant,
        referenceCode: ref,
        carrierBalance: balance > 0 ? balance : null,
        timestamp: DateTime.now(),
        suggestedCategory: _guessCategory(merchant),
        description: 'Paid Ksh $amt to $merchant',
      );
    }

    // 4. Cash Withdrawal (Agent / ATM)
    // e.g. "WB77RT5566 Confirmed. on 29/8/26 at 1:45 PM Withdraw Ksh5,000.00 from 289100 - AGENT NAME. New M-PESA balance is Ksh5,127.00. Transaction cost, Ksh85.00."
    final withdrawRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+(?:on\s+.+?\s+)?(?:Withdraw|Withdrawn)\s+Ksh\s*([\d,]+\.?\d*)\s+from\s+(.+?)\.\s*(?:New (?:M-PESA|account) balance is Ksh\s*([\d,]+\.?\d*)\.?)?\s*(?:Transaction cost,?\s*Ksh\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchWithdraw = withdrawRegex.firstMatch(clean);
    if (matchWithdraw != null) {
      final ref = matchWithdraw.group(1) ?? '';
      final amt = _parseAmount(matchWithdraw.group(2));
      final agent = (matchWithdraw.group(3) ?? 'Agent').trim();
      final balance = _parseAmount(matchWithdraw.group(4));
      final fee = _parseAmount(matchWithdraw.group(5));

      return ParsedTransactionSuggestion(
        id: ref.isNotEmpty ? ref : DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: clean,
        type: 'transfer',
        amount: amt,
        fee: fee,
        merchantOrSender: 'Withdrawal: $agent',
        referenceCode: ref,
        carrierBalance: balance > 0 ? balance : null,
        timestamp: DateTime.now(),
        suggestedCategory: 'Cash / ATM Withdrawal',
        description: 'Withdrew Ksh $amt from $agent',
      );
    }

    // 5. Airtime Purchase
    // e.g. "AR11KK9988 Confirmed. You bought Ksh100.00 of airtime on 29/8/26. New M-PESA balance is Ksh5,027.00."
    final airtimeRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+You bought Ksh\s*([\d,]+\.?\d*)\s+of airtime.+?(?:New M-PESA balance is Ksh\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchAirtime = airtimeRegex.firstMatch(clean);
    if (matchAirtime != null) {
      final ref = matchAirtime.group(1) ?? '';
      final amt = _parseAmount(matchAirtime.group(2));
      final balance = _parseAmount(matchAirtime.group(3));

      return ParsedTransactionSuggestion(
        id: ref.isNotEmpty ? ref : DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: clean,
        type: 'expense',
        amount: amt,
        fee: 0.0,
        merchantOrSender: 'Safaricom Airtime',
        referenceCode: ref,
        carrierBalance: balance > 0 ? balance : null,
        timestamp: DateTime.now(),
        suggestedCategory: 'Airtime & Data',
        description: 'Bought Ksh $amt Airtime',
      );
    }

    // 6. Generic Bank / Card Debit or Credit Alert
    // e.g. "Dear Customer, your Ac ...1234 has been debited with KES 4,500.00 at JAVA HOUSE. Available balance is KES 52,100.00"
    final bankRegex = RegExp(
      r'(?:debited|credited|transferred)\s+(?:with\s+)?(?:KES|Ksh)\s*([\d,]+\.?\d*)(?:\s+at|\s+to|\s+from)?\s+([^.]+?)\.\s*(?:Available|New)\s+balance\s+(?:is\s+)?(?:KES|Ksh)\s*([\d,]+\.?\d*)',
      caseSensitive: false,
    );
    final matchBank = bankRegex.firstMatch(clean);
    if (matchBank != null) {
      final amt = _parseAmount(matchBank.group(1));
      final merchant = matchBank.group(2) ?? 'Bank Transaction';
      final balance = _parseAmount(matchBank.group(3));
      final isCredit = clean.toLowerCase().contains('credited') || clean.toLowerCase().contains('received');

      return ParsedTransactionSuggestion(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        rawText: clean,
        type: isCredit ? 'income' : 'expense',
        amount: amt,
        fee: 0.0,
        merchantOrSender: merchant.trim(),
        referenceCode: '',
        carrierBalance: balance > 0 ? balance : null,
        timestamp: DateTime.now(),
        suggestedCategory: isCredit ? 'Income' : _guessCategory(merchant),
        description: '${isCredit ? "Received" : "Spent"} KES $amt at $merchant',
      );
    }

    return null;
  }

  double _parseAmount(String? raw) {
    if (raw == null) return 0.0;
    final sanitized = raw.replaceAll(',', '').trim();
    return double.tryParse(sanitized) ?? 0.0;
  }

  String _guessCategory(String merchant) {
    final m = merchant.toLowerCase();
    if (m.contains('naivas') || m.contains('quickmart') || m.contains('carrefour') || m.contains('supermarket') || m.contains('chandarana')) {
      return 'Groceries & Household';
    }
    if (m.contains('kplc') || m.contains('power') || m.contains('nairobi water') || m.contains('tokens') || m.contains('rent')) {
      return 'Bills & Utilities';
    }
    if (m.contains('java') || m.contains('kfc') || m.contains('artcaffe') || m.contains('restaurant') || m.contains('hotel') || m.contains('cafe') || m.contains('pizza')) {
      return 'Dining & Food';
    }
    if (m.contains('total') || m.contains('shell') || m.contains('rubis') || m.contains('ola') || m.contains('uber') || m.contains('bolt') || m.contains('matatu')) {
      return 'Transportation & Fuel';
    }
    if (m.contains('airtime') || m.contains('safaricom') || m.contains('airtel') || m.contains('faiba') || m.contains('zuku')) {
      return 'Airtime & Internet';
    }
    if (m.contains('hospital') || m.contains('chemist') || m.contains('pharmacy') || m.contains('clinic') || m.contains('med')) {
      return 'Health & Medical';
    }
    return 'General Expense';
  }
}
