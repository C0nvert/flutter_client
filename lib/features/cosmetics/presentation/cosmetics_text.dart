import 'package:fluxer_app/material_ui.dart';

/// The words of the shop. They live here and not in the app's translation files
/// so that updates of the app don't touch them.
class CosmeticsText {
  const CosmeticsText._(this._index);

  factory CosmeticsText.of(BuildContext context) =>
      CosmeticsText._(switch (Localizations.localeOf(context).languageCode) {
        'de' => 1,
        'ru' => 2,
        _ => 0,
      });

  final int _index;

  String _pick(String en, String de, String ru) => <String>[en, de, ru][_index];

  static const String shop = 'Shop';

  String get yourProfile => _pick('Your profile', 'Dein Profil', 'Ваш профиль');
  String get bundles => _pick('Bundles', 'Pakete', 'Наборы');
  String get decorations => _pick('Decorations', 'Dekorationen', 'Украшения');
  String get nameplates => _pick('Nameplates', 'Namensschilder', 'Таблички');
  String get effects => _pick('Effects', 'Effekte', 'Эффекты');
  String get frames => _pick('Frames', 'Rahmen', 'Рамки');
  String get decoration =>
      _pick('Avatar decoration', 'Avatardekoration', 'Украшение аватара');
  String get nameplate => _pick('Nameplate', 'Namensschild', 'Табличка');
  String get effect =>
      _pick('Profile effect', 'Profil-Effekt', 'Эффект профиля');
  String get frame => _pick('Profile frame', 'Profilrahmen', 'Рамка профиля');
  String get nameStyle =>
      _pick('Display name style', 'Anzeigename-Stil', 'Стиль имени');
  String get colors => _pick('Profile colors', 'Profilfarben', 'Цвета профиля');
  String get none => _pick('None', 'Keine', 'Нет');
  String get search => _pick('Search', 'Suchen', 'Поиск');
  String get cancel => _pick('Cancel', 'Abbrechen', 'Отмена');
  String get apply => _pick('Apply', 'Anwenden', 'Применить');
  String get wearAll => _pick('Wear everything', 'Alles anlegen', 'Надеть всё');
  String get takeOff => _pick('Take off', 'Ablegen', 'Снять');
  String get tryAgain => _pick('Try again', 'Nochmal versuchen', 'Повторить');
  String get nothingFound =>
      _pick('Nothing found.', 'Nichts gefunden.', 'Ничего не найдено.');
  String get failed => _pick(
    "The shop couldn't load.",
    'Der Shop konnte nicht geladen werden.',
    'Не удалось загрузить магазин.',
  );
  String get unsupported => _pick(
    'This server has no shop.',
    'Dieser Server hat keinen Shop.',
    'На этом сервере нет магазина.',
  );
  String get empty => _pick(
    'Nothing here yet. Admins add bundles in the browser under Settings > Shop.',
    'Noch nichts da. Admins fügen Pakete im Browser unter Einstellungen > Shop hinzu.',
    'Пока пусто. Администраторы добавляют наборы в браузере: Настройки > Магазин.',
  );
  String get intro => _pick(
    'Everything here is free for everyone.',
    'Hier ist alles für alle kostenlos.',
    'Здесь всё бесплатно для всех.',
  );
  String get notSaved => _pick(
    "That couldn't be saved. Try again.",
    'Das konnte nicht gespeichert werden. Versuch es nochmal.',
    'Не удалось сохранить. Попробуйте ещё раз.',
  );
  String get font => _pick('Font', 'Schrift', 'Шрифт');
  String get look => _pick('Effect', 'Effekt', 'Эффект');
  String get firstColor => _pick('First color', 'Erste Farbe', 'Первый цвет');
  String get secondColor =>
      _pick('Second color', 'Zweite Farbe', 'Второй цвет');
}
