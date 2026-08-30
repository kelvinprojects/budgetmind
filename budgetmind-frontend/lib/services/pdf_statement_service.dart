import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/models.dart';

class PdfStatementService {
  static Future<Uint8List> generateStatementPdf({
    required String userName,
    required String userEmail,
    required DateTime startDate,
    required DateTime endDate,
    required List<Transaction> transactions,
    required List<Account> accounts,
    required double totalBalance,
  }) async {
    final pdf = pw.Document();

    final filteredTx = transactions.where((t) {
      return t.transactionDate.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
          t.transactionDate.isBefore(endDate.add(const Duration(days: 1)));
    }).toList();

    final double totalInflow = filteredTx
        .where((t) => t.type == 'income' || t.type == 'loan_received')
        .fold(0.0, (sum, t) => sum + t.amount);

    final double totalOutflow = filteredTx
        .where((t) => t.type == 'expense' || t.type == 'loan_repayment')
        .fold(0.0, (sum, t) => sum + t.amount);

    final double netSavings = totalInflow - totalOutflow;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (pw.Context context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 16),
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 1)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'BudgetMind',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('1F7A5C'),
                      ),
                    ),
                    pw.Text(
                      'Official Financial Statement & Audit Report',
                      style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Statement Period',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
                    ),
                    pw.Text(
                      '${DateFormat('MMM d, yyyy').format(startDate)} - ${DateFormat('MMM d, yyyy').format(endDate)}',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
        build: (pw.Context context) {
          return [
            pw.SizedBox(height: 16),

            // Account & User Info Block
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Account Holder: $userName', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                    pw.Text('Email: $userEmail', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    pw.Text('Generated: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('F1F8F5'),
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: PdfColor.fromHex('1F7A5C'), width: 1),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Current Pooled Net Balance', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.Text(
                        'KES ${totalBalance.toStringAsFixed(2)}',
                        style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('1F7A5C')),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 20),

            // Financial Summary Metrics Box
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('Total Inflow (Income)', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.Text('+KES ${totalInflow.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('1F7A5C'))),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('Total Outflow (Expenses)', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.Text('-KES ${totalOutflow.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('C2483B'))),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('Net Savings / Cashflow', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.Text('${netSavings >= 0 ? "+" : ""}KES ${netSavings.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: netSavings >= 0 ? PdfColor.fromHex('1F7A5C') : PdfColor.fromHex('C2483B'))),
                    ],
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 20),

            // Funding Sources Summary Table
            pw.Text('Funding Sources Breakdown', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1F7A5C)),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: ['Funding Source Name', 'Type', 'Current Balance (KES)'],
              data: accounts.map((acc) => [
                acc.name,
                acc.type.toUpperCase(),
                'KES ${acc.currentBalance.toStringAsFixed(2)}',
              ]).toList(),
            ),

            pw.SizedBox(height: 24),

            // Detailed Transactions Table
            pw.Text('Itemized Transaction Ledger (${filteredTx.length} records)', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 8),
            if (filteredTx.isEmpty)
              pw.Padding(
                padding: const pw.EdgeInsets.all(16),
                child: pw.Text('No transactions recorded during this period.', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
              )
            else
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF2E3832)),
                cellStyle: const pw.TextStyle(fontSize: 8),
                headers: ['Date', 'Merchant / Description', 'Type', 'Category', 'Amount (KES)'],
                data: filteredTx.map((tx) {
                  final isExpense = tx.type == 'expense' || tx.type == 'loan_repayment';
                  return [
                    DateFormat('yyyy-MM-dd').format(tx.transactionDate),
                    tx.merchant ?? tx.description ?? '-',
                    tx.type.toUpperCase(),
                    tx.categoryName ?? 'General',
                    '${isExpense ? "-" : "+"}KES ${tx.amount.toStringAsFixed(2)}',
                  ];
                }).toList(),
              ),
          ];
        },
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 16),
            child: pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount} • BudgetMind Personal Finance Kenya',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
            ),
          );
        },
      ),
    );

    return pdf.save();
  }

  static Future<void> exportAndShareStatement({
    required String userName,
    required String userEmail,
    required DateTime startDate,
    required DateTime endDate,
    required List<Transaction> transactions,
    required List<Account> accounts,
    required double totalBalance,
  }) async {
    final pdfBytes = await generateStatementPdf(
      userName: userName,
      userEmail: userEmail,
      startDate: startDate,
      endDate: endDate,
      transactions: transactions,
      accounts: accounts,
      totalBalance: totalBalance,
    );

    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: 'BudgetMind_Statement_${DateFormat('yyyyMMdd').format(startDate)}_${DateFormat('yyyyMMdd').format(endDate)}.pdf',
    );
  }
}
