import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'constants.dart';

/// アプリのテーマ設定（ゆるのり ポップ版）
///
/// 明るい・楽しい・ポップ・チャンキー。紫グラデ(#667eea→#764ba2)は廃止。
class AppTheme {
  // ---- ポップ配色パレット ----
  static const Color popPink = Color(0xFFFF8FD0);
  static const Color popPink2 = Color(0xFFFF6FB5);
  static const Color popPinkText = Color(0xFFC2185B);
  static const Color popYellow = Color(0xFFFFD166);
  static const Color popYellow2 = Color(0xFFFFD93D);
  static const Color popSky = Color(0xFF4D96FF);
  static const Color popSky2 = Color(0xFF5C9BFF);
  static const Color popMint = Color(0xFF43D19E);
  static const Color popMint2 = Color(0xFF6BCB77);
  // 白い字をのせる・白の上の字に使う。0xFF8A5CFF だと白との比が 4.15 で足りない
  static const Color popGrape = Color(0xFF7A4BF0);
  static const Color popGrapeShadow = Color(0xFF6A3FE0);
  static const Color popOrange = Color(0xFFFFB03B);

  // ライト
  static const Color lightBg = Color(0xFFFFF7FB);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF2B2B3A);
  static const Color lightSubText = Color(0xFF6B6B82);

  // ダーク（暗すぎない、グレープ寄りのポップ暗色）
  static const Color darkBg = Color(0xFF241F2B);
  static const Color darkCard = Color(0xFF2E2836);
  static const Color darkText = Color(0xFFF2ECF7);
  static const Color darkSubText = Color(0xFFB9AECB);

  // ---- 白い字をのせる塗り（ボタンとお知らせ）----
  // Colors.red / green / orange は白い字との濃淡の比が 4.5 に届かないので使わない
  static const Color dangerFill = Color(0xFFC62828);
  static const Color successFill = Color(0xFF2E7D32);
  static const Color warningFill = Color(0xFF9A4A00);

  /// カードの上にのせる「消す」系の赤い字。カードの外（グラデの上）では読めない
  static Color dangerText(bool isDark) =>
      isDark ? const Color(0xFFE57373) : const Color(0xFFD32F2F);

  /// 取り消せない操作を確定するボタン
  static ButtonStyle get dangerButton => FilledButton.styleFrom(
        backgroundColor: dangerFill,
        foregroundColor: Colors.white,
      );

  /// お知らせの字は、明るい画面でもダークでも白。塗りの色はどれも白が読める濃さ
  static SnackBarThemeData _snackBarTheme(Color fill) => SnackBarThemeData(
        backgroundColor: fill,
        contentTextStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 14,
          color: Colors.white,
        ),
      );

  /// 明るい色（ピンク・水色・黄・緑）の上にのせる字。白だと比が 2 前後で読めない
  static const Color inkOnPop = lightText;

  /// 白い字をのせる紫の背景（設定・カレンダー・検索など）。
  /// 小さい説明の字（white70）でも読める濃さにしている
  static List<Color> purpleGradient(bool isDark) => isDark
      ? const [Color(0xFF2C3E50), Color(0xFF34495E)]
      : const [Color(0xFF3D4CA6), Color(0xFF5C3888)];

  /// 「きょうのお題」の吹き出し
  static Color promptBg(bool isDark) =>
      isDark ? const Color(0xFF1F3A2C) : const Color(0xFFEAFFF2);
  static Color promptText(bool isDark) =>
      isDark ? const Color(0xFFB7F0CE) : const Color(0xFF0F6B3C);
  static Color promptLabel(bool isDark) =>
      isDark ? const Color(0xFF8FE3B4) : const Color(0xFF1B7A47);
  static Color promptSub(bool isDark) =>
      isDark ? const Color(0xFFA9DCC0) : const Color(0xFF3B6F55);

  /// ホームの「あつめたスタンプ」
  static Color stampsBg(bool isDark) =>
      isDark ? darkCard : const Color(0xFFFFF4FB);
  static Color stampsTitle(bool isDark) =>
      isDark ? const Color(0xFFE6A8D6) : const Color(0xFFA8368F);

  /// ホームの 4 つのボタン（字は inkOnPop）
  static const Color menuCalendar = Color(0xFFFF7B9C);
  static const Color menuReview = Color(0xFF4DC9FF);
  static const Color menuSearch = popOrange;
  static const Color menuStamps = popMint;

  /// ホームのヘッダーグラデ（ピンク→サニー黄）
  static const List<Color> headerGradient = [popPink, popYellow];

  /// 「書く」系ヘッダー/ボタンのグラデ（グレープ→スカイ）
  static const List<Color> writeGradient = [popGrape, popSky2];

  /// 色つきの見出し・案内・1 年のカードのグラデ。端から端まで inkOnPop が読める明るさ
  static const List<Color> stampsGradient = [Color(0xFFFF7FBF), Color(0xFFC9A6FF)];
  static const List<Color> townGradient = [Color(0xFFC4A8FF), Color(0xFF7DB8FF)];
  static const List<Color> reviewGradient = [Color(0xFF6FA8FF), popMint];
  static const List<Color> onboardLastGradient = [Color(0xFFC4A8FF), Color(0xFFFF8FC6)];

  /// 色つきの見出しの字。ダークは dimForDark で背景が暗くなるので白
  static Color headerText(bool isDark) => isDark ? Colors.white : inkOnPop;

  /// ふりかえりの数字（カードの上）。明るい画面は白の上で読める濃さにする
  static Color statEntries(bool isDark) =>
      isDark ? popSky : const Color(0xFF2F62C9);
  static Color statStreak(bool isDark) =>
      isDark ? popOrange : const Color(0xFFA84A00);
  static Color statMonth(bool isDark) => isDark ? popPink2 : popPinkText;
  static Color statChars(bool isDark) =>
      isDark ? popMint : const Color(0xFF0F7A57);

  /// タグの札
  static Color tagBg(bool isDark) =>
      isDark ? const Color(0xFF3A2E44) : const Color(0xFFFFE3F4);

  /// 時計・電池の色。[darkIcons] は明るい背景のとき true
  static SystemUiOverlayStyle systemOverlay({required bool darkIcons}) =>
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: darkIcons ? Brightness.dark : Brightness.light,
        statusBarBrightness: darkIcons ? Brightness.light : Brightness.dark,
      );

  /// 画面背景のグラデ（ほんのりポップ）
  static List<Color> pageGradient(bool isDark) => isDark
      ? const [Color(0xFF2A2333), Color(0xFF241F2B)]
      : const [Color(0xFFFFF0F8), Color(0xFFFFF7FB)];

  static Color cardColor(bool isDark) => isDark ? darkCard : lightCard;
  static Color textColor(bool isDark) => isDark ? darkText : lightText;
  static Color subTextColor(bool isDark) => isDark ? darkSubText : lightSubText;

  /// アクセントグラデをダーク時だけ暗く落とす（ヘッダーの眩しさ対策）。
  /// 各色を darkBg 方向へ寄せ、色味だけ残した暗色バンドにする。
  static List<Color> dimForDark(List<Color> colors, bool isDark) {
    if (!isDark) return colors;
    return [for (final c in colors) Color.lerp(c, darkBg, 0.80)!];
  }

  /// ライトテーマ
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: const ColorScheme.light(
        primary: popGrape,
        secondary: popPink2,
        surface: lightCard,
        onPrimary: Colors.white,
        onSurface: lightText,
      ),
      scaffoldBackgroundColor: lightBg,
      snackBarTheme: _snackBarTheme(lightText),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: lightCard,
        foregroundColor: lightText,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: lightCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFFAF8FF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.borderRadius),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.all(AppConstants.paddingMedium),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: popGrape,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.paddingLarge,
            vertical: AppConstants.paddingMedium,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.borderRadius),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: popPink2,
        foregroundColor: Colors.white,
      ),
    );
  }

  /// ダークテーマ
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: popPink,
        secondary: popSky,
        surface: darkCard,
        onPrimary: Color(0xFF2B2137),
        onSurface: darkText,
      ),
      scaffoldBackgroundColor: darkBg,
      snackBarTheme: _snackBarTheme(const Color(0xFF4A4358)),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: darkCard,
        foregroundColor: darkText,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.borderRadius),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF352E40),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.borderRadius),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.all(AppConstants.paddingMedium),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: popPink2,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.paddingLarge,
            vertical: AppConstants.paddingMedium,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.borderRadius),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: popPink2,
        foregroundColor: Colors.white,
      ),
    );
  }
}
