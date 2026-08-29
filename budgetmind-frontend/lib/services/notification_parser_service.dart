import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Platform Limitation Notice:
/// Automatic transaction detection via NotificationListener is strictly an
/// **Android-only** feature. iOS and Web do not permit background notification inspection.
/// Furthermore, this implementation strictly adheres to Google Play Store policies by using
/// Android's Notification Access (`NotificationListenerService`) rather than dangerous SMS permissions.

class ParsedTransactionSuggestion {
  final String id;
  final String referenceCode;
  final String type; // 'income' or 'expense'
  final double amount;
  final String merchantOrSender;
  final String rawMessage;
  final DateTime timestamp;
  final String? suggestedCategory;

  const ParsedTransactionSuggestion({
    required this.id,
    required this.referenceCode,
    required this.type,
    required this.amount,
    required this.merchantOrSender,
    required this.rawMessage,
    required this.timestamp,
    this.suggestedCategory,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'referenceCode': referenceCode,
      'type': type,
      'amount': amount,
      'merchantOrSender': merchantOrSender,
      'rawMessage': rawMessage,
      'timestamp': timestamp.toIso8601String(),
      'suggestedCategory': suggestedCategory,
    };
  }

  factory ParsedTransactionSuggestion.fromMap(Map<String, dynamic> map) {
    return ParsedTransactionSuggestion(
      id: map['id'] ?? '',
      referenceCode: map['referenceCode'] ?? '',
      type: map['type'] ?? 'expense',
      amount: (map['amount'] ?? 0).toDouble(),
      merchantOrSender: map['merchantOrSender'] ?? '',
      rawMessage: map['rawMessage'] ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.parse(map['timestamp'])
          : DateTime.now(),
      suggestedCategory: map['suggestedCategory'],
    );
  }
}

class NotificationParserService extends ChangeNotifier {
  static final NotificationParserService _instance = NotificationParserService._internal();
  factory NotificationParserService() => _instance;
  NotificationParserService._internal();

  static const MethodChannel _channel = MethodChannel('com.budgetmind.app/notifications');

  final List<ParsedTransactionSuggestion> _pendingSuggestions = [];
  final bool _isListening = false;
  bool _hasPermission = false;

  List<ParsedTransactionSuggestion> get pendingSuggestions => List.unmodifiable(_pendingSuggestions);
  bool get isListening => _isListening;
  bool get hasPermission => _hasPermission;
  bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Check if Notification Access permission is granted on Android
  Future<bool> checkPermission() async {
    if (!isAndroid) {
      _hasPermission = false;
      notifyListeners();
      return false;
    }

    try {
      final bool granted = await _channel.invokeMethod('isNotificationAccessGranted') ?? false;
      _hasPermission = granted;
      notifyListeners();
      return granted;
    } catch (e) {
      // In development or when channel is simulated
      _hasPermission = false;
      return false;
    }
  }

  /// Direct the user to the Android Notification Listener Settings screen
  Future<void> requestNotificationAccess() async {
    if (!isAndroid) return;

    try {
      await _channel.invokeMethod('openNotificationSettings');
    } catch (e) {
      debugPrint('Could not open notification settings: $e');
    }
  }

  /// Parse incoming notification payload from M-Pesa or Kenyan Banking apps
  ParsedTransactionSuggestion? parseNotificationText(String rawText) {
    if (rawText.trim().isEmpty) return null;

    final cleanText = rawText.replaceAll('\n', ' ').trim();

    // 1. M-Pesa Money Received:
    // "QK82910293 Confirmed. You have received Ksh3,500.00 from JOHN DOE 0712345678 on 26/8/26..."
    final receivedRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+You have received\s+Ksh\s*([0-9,.]+)\s+from\s+([A-Za-z0-9\s]+?)(?:\s+\d{10,12})?\s+on',
      caseSensitive: false,
    );
    final receivedMatch = receivedRegex.firstMatch(cleanText);
    if (receivedMatch != null) {
      final ref = receivedMatch.group(1) ?? 'MPESA';
      final amount = _parseAmount(receivedMatch.group(2));
      final sender = (receivedMatch.group(3) ?? 'Sender').trim();
      return ParsedTransactionSuggestion(
        id: ref,
        referenceCode: ref,
        type: 'income',
        amount: amount,
        merchantOrSender: sender,
        rawMessage: cleanText,
        timestamp: DateTime.now(),
        suggestedCategory: 'Income / Transfers',
      );
    }

    // 2. M-Pesa Money Sent to person:
    // "QK82910294 Confirmed. Ksh1,200.00 sent to MARY WANJIKU 0722334455 on 26/8/26..."
    final sentRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+Ksh\s*([0-9,.]+)\s+sent to\s+([A-Za-z0-9\s]+?)(?:\s+\d{10,12})?\s+on',
      caseSensitive: false,
    );
    final sentMatch = sentRegex.firstMatch(cleanText);
    if (sentMatch != null) {
      final ref = sentMatch.group(1) ?? 'MPESA';
      final amount = _parseAmount(sentMatch.group(2));
      final recipient = (sentMatch.group(3) ?? 'Recipient').trim();
      return ParsedTransactionSuggestion(
        id: ref,
        referenceCode: ref,
        type: 'expense',
        amount: amount,
        merchantOrSender: recipient,
        rawMessage: cleanText,
        timestamp: DateTime.now(),
        suggestedCategory: 'Personal Transfer',
      );
    }

    // 3. M-Pesa Pay Bill:
    // "QK82910295 Confirmed. Ksh4,500.00 paid to KPLC PREPAID for account 14234567890 on 26/8/26..."
    final paybillRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+Ksh\s*([0-9,.]+)\s+paid to\s+([A-Za-z0-9\s\-_]+?)(?:\s+for account|\s+on)',
      caseSensitive: false,
    );
    final paybillMatch = paybillRegex.firstMatch(cleanText);
    if (paybillMatch != null) {
      final ref = paybillMatch.group(1) ?? 'MPESA';
      final amount = _parseAmount(paybillMatch.group(2));
      final merchant = (paybillMatch.group(3) ?? 'Merchant').trim();
      return ParsedTransactionSuggestion(
        id: ref,
        referenceCode: ref,
        type: 'expense',
        amount: amount,
        merchantOrSender: merchant,
        rawMessage: cleanText,
        timestamp: DateTime.now(),
        suggestedCategory: 'Utilities & Bills',
      );
    }

    // 4. M-Pesa Buy Goods (Till):
    // "QK82910296 Confirmed. Ksh850.00 paid to NAIVAS SUPERMARKET. on 26/8/26..."
    final buyGoodsRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.\s+Ksh\s*([0-9,.]+)\s+paid to\s+([A-Za-z0-9\s\-_]+?)(?:\.|\s+on)',
      caseSensitive: false,
    );
    final buyGoodsMatch = buyGoodsRegex.firstMatch(cleanText);
    if (buyGoodsMatch != null) {
      final ref = buyGoodsMatch.group(1) ?? 'MPESA';
      final amount = _parseAmount(buyGoodsMatch.group(2));
      final merchant = (buyGoodsMatch.group(3) ?? 'Merchant').trim();
      return ParsedTransactionSuggestion(
        id: ref,
        referenceCode: ref,
        type: 'expense',
        amount: amount,
        merchantOrSender: merchant,
        rawMessage: cleanText,
        timestamp: DateTime.now(),
        suggestedCategory: 'Shopping & Groceries',
      );
    }

    // 5. Withdrawal:
    // "QK82910297 Confirmed. on 26/8/26 at 3:00 PM. Withdraw Ksh2,000.00 from 123456 - AGENT NAME"
    final withdrawRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\..*?Withdraw\s+Ksh\s*([0-9,.]+)\s+from\s+([A-Za-z0-9\s\-_]+)',
      caseSensitive: false,
    );
    final withdrawMatch = withdrawRegex.firstMatch(cleanText);
    if (withdrawMatch != null) {
      final ref = withdrawMatch.group(1) ?? 'MPESA';
      final amount = _parseAmount(withdrawMatch.group(2));
      final agent = (withdrawMatch.group(3) ?? 'Agent').trim();
      return ParsedTransactionSuggestion(
        id: ref,
        referenceCode: ref,
        type: 'expense',
        amount: amount,
        merchantOrSender: 'Cash Withdrawal: $agent',
        rawMessage: cleanText,
        timestamp: DateTime.now(),
        suggestedCategory: 'Cash Withdrawal',
      );
    }

    return null;
  }

  /// Add suggestion to pending queue for user confirmation
  void addSuggestion(ParsedTransactionSuggestion suggestion) {
    // Avoid duplicate reference codes
    if (_pendingSuggestions.any((s) => s.referenceCode == suggestion.referenceCode)) {
      return;
    }
    _pendingSuggestions.insert(0, suggestion);
    notifyListeners();
  }

  /// Remove suggestion after user confirms or dismisses it
  void dismissSuggestion(String id) {
    _pendingSuggestions.removeWhere((s) => s.id == id);
    notifyListeners();
  }

  void clearAll() {
    _pendingSuggestions.clear();
    notifyListeners();
  }

  double _parseAmount(String? raw) {
    if (raw == null) return 0.0;
    final cleaned = raw.replaceAll(',', '').trim();
    return double.tryParse(cleaned) ?? 0.0;
  }
}
