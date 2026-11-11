import 'package:flutter/material.dart';

enum CyclePhase {
  menstrual,      // Менструация (дни 1-5)
  follicular,     // Фолликулярная (дни 6-13)
  ovulatory,      // Овуляторная (дни 14-16)
  luteal,         // Лютеиновая (дни 17-28)
}

class AppState extends ChangeNotifier {
  // Данные цикла
  DateTime? lastPeriodDate;
  int cycleLength = 28;
  int periodLength = 5;

  // Симптомы (0-10)
  Map<String, int> symptoms = {
    'Тяжесть внизу живота': 0,
    'Настроение': 5,
  };

  // Лайкнутые упражнения
  Set<String> likedExercises = {};

  // Расчет текущего дня цикла
  int getCurrentDay() {
    if (lastPeriodDate == null) return 1;
    final daysDifference = DateTime.now().difference(lastPeriodDate!).inDays;
    return (daysDifference % cycleLength) + 1;
  }

  // Определение фазы цикла
  CyclePhase getCurrentPhase() {
    final currentDay = getCurrentDay();

    if (currentDay <= periodLength) {
      return CyclePhase.menstrual;
    } else if (currentDay <= 13) {
      return CyclePhase.follicular;
    } else if (currentDay <= 16) {
      return CyclePhase.ovulatory;
    } else {
      return CyclePhase.luteal;
    }
  }

  // Получение названия фазы
  String getPhaseName(CyclePhase phase) {
    switch (phase) {
      case CyclePhase.menstrual:
        return 'Менструальная фаза';
      case CyclePhase.follicular:
        return 'Фолликулярная фаза';
      case CyclePhase.ovulatory:
        return 'Овуляторная фаза';
      case CyclePhase.luteal:
        return 'Лютеиновая фаза';
    }
  }

  // Установка даты последней менструации
  void setLastPeriodDate(DateTime date) {
    lastPeriodDate = date;
    notifyListeners();
  }

  // Обновление симптома
  void updateSymptom(String symptom, int value) {
    symptoms[symptom] = value;
    notifyListeners();
  }

  // Переключение лайка упражнения
  void toggleLike(String exerciseTitle) {
    if (likedExercises.contains(exerciseTitle)) {
      likedExercises.remove(exerciseTitle);
    } else {
      likedExercises.add(exerciseTitle);
    }
    notifyListeners();
  }

  // Проверка лайка
  bool isLiked(String exerciseTitle) {
    return likedExercises.contains(exerciseTitle);
  }

  // Получение рекомендованной тренировки на основе симптомов
  String getRecommendedWorkout() {
    final discomfort = symptoms['Тяжесть внизу живота'] ?? 0;
    final mood = symptoms['Настроение'] ?? 5;

    if (discomfort >= 7 || mood <= 3) {
      return 'Восстановительная: растяжка и йога';
    } else if (discomfort >= 4) {
      return 'Мягкая силовая: низ тела';
    } else {
      return 'Интенсивная силовая: все группы мышц';
    }
  }

  // Расчет уровня энергии на основе симптомов и фазы
  String getEnergyDescription() {
    final discomfort = symptoms['Тяжесть внизу живота'] ?? 0;
    final mood = symptoms['Настроение'] ?? 5;

    if (discomfort >= 5 || mood <= 3) {
      return 'Энергия снижена — нужен отдых и легкая активность.';
    }
    if (getCurrentPhase() == CyclePhase.ovulatory) {
      return 'Энергия на максимуме — время для силовых рекордов!';
    }
    return 'Энергия в норме — отличная база для прогресса.';
  }

  // Получение списка упражнений в зависимости от рекомендации
  List<Map<String, String>> getCurrentWorkoutExercises() {
    final workout = getRecommendedWorkout();

    if (workout.contains('Восстановительная')) {
      return [
        {'id': 'ex1', 'title': 'Поза ребенка', 'sets': '3 подхода по 40 сек'},
        {'id': 'ex2', 'title': 'Кошка-корова', 'sets': '3 подхода по 10 раз'},
        {'id': 'ex3', 'title': 'Растяжка квадрицепса лежа', 'sets': '2 подхода по 30 сек на ногу'},
        {'id': 'ex4', 'title': 'Скручивания на расслабление', 'sets': '3 подхода по 15 раз'},
        {'id': 'ex5', 'title': 'Шавасана (полное расслабление)', 'sets': '5 мин'},
      ];
    } else if (workout.contains('Мягкая силовая')) {
      return [
        {'id': 'ex1', 'title': 'Приседания с собственным весом', 'sets': '3 подхода по 15 раз'},
        {'id': 'ex2', 'title': 'Ягодичный мостик', 'sets': '3 подхода по 20 раз'},
        {'id': 'ex3', 'title': 'Выпады назад', 'sets': '3 подхода по 12 раз на ногу'},
        {'id': 'ex4', 'title': 'Планка классическая', 'sets': '3 подхода по 40 сек'},
        {'id': 'ex5', 'title': 'Растяжка квадрицепса', 'sets': '2 подхода по 30 сек'},
      ];
    } else {
      // Интенсивная силовая
      return [
        {'id': 'ex1', 'title': 'Приседания с прыжком', 'sets': '4 подхода по 15 раз'},
        {'id': 'ex2', 'title': 'Берпи', 'sets': '3 подхода по 12 раз'},
        {'id': 'ex3', 'title': 'Выпады с гантелями', 'sets': '4 подхода по 12 раз на ногу'},
        {'id': 'ex4', 'title': 'Планка с отжиманием', 'sets': '3 подхода по 1 мин'},
        {'id': 'ex5', 'title': 'Скалолаз', 'sets': '3 подхода по 40 сек'},
      ];
    }
  }
}