import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/ui/app_material.dart';

class LocaleCubit extends Cubit<Locale> {
  LocaleCubit(this._preferences)
    : super(_localeFromString(_preferences.getString('language')));

  final SharedPreferences _preferences;

  Future<void> setLanguage(String languageCode) async {
    final locale = Locale(languageCode);
    emit(locale);
    await _preferences.setString('language', languageCode);
  }

  static Locale _localeFromString(String? value) =>
      value == 'en' ? const Locale('en') : const Locale('fr');
}
