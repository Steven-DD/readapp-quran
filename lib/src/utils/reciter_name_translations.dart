import "package:al_furkan/src/utils/ui_l10n.dart";

/// ترجمة أسماء القراء للعربية
/// Reciter name translations to Arabic
class ReciterNameTranslations {
  static final Map<String, String> _arabicNames = {
    // قراء مشهورون
    'Abdul Basit Abdus Samad': 'عبد الباسط عبد الصمد',
    'Mahmoud Khalil Al-Husary': 'محمود خليل الحصري',
    'Mahmoud Khalil Al-Husary (Teacher)': 'محمود خليل الحصري (معلم)',
    'Mishari Rashid Alafasy': UiL10n.tStatic('مشاري راشد العفاسي'),
    'Saad Al-Ghamdi': UiL10n.tStatic('سعد الغامدي'),
    'Maher Al Muaiqly': UiL10n.tStatic('ماهر المعيقلي'),
    'Mohamed Siddiq al-Minshawi': 'محمد صديق المنشاوي',
    'Mohamed Siddiq al-Minshawi (Teacher)': 'محمد صديق المنشاوي (معلم)',
    'Yasser Ad-Dussary': UiL10n.tStatic('ياسر الدوسري'),
    'Abdur-Rahman as-Sudais': UiL10n.tStatic('عبد الرحمن السديس'),
    'Abu Bakr al-Shatri': UiL10n.tStatic('أبو بكر الشاطري'),
    "Sa'ud ash-Shuraym": 'سعود الشريم',
    'Nasser Al Qatami': UiL10n.tStatic('ناصر القطامي'),
    'Ahmed ibn Ali al-Ajamy': UiL10n.tStatic('أحمد بن علي العجمي'),
    'Muhammad Ayyoub': UiL10n.tStatic('محمد أيوب'),
    'Muhammad Jibreel': UiL10n.tStatic('محمد جبريل'),
    'Mustafa Ismail': UiL10n.tStatic('مصطفى إسماعيل'),
    'Khalifa Al-Tunaiji': UiL10n.tStatic('خليفة الطنيجي'),
    'Fares Abbad': UiL10n.tStatic('فارس عباد'),
    'Salah Al Budair': UiL10n.tStatic('صلاح البدير'),
    'Abdullah Matroud': UiL10n.tStatic('عبد الله مطرود'),
    'Muhsin Al Qasim': UiL10n.tStatic('محسن القاسم'),
    'Ali Jaber': UiL10n.tStatic('علي جابر'),
    'Hani ar-Rifai': UiL10n.tStatic('هاني الرفاعي'),
    'Mohamed al-Tablawi': UiL10n.tStatic('محمد الطبلاوي'),
    'Mahmoud Ali Al-Banna': UiL10n.tStatic('محمود علي البنا'),
    'Ayman Sowaid': UiL10n.tStatic('أيمن سويد'),
    'Akram Al Alaqimy': UiL10n.tStatic('أكرم العلاقمي'),
    'Yaser Salamah': UiL10n.tStatic('ياسر سلامة'),
    'Sahl Yassin': UiL10n.tStatic('سهل ياسين'),
    'Aziz Alili': UiL10n.tStatic('عزيز عليلي'),
    'Abdullah Awad Al-Juhani': UiL10n.tStatic('عبد الله عواد الجهني'),
    'Khalid Abdullah al-Qahtani': UiL10n.tStatic('خالد عبد الله القحطاني'),
    'Ahmed Nuaina': UiL10n.tStatic('أحمد نعينع'),
    'Abdullah Basfar': UiL10n.tStatic('عبد الله بصفر'),
    'Salah Bukhatir': UiL10n.tStatic('صلاح بوخاطر'),
    'Ibrahim Akhdar': UiL10n.tStatic('إبراهيم الأخضر'),
    'Ali Al-Hudhaify': UiL10n.tStatic('علي الحذيفي'),
    'Muhammad AbdulKareem': UiL10n.tStatic('محمد عبد الكريم'),
    'Abdulrahman Al-Ossi': UiL10n.tStatic('عبد الرحمن العوسي'),
    'Ali Hajjaj Al-Suesy': UiL10n.tStatic('علي حجاج السيسي'),

    // قراء جدد
    'Karim Mansoori': UiL10n.tStatic('كريم منصوري'),
    "Nabil Rifa'i": 'نبيل رفاعي',
    'Shahriar Parhizgar': UiL10n.tStatic('شهريار پرهيزگار'),

    // قراء رواية ورش
    'Ibrahim Al-Dosary': UiL10n.tStatic('إبراهيم الدوسري'),
    'Yassin Al-Jazaery': UiL10n.tStatic('ياسين الجزائري'),
    'Qari Yacoub': UiL10n.tStatic('قاري يعقوب'),

    // قراء جدد — من QuranicAudio و EveryAyah
    'Abdul Bari Al-Thubaity': UiL10n.tStatic('عبد الباري الثبيتي'),
    'Bandar Baleela': UiL10n.tStatic('بندر بليلة'),
    'Khalid Al-Jalil': UiL10n.tStatic('خالد الجليل'),
    'Mohammad Ismaeel Al-Muqaddim': UiL10n.tStatic('محمد إسماعيل المقدم'),
    'Abdul Kareem Al-Hazmi': UiL10n.tStatic('عبد الكريم الحازمي'),
    'Wadee Hammadi Al-Yamani': UiL10n.tStatic('وديع حمادي اليماني'),
    "Abdul-Mun'im Abdul-Mubdi": UiL10n.tStatic("عبد المنعم عبد المبدئ"),
    'Al-Hussayni Al-Azazy': UiL10n.tStatic('الحسيني العزازي'),
  };

  /// الحصول على الاسم العربي للقارئ
  /// Get Arabic name for reciter
  static String getArabicName(String englishName, String locale) {
    // إذا كانت اللغة عربية، نرجع الاسم العربي
    if (locale.startsWith('ar')) {
      return _arabicNames[englishName] ?? englishName;
    }
    // وإلا نرجع الاسم الإنجليزي
    return englishName;
  }

  /// ترجمة نوع القراءة
  /// Translate recitation style
  static String getArabicStyle(String style, String locale) {
    if (!locale.startsWith('ar')) {
      return style;
    }

    final Map<String, String> styleTranslations = {
      'Murattal': UiL10n.tStatic('مرتل'),
      'Mujawwad': UiL10n.tStatic('مجود'),
      'Warsh': UiL10n.tStatic('رواية ورش'),
      'Muallim': UiL10n.tStatic('معلم'),
      'Teacher': UiL10n.tStatic('معلم'),
    };

    return styleTranslations[style] ?? style;
  }
}
