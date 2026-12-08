import 'package:flutter/material.dart';
import '../viewmodels/transaction_viewmodel.dart';

class TransactionStateView extends StatelessWidget {
  final TransactionUiState state;
  final String? errorMessage;
  final VoidCallback onRetry;
  final Widget emptyWidget;
  final Widget dataWidget;

  const TransactionStateView({
    super.key,
    required this.state,
    required this.onRetry,
    required this.emptyWidget,
    required this.dataWidget,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case TransactionUiState.loading:
        return const Center(
          child: CircularProgressIndicator(),
        );
      case TransactionUiState.error:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 12),
                Text(
                  errorMessage ?? 'Terjadi kesalahan saat memuat data.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: onRetry,
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        );
      case TransactionUiState.empty:
        return emptyWidget;
      case TransactionUiState.data:
        return dataWidget;
    }
  }
}