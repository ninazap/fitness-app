import 'package:flutter/material.dart';
import 'today_screen.dart';
import 'cycle_screen.dart';
import 'workouts_screen.dart';
import 'profile_screen.dart';
import '../widgets/bottom_nav_bar.dart';

class HomeScreen extends StatefulWidget {
  final String userLogin;

  const HomeScreen({Key? key, required this.userLogin}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      TodayScreen(userLogin: widget.userLogin),
      const CycleScreen(),
      const WorkoutsScreen(),
      ProfileScreen(userLogin: widget.userLogin), // Передаем логин
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
    );
  }
}