import 'package:flutter/material.dart';
import '../services/payment_launcher_service.dart';
import '../theme/theme.dart';

class MakePaymentBottomSheet extends StatelessWidget {
  const MakePaymentBottomSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: BudgetMindColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const MakePaymentBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gateways = PaymentLauncherService.availableGateways;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Initiate Payment',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Tap to launch app or dial official USSD code',
                    style: TextStyle(fontSize: 12, color: BudgetMindColors.textMuted),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, color: BudgetMindColors.textMuted),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: gateways.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final gw = gateways[index];
                final color = _getGatewayColor(gw.type);

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: BudgetMindColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(_getGatewayIcon(gw.type), color: color, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              gw.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              gw.description,
                              style: const TextStyle(fontSize: 11, color: BudgetMindColors.textMuted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Action buttons: App and USSD
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (gw.type == 'stk') ...[
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: color,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: const Size(60, 32),
                              ),
                              onPressed: () async {
                                Navigator.of(context).pop();
                                await PaymentLauncherService.launchApp(gw.appPackage);
                              },
                              child: const Text('Open STK', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ] else ...[
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white70,
                                side: BorderSide(color: Colors.white.withOpacity(0.2)),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                minimumSize: const Size(48, 32),
                              ),
                              onPressed: () async {
                                Navigator.of(context).pop();
                                final launched = await PaymentLauncherService.launchApp(gw.appPackage);
                                if (!launched) {
                                  await PaymentLauncherService.launchUssd(gw.ussdCode);
                                }
                              },
                              child: const Text('App', style: TextStyle(fontSize: 11)),
                            ),
                            const SizedBox(width: 6),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: color,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: const Size(58, 32),
                              ),
                              onPressed: () async {
                                Navigator.of(context).pop();
                                await PaymentLauncherService.launchUssd(gw.ussdCode);
                              },
                              child: Text(gw.ussdCode, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Color _getGatewayColor(String type) {
    switch (type) {
      case 'mpesa':
      case 'stk':
        return const Color(0xFF4CAF50);
      case 'equity':
        return const Color(0xFF8B263E);
      case 'dtb':
        return const Color(0xFFD32F2F);
      case 'kcb':
        return const Color(0xFF2E7D32);
      case 'coop':
        return const Color(0xFF1565C0);
      case 'ncba':
        return const Color(0xFF4527A0);
      case 'absa':
        return const Color(0xFFC2185B);
      default:
        return BudgetMindColors.primary;
    }
  }

  IconData _getGatewayIcon(String type) {
    switch (type) {
      case 'mpesa':
      case 'stk':
        return Icons.phone_android;
      case 'equity':
      case 'kcb':
      case 'dtb':
      case 'coop':
      case 'ncba':
      case 'absa':
        return Icons.account_balance;
      default:
        return Icons.payment;
    }
  }
}
