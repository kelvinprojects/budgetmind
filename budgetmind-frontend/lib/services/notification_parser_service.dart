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

  /// True when [timestamp] came from the message text itself rather than
  /// falling back to "now". Bulk import relies on this to decide whether the
  /// chronological ordering can be trusted.
  final bool hasExplicitDate;

  final String suggestedCategory;
  final String description;

  /// Which pattern matched, useful for debugging odd carrier formats.
  final String source;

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
    this.hasExplicitDate = false,
    required this.suggestedCategory,
    required this.description,
    this.source = 'unknown',
  });

  ParsedTransactionSuggestion copyWith({
    String? id,
    String? type,
    double? amount,
    double? fee,
    String? merchantOrSender,
    String? referenceCode,
    double? carrierBalance,
    DateTime? timestamp,
    bool? hasExplicitDate,
    String? suggestedCategory,
    String? description,
  }) {
    return ParsedTransactionSuggestion(
      id: id ?? this.id,
      rawText: rawText,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      fee: fee ?? this.fee,
      merchantOrSender: merchantOrSender ?? this.merchantOrSender,
      fromSource: fromSource,
      toSource: toSource,
      referenceCode: referenceCode ?? this.referenceCode,
      carrierBalance: carrierBalance ?? this.carrierBalance,
      timestamp: timestamp ?? this.timestamp,
      hasExplicitDate: hasExplicitDate ?? this.hasExplicitDate,
      suggestedCategory: suggestedCategory ?? this.suggestedCategory,
      description: description ?? this.description,
      source: source,
    );
  }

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
      'hasExplicitDate': hasExplicitDate,
      'suggestedCategory': suggestedCategory,
      'description': description,
      'source': source,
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
    if (_pendingSuggestions.any(
        (s) => s.referenceCode == suggestion.referenceCode && s.referenceCode.isNotEmpty)) {
      return;
    }
    _pendingSuggestions.insert(0, suggestion);
    notifyListeners();
  }

  void dismissSuggestion(String id) {
    _pendingSuggestions.removeWhere((s) => s.id == id);
    notifyListeners();
  }

  // ==========================================================================
  //  BULK PARSING
  // ==========================================================================

  /// Splits a pasted blob into individual messages and parses each one.
  ///
  /// Separators recognised, in order of preference:
  ///   * a line containing only `---` (or more dashes)
  ///   * a blank line (double newline)
  ///   * failing both, a heuristic split on the start of each new
  ///     "<REF> Confirmed." block, so a wall of concatenated M-Pesa texts
  ///     still comes apart correctly.
  ///
  /// Results are sorted oldest-first by the timestamp extracted from the text,
  /// so balances applied in sequence land in true chronological order.
  List<ParsedTransactionSuggestion> parseMessages(String bulkText) {
    final chunks = splitMessages(bulkText);
    final results = <ParsedTransactionSuggestion>[];

    for (final chunk in chunks) {
      final parsed = parseMessage(chunk);
      if (parsed != null) results.add(parsed);
    }

    // Drop duplicates by reference code - the same SMS pasted twice, or a
    // notification that also arrived over the listener.
    final seenRefs = <String>{};
    final deduped = <ParsedTransactionSuggestion>[];
    for (final r in results) {
      if (r.referenceCode.isNotEmpty) {
        if (seenRefs.contains(r.referenceCode)) continue;
        seenRefs.add(r.referenceCode);
      }
      deduped.add(r);
    }

    // Oldest first. Entries with no date in the text keep their relative
    // paste order by falling back to a stable index comparison.
    deduped.sort((a, b) {
      if (a.hasExplicitDate && b.hasExplicitDate) {
        return a.timestamp.compareTo(b.timestamp);
      }
      if (a.hasExplicitDate != b.hasExplicitDate) {
        // Dated entries sort before undated ones so the reconciliation
        // balance is taken from a message we can actually place in time.
        return a.hasExplicitDate ? -1 : 1;
      }
      return deduped.indexOf(a).compareTo(deduped.indexOf(b));
    });

    return deduped;
  }

  /// Breaks a pasted blob into candidate message strings.
  @visibleForTesting
  List<String> splitMessages(String bulkText) {
    final text = bulkText.trim();
    if (text.isEmpty) return const [];

    // 1. Explicit "---" separator on its own line.
    if (RegExp(r'^\s*-{3,}\s*$', multiLine: true).hasMatch(text)) {
      return text
          .split(RegExp(r'^\s*-{3,}\s*$', multiLine: true))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    // 2. Blank-line separated blocks.
    if (RegExp(r'\n\s*\n').hasMatch(text)) {
      return text
          .split(RegExp(r'\n\s*\n'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    // 3. Heuristic: a new M-Pesa style block starts with a reference code
    //    followed by "Confirmed". Insert a break before each one after the
    //    first so concatenated pastes still split.
    final confirmStart = RegExp(
      r'(?=\b[A-Z][A-Z0-9]{6,11}\s+Confirmed\b)',
      caseSensitive: false,
    );
    final heuristic = text
        .split(confirmStart)
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (heuristic.length > 1) return heuristic;

    // 4. One message per line, when every line looks like its own alert.
    final lines = text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (lines.length > 1 && lines.every((l) => _looksLikeTransaction(l))) {
      return lines;
    }

    return [text];
  }

  bool _looksLikeTransaction(String line) {
    final l = line.toLowerCase();
    final hasMoney = RegExp(r'(ksh|kes)\s*[\d,]').hasMatch(l);
    final hasVerb = RegExp(
      r'\b(received|sent|paid|withdraw|withdrawn|bought|debited|credited|deposited|transferred)\b',
    ).hasMatch(l);
    return hasMoney && hasVerb;
  }

  // ==========================================================================
  //  SINGLE MESSAGE PARSER  --  Kenyan SMS & notification formats
  // ==========================================================================

  ParsedTransactionSuggestion? parseMessage(String message) {
    final clean = message.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.isEmpty) return null;

    final extracted = extractDateTime(clean);
    final stamp = extracted ?? DateTime.now();
    final dated = extracted != null;

    ParsedTransactionSuggestion build({
      required String ref,
      required String type,
      required double amount,
      double fee = 0.0,
      required String merchant,
      double? balance,
      required String category,
      required String description,
      required String source,
    }) {
      // A lazy `.*?` in front of an optional balance group can match zero-width
      // and skip the capture, so always fall back to the standalone extractor.
      final resolvedBalance =
          (balance != null && balance > 0) ? balance : extractBalance(clean);

      return ParsedTransactionSuggestion(
        id: ref.isNotEmpty
            ? ref
            : '${source}_${DateTime.now().microsecondsSinceEpoch}',
        rawText: clean,
        type: type,
        amount: amount,
        fee: fee,
        merchantOrSender: merchant,
        referenceCode: ref,
        carrierBalance: (resolvedBalance != null && resolvedBalance > 0)
            ? resolvedBalance
            : null,
        timestamp: stamp,
        hasExplicitDate: dated,
        suggestedCategory: category,
        description: description,
        source: source,
      );
    }

    // ---- 1. Money received (M-Pesa / Airtel Money) -------------------------
    final receivedRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.?\s+You have received\s+(?:Ksh|KES)\s*([\d,]+\.?\d*)\s+from\s+([^0-9]+?)(?:\s+(\d{9,12}))?\s+on\s+(.+?)\.\s*(?:New (?:M-PESA|Airtel Money|account) balance is\s*(?:Ksh|KES)\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchRecv = receivedRegex.firstMatch(clean);
    if (matchRecv != null) {
      final ref = matchRecv.group(1) ?? '';
      final amt = _parseAmount(matchRecv.group(2));
      final senderName = (matchRecv.group(3) ?? 'Sender').trim();
      final senderPhone = matchRecv.group(4) ?? '';
      return build(
        ref: ref,
        type: 'income',
        amount: amt,
        merchant: senderPhone.isNotEmpty ? '$senderName ($senderPhone)' : senderName,
        balance: _parseAmount(matchRecv.group(6)),
        category: 'Income / Remittance',
        description: 'Received KES ${_fmt(amt)} from $senderName',
        source: 'mpesa_received',
      );
    }

    // ---- 2. Money sent (P2P) -----------------------------------------------
    final sentRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.?\s+(?:Ksh|KES)\s*([\d,]+\.?\d*)\s+sent to\s+([^0-9]+?)(?:\s+(\d{9,12}))?\s+on\s+(.+?)\.\s*(?:Transaction cost,?\s*(?:Ksh|KES)\s*([\d,]+\.?\d*)\.?)?\s*(?:New (?:M-PESA|Airtel Money|account) balance is\s*(?:Ksh|KES)\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchSent = sentRegex.firstMatch(clean);
    if (matchSent != null) {
      final ref = matchSent.group(1) ?? '';
      final amt = _parseAmount(matchSent.group(2));
      final recipient = (matchSent.group(3) ?? 'Recipient').trim();
      final phone = matchSent.group(4) ?? '';
      return build(
        ref: ref,
        type: 'expense',
        amount: amt,
        fee: _parseAmount(matchSent.group(6)),
        merchant: phone.isNotEmpty ? '$recipient ($phone)' : recipient,
        balance: _parseAmount(matchSent.group(7)),
        category: 'Transfers / Family',
        description: 'Sent KES ${_fmt(amt)} to $recipient',
        source: 'mpesa_sent',
      );
    }

    // ---- 3. Pay Bill / Buy Goods -------------------------------------------
    final paybillRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.?\s+(?:Ksh|KES)\s*([\d,]+\.?\d*)\s+paid to\s+(.+?)(?:\s+for account\s+(.+?))?\s+on\s+(.+?)\.\s*(?:Transaction cost,?\s*(?:Ksh|KES)\s*([\d,]+\.?\d*)\.?)?\s*(?:New (?:M-PESA|Airtel Money|account) balance is\s*(?:Ksh|KES)\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchPay = paybillRegex.firstMatch(clean);
    if (matchPay != null) {
      final ref = matchPay.group(1) ?? '';
      final amt = _parseAmount(matchPay.group(2));
      final merchant = (matchPay.group(3) ?? 'Merchant').trim();
      final account = matchPay.group(4) ?? '';
      return build(
        ref: ref,
        type: 'expense',
        amount: amt,
        fee: _parseAmount(matchPay.group(6)),
        merchant: account.isNotEmpty ? '$merchant ($account)' : merchant,
        balance: _parseAmount(matchPay.group(7)),
        category: _guessCategory(merchant),
        description: 'Paid KES ${_fmt(amt)} to $merchant',
        source: 'mpesa_paid',
      );
    }

    // ---- 4. Cash withdrawal (agent / ATM) ----------------------------------
    final withdrawRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.?\s+(?:on\s+.+?\s+)?(?:Withdraw|Withdrawn)\s+(?:Ksh|KES)\s*([\d,]+\.?\d*)\s+from\s+(.+?)\.\s*(?:New (?:M-PESA|Airtel Money|account) balance is\s*(?:Ksh|KES)\s*([\d,]+\.?\d*)\.?)?\s*(?:Transaction cost,?\s*(?:Ksh|KES)\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchWithdraw = withdrawRegex.firstMatch(clean);
    if (matchWithdraw != null) {
      final ref = matchWithdraw.group(1) ?? '';
      final amt = _parseAmount(matchWithdraw.group(2));
      final agent = (matchWithdraw.group(3) ?? 'Agent').trim();
      return build(
        ref: ref,
        type: 'transfer',
        amount: amt,
        fee: _parseAmount(matchWithdraw.group(5)),
        merchant: 'Withdrawal: $agent',
        balance: _parseAmount(matchWithdraw.group(4)),
        category: 'Cash / ATM Withdrawal',
        description: 'Withdrew KES ${_fmt(amt)} from $agent',
        source: 'mpesa_withdraw',
      );
    }

    // ---- 5. Airtime purchase ------------------------------------------------
    final airtimeRegex = RegExp(
      r'([A-Z0-9]+)\s+Confirmed\.?\s+You bought\s+(?:Ksh|KES)\s*([\d,]+\.?\d*)\s+of airtime.*?(?:New (?:M-PESA|Airtel Money) balance is\s*(?:Ksh|KES)\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchAirtime = airtimeRegex.firstMatch(clean);
    if (matchAirtime != null) {
      final ref = matchAirtime.group(1) ?? '';
      final amt = _parseAmount(matchAirtime.group(2));
      return build(
        ref: ref,
        type: 'expense',
        amount: amt,
        merchant: 'Airtime Top-up',
        balance: _parseAmount(matchAirtime.group(3)),
        category: 'Airtime & Data',
        description: 'Bought KES ${_fmt(amt)} airtime',
        source: 'airtime',
      );
    }

    // ---- 6. Deposit into wallet ---------------------------------------------
    final depositRegex = RegExp(
      r'(?:([A-Z0-9]{6,})\s+Confirmed\.?\s+)?(?:You have\s+)?(?:deposited|Give)\s+(?:Ksh|KES)\s*([\d,]+\.?\d*)\s+(?:to|into|in)\s+(.+?)\.\s*(?:New (?:M-PESA|Airtel Money|account) balance is\s*(?:Ksh|KES)\s*([\d,]+\.?\d*))?',
      caseSensitive: false,
    );
    final matchDeposit = depositRegex.firstMatch(clean);
    if (matchDeposit != null) {
      final amt = _parseAmount(matchDeposit.group(2));
      final target = (matchDeposit.group(3) ?? 'Wallet').trim();
      return build(
        ref: matchDeposit.group(1) ?? '',
        type: 'transfer',
        amount: amt,
        merchant: 'Deposit: $target',
        balance: _parseAmount(matchDeposit.group(4)),
        category: 'Cash Deposit',
        description: 'Deposited KES ${_fmt(amt)} to $target',
        source: 'deposit',
      );
    }

    // ---- 7. Bank / card alerts (Equity, KCB, Co-op, Absa, NCBA, Stanbic) ----
    //
    // These come in every word order imaginable:
    //   "debited with KES 4,500 at JAVA HOUSE"        verb -> amount -> merchant
    //   "KES 2,300 debited from account X for KPLC"   amount -> verb -> merchant
    //   "debited to QUICKMART LTD KES 1,150"          verb -> merchant -> amount
    //
    // Rather than enumerate orderings in one unreadable pattern, strip the
    // balance clause, then locate the verb and the transaction amount
    // independently.
    final verbMatch = RegExp(
      r'\b(debited|credited|deposited|transferred|withdrawn|received)\b',
      caseSensitive: false,
    ).firstMatch(clean);

    if (verbMatch != null) {
      final verb = (verbMatch.group(1) ?? '').toLowerCase();

      // Remove the "Available balance is KES X" clause so its figure is never
      // mistaken for the transaction amount.
      final body = clean.replaceAll(_balanceClauseRegex, ' ');

      final amountMatch = RegExp(
        r'(?:KES|Ksh|KSHS?)\s*([\d,]+\.?\d*)',
        caseSensitive: false,
      ).firstMatch(body);

      if (amountMatch != null) {
        final amt = _parseAmount(amountMatch.group(1));
        if (amt > 0) {
          final merchant = _extractBankMerchant(body) ??
              _guessBankName(clean) ??
              'Bank Transaction';

          final isCredit =
              verb == 'credited' || verb == 'deposited' || verb == 'received';

          return build(
            ref: _extractBankRef(clean),
            type: isCredit ? 'income' : 'expense',
            amount: amt,
            merchant: merchant,
            balance: extractBalance(clean),
            category: isCredit ? 'Income' : _guessCategory(merchant),
            description:
                '${isCredit ? "Received" : "Spent"} KES ${_fmt(amt)} at $merchant',
            source: 'bank_alert',
          );
        }
      }
    }

    return null;
  }

  /// Matches the trailing "New / Available / Current balance is KES X" clause
  /// that most carriers and banks append.
  static final RegExp _balanceClauseRegex = RegExp(
    r'(?:new|available|current|your)\s+(?:[A-Za-z/\-]+\s+){0,3}bal(?:ance)?(?:\s+is)?[:\s]*(?:Ksh|KES|KSHS?)\s*[\d,]+\.?\d*',
    caseSensitive: false,
  );

  /// Reads a stated account/wallet balance from anywhere in the message.
  @visibleForTesting
  double? extractBalance(String text) {
    final m = RegExp(
      r'(?:new|available|current|your)\s+(?:[A-Za-z/\-]+\s+){0,3}bal(?:ance)?(?:\s+is)?[:\s]*(?:Ksh|KES|KSHS?)\s*([\d,]+\.?\d*)',
      caseSensitive: false,
    ).firstMatch(text);
    if (m == null) return null;
    final value = _parseAmount(m.group(1));
    return value > 0 ? value : null;
  }

  /// Picks the counterparty out of a bank alert by walking the
  /// at/to/from/for phrases and skipping the ones that just name the account.
  String? _extractBankMerchant(String body) {
    // The capture stops before the next at/to/from/for so that a phrase like
    // "from account 0123456789 for KPLC TOKENS" yields two candidates rather
    // than one long one that gets rejected as an account reference.
    final matches = RegExp(
      r'\b(?:at|to|from|for)\s+((?:(?!\s+(?:at|to|from|for)\s)[^.,;])+)',
      caseSensitive: false,
    ).allMatches(body);

    for (final m in matches) {
      var candidate = (m.group(1) ?? '').trim();

      // Drop a trailing currency amount: "QUICKMART LTD KES 1,150.00".
      candidate = candidate
          .replaceAll(
              RegExp(r'(?:KES|Ksh|KSHS?)\s*[\d,]+\.?\d*', caseSensitive: false), '')
          .trim();

      // Skip phrases that only identify the account holder's own account.
      if (RegExp(r'^(?:your\s+|the\s+|my\s+)?(?:a/c|ac|acct|account)\b',
              caseSensitive: false)
          .hasMatch(candidate)) {
        continue;
      }

      if (candidate.isEmpty) continue;
      if (!RegExp(r'[A-Za-z]').hasMatch(candidate)) continue;

      return candidate.length > 60 ? candidate.substring(0, 60).trim() : candidate;
    }

    return null;
  }

  // ==========================================================================
  //  DATE / TIME EXTRACTION
  // ==========================================================================

  /// Pulls the transaction date out of the message text.
  ///
  /// Kenyan carrier formats put the date as `d/M/yy` and the time as
  /// `h:mm AM/PM`, e.g. "on 29/8/26 at 10:15 PM". Banks tend to use
  /// `dd-MM-yyyy` or `yyyy-MM-dd`. Returns null when nothing parses, so the
  /// caller can fall back to "now" and flag the entry as undated.
  @visibleForTesting
  DateTime? extractDateTime(String text) {
    // --- date part ---
    int? day, month, year;

    // d/M/yy, d/M/yyyy, d-M-yy, d.M.yy
    final slash = RegExp(r'\b(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})\b').firstMatch(text);
    // yyyy-MM-dd
    final iso = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b').firstMatch(text);
    // 29 Aug 2026 / 29th August 26
    final worded = RegExp(
      r'\b(\d{1,2})(?:st|nd|rd|th)?\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\.?\s+(\d{2,4})\b',
      caseSensitive: false,
    ).firstMatch(text);

    if (iso != null) {
      year = int.tryParse(iso.group(1)!);
      month = int.tryParse(iso.group(2)!);
      day = int.tryParse(iso.group(3)!);
    } else if (slash != null) {
      day = int.tryParse(slash.group(1)!);
      month = int.tryParse(slash.group(2)!);
      year = _normaliseYear(int.tryParse(slash.group(3)!));
    } else if (worded != null) {
      day = int.tryParse(worded.group(1)!);
      month = _monthFromName(worded.group(2)!);
      year = _normaliseYear(int.tryParse(worded.group(3)!));
    }

    if (day == null || month == null || year == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;

    // --- time part (optional) ---
    int hour = 0;
    int minute = 0;

    final twelveHour = RegExp(
      r'\b(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([AaPp])\.?[Mm]\.?\b',
    ).firstMatch(text);
    final twentyFour = RegExp(r'\b(\d{1,2}):(\d{2})(?::\d{2})?\b').firstMatch(text);

    if (twelveHour != null) {
      hour = int.tryParse(twelveHour.group(1)!) ?? 0;
      minute = int.tryParse(twelveHour.group(2)!) ?? 0;
      final meridiem = twelveHour.group(4)!.toLowerCase();
      if (meridiem == 'p' && hour != 12) hour += 12;
      if (meridiem == 'a' && hour == 12) hour = 0;
    } else if (twentyFour != null) {
      hour = int.tryParse(twentyFour.group(1)!) ?? 0;
      minute = int.tryParse(twentyFour.group(2)!) ?? 0;
    }

    if (hour > 23 || minute > 59) {
      hour = 0;
      minute = 0;
    }

    try {
      final parsed = DateTime(year, month, day, hour, minute);
      // Reject a date the calendar rolled over (e.g. 31 Feb) or an absurd year.
      if (parsed.day != day || parsed.month != month) return null;
      if (parsed.year < 2000 || parsed.year > DateTime.now().year + 1) return null;
      return parsed;
    } catch (_) {
      return null;
    }
  }

  int? _normaliseYear(int? raw) {
    if (raw == null) return null;
    if (raw >= 1000) return raw;
    // Two-digit years: 00-99 map into the 2000s.
    return 2000 + raw;
  }

  int? _monthFromName(String name) {
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    return months[name.toLowerCase().substring(0, 3)];
  }

  // ==========================================================================
  //  HELPERS
  // ==========================================================================

  double _parseAmount(String? raw) {
    if (raw == null) return 0.0;
    final sanitized = raw.replaceAll(',', '').trim();
    return double.tryParse(sanitized) ?? 0.0;
  }

  String _fmt(double v) => v.toStringAsFixed(2);

  /// Bank alerts rarely carry an M-Pesa style code, but many include a
  /// transaction or reference number we can use for de-duplication.
  String _extractBankRef(String text) {
    final ref = RegExp(
      r'(?:ref(?:erence)?|txn|transaction)\s*(?:no\.?|number|id)?[:\s#]+([A-Za-z0-9\-]{4,})',
      caseSensitive: false,
    ).firstMatch(text);
    return ref?.group(1)?.trim() ?? '';
  }

  String? _guessBankName(String text) {
    final t = text.toLowerCase();
    const banks = {
      'equity': 'Equity Bank',
      'kcb': 'KCB Bank',
      'co-op': 'Co-operative Bank',
      'cooperative': 'Co-operative Bank',
      'absa': 'Absa Bank',
      'ncba': 'NCBA Bank',
      'stanbic': 'Stanbic Bank',
      'dtb': 'Diamond Trust Bank',
      'family bank': 'Family Bank',
      'i&m': 'I&M Bank',
      'standard chartered': 'Standard Chartered',
      'airtel money': 'Airtel Money',
      'airtel': 'Airtel Money',
      't-kash': 'T-Kash',
    };
    for (final entry in banks.entries) {
      if (t.contains(entry.key)) return entry.value;
    }
    return null;
  }

  String _guessCategory(String merchant) {
    final m = merchant.toLowerCase();
    if (m.contains('naivas') ||
        m.contains('quickmart') ||
        m.contains('carrefour') ||
        m.contains('supermarket') ||
        m.contains('chandarana')) {
      return 'Groceries & Household';
    }
    if (m.contains('kplc') ||
        m.contains('power') ||
        m.contains('nairobi water') ||
        m.contains('tokens') ||
        m.contains('rent')) {
      return 'Bills & Utilities';
    }
    if (m.contains('java') ||
        m.contains('kfc') ||
        m.contains('artcaffe') ||
        m.contains('restaurant') ||
        m.contains('hotel') ||
        m.contains('cafe') ||
        m.contains('pizza')) {
      return 'Dining & Food';
    }
    if (m.contains('total') ||
        m.contains('shell') ||
        m.contains('rubis') ||
        m.contains('ola') ||
        m.contains('uber') ||
        m.contains('bolt') ||
        m.contains('matatu')) {
      return 'Transportation & Fuel';
    }
    if (m.contains('airtime') ||
        m.contains('safaricom') ||
        m.contains('airtel') ||
        m.contains('faiba') ||
        m.contains('zuku')) {
      return 'Airtime & Internet';
    }
    if (m.contains('hospital') ||
        m.contains('chemist') ||
        m.contains('pharmacy') ||
        m.contains('clinic') ||
        m.contains('med')) {
      return 'Health & Medical';
    }
    return 'General Expense';
  }
}
