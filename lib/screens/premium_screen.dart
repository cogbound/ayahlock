import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/l10n.dart';
import '../premium/premium.dart';

const _green = Color(0xFF0F6B55);
const _muted = Color(0xFF52655E);

String _planName(String id) => switch (id) {
      premiumMonthly => t('Monthly'),
      premiumYearly => t('Yearly'),
      _ => t('Lifetime (one payment)'),
    };

/// Shows what Premium includes and the three plans from Google Play.
class PremiumScreen extends StatelessWidget {
  final AppState state;
  const PremiumScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final pr = state.premium;
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: Text(t('Premium'))),
          body: ListView(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              const Icon(Icons.workspace_premium, size: 64, color: Color(0xFFC99A3A)),
              const SizedBox(height: 8),
              Text(pr.active ? t('Premium is active') : t('Go Premium'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 20),
              for (final b in [
                t('No ads'),
                t('All lock screen backgrounds and photos'),
                t('All share image backgrounds'),
                t('Move, align and resize the verse'),
                t('A second translation in the Quran reader'),
                t('Support the app and keep it growing'),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle, color: _green),
                      const SizedBox(width: 12),
                      Expanded(child: Text(b, style: const TextStyle(fontSize: 16))),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              // Before the app is on Google Play there are no products to buy,
              // so show the three plans as a preview.
              if (!pr.active && pr.products.isEmpty) ...[
                for (final id in const [premiumMonthly, premiumYearly, premiumLifetime])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                      onPressed: null,
                      child: Row(
                        children: [
                          Expanded(child: Text(_planName(id), style: const TextStyle(fontSize: 16))),
                          Text(t('After launch'), style: const TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                Text(
                  t('Purchases are not available yet. They will work once the app is on Google Play.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _muted),
                ),
              ],
              if (!pr.active)
                for (final d in pr.products)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                      onPressed: pr.busy ? null : () => pr.buy(d),
                      child: Row(
                        children: [
                          Expanded(child: Text(_planName(d.id), style: const TextStyle(fontSize: 16))),
                          Text(d.price, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
              if (pr.message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    pr.message == 'pending' ? t('Purchase pending. It will finish automatically.') : pr.message!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _muted),
                  ),
                ),
              if (pr.storeAvailable)
                TextButton(
                  onPressed: pr.busy ? null : pr.restore,
                  child: Text(t('Restore purchases')),
                ),
              if (kDebugMode) ...[
                const Divider(height: 32),
                SwitchListTile(
                  title: const Text('Developer: unlock Premium (testing only)'),
                  subtitle: const Text('Only in debug builds. Never shown to users.'),
                  value: pr.debugUnlock,
                  onChanged: pr.setDebugUnlock,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
