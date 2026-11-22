import 'package:flutter/material.dart';

import 'cycle_screen.dart';
import 'profile_screen.dart';
import 'today_screen.dart';
import 'workouts_screen.dart';
import 'theme.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    const pages = [
      TodayScreen(),
      CycleScreen(),
      WorkoutsScreen(),
      ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Color(0x11000000), blurRadius: 10, offset: Offset(0, -2))],
        ),
        child: SafeArea(
          top: false,
          child: BottomNavigationBar(
            currentIndex: index,
            onTap: (i) => setState(() => index = i),
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            selectedItemColor: AppColors.primary,
            unselectedItemColor: AppColors.textSecondary,
            selectedFontSize: 10,
            unselectedFontSize: 10,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.wb_sunny_outlined), label: 'СЕГОДНЯ'),
              BottomNavigationBarItem(icon: Icon(Icons.calendar_today_outlined), label: 'ЦИКЛ'),
              BottomNavigationBarItem(icon: Icon(Icons.fitness_center), label: 'ТРЕНИРОВКИ'),
              BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'ПРОФИЛЬ'),
            ],
          ),
        ),
      ),
    );
  }
}
