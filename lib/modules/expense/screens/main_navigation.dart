import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_screen.dart';
import 'beranda_screen.dart';
import 'expense_list_screen.dart';
import 'add_expense_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  late List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = _buildScreens();
  }

  List<Widget> _buildScreens({Key? berandaKey, Key? riwayatKey}) {
    return [
      BerandaScreen(
        key: berandaKey,
        onLihatSemuaRiwayat: () {
          setState(() {
            _selectedIndex = 1;
          });
        },
      ),
      ExpenseListScreen(key: riwayatKey),
      // <-- BAGIAN INI YANG MENGGANTIKAN 'Halaman Anggaran (Tempat kerja Nasywa besok)'
      BudgetScreen(
        onLihatPengeluaran: () {
          setState(() {
            _selectedIndex = 1;
          });
        },
      ),
      const Center(
        child: Text(
          'Halaman Profil\n(Tempat kerja Lyvia besok)',
          textAlign: TextAlign.center,
        ),
      ),
    ];
  }

  void _showCenterSuccessOverlay(BuildContext context) {
    final overlay = Overlay.of(context, rootOverlay: true);

    final entry = OverlayEntry(
      builder: (overlayContext) => Positioned.fill(
        child: IgnorePointer(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xE60F172A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Yeay! Pengeluaran berhasil tercatat!',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    overlay.insert(entry);
    Future.delayed(const Duration(seconds: 2), () {
      if (entry.mounted) {
        entry.remove();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      floatingActionButton: _selectedIndex != 3
          ? FloatingActionButton(
              backgroundColor: const Color(0xFF2563EB),
              onPressed: () async {
                final BudgetViewModel budgetViewModel =
                    context.read<BudgetViewModel>();

                final result = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute<bool>(
                    builder: (routeContext) => const AddExpenseScreen(),
                  ),
                );
                if (!context.mounted) return;

                setState(() {
                  _screens = _buildScreens(
                    berandaKey: UniqueKey(),
                    riwayatKey: UniqueKey(),
                  );
                });

                if (result == true) {
                  _showCenterSuccessOverlay(context);
                  // <-- HITUNG ULANG ANGGARAN OTOMATIS SETELAH TRANSAKSI BARU
                  await budgetViewModel.recalculateAfterExpenseChange();
                }
              },
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex,
        selectedItemColor: const Color(0xFF2563EB),
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Beranda'),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: 'Riwayat'),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: 'Anggaran',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}