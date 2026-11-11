import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_colors.dart';
import '../state/app_state.dart';

class ProfileScreen extends StatelessWidget {
  final String userLogin;

  const ProfileScreen({Key? key, required this.userLogin}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, appState, child) {
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            title: const Text(
              'Профиль',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(
                  child: CircleAvatar(
                    radius: 40,
                    backgroundColor: AppColors.chipBackground,
                    child: Icon(Icons.person, size: 40, color: AppColors.primary),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    userLogin,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                const Text(
                  'Настройки цикла',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                _buildSettingItem('Средняя длина цикла', '${appState.cycleLength} дней'),
                _buildSettingItem('Длительность менструации', '${appState.periodLength} дней'),
                _buildSettingItem(
                  'Дата последней менструации',
                  appState.lastPeriodDate != null
                      ? '${appState.lastPeriodDate!.day}.${appState.lastPeriodDate!.month}.${appState.lastPeriodDate!.year}'
                      : 'Не указана',
                ),
                const SizedBox(height: 16),
                const Text(
                  'Текущие симптомы',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                _buildSettingItem('Тяжесть внизу живота', '${appState.symptoms['Тяжесть внизу живота']}/10'),
                _buildSettingItem('Настроение', '${appState.symptoms['Настроение']}/10'),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingItem(String title, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}