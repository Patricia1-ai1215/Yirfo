import '../../../core/ui/app_material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit(this._preferences)
    : super(_modeFromString(_preferences.getString('appearance')));

  final SharedPreferences _preferences;

  Future<void> setThemeMode(ThemeMode mode) async {
    emit(mode);
    await _preferences.setString('appearance', mode.name);
  }

  static ThemeMode _modeFromString(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}
