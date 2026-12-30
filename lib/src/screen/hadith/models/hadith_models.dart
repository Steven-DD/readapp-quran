class HadithCategory {
  final String id;
  final String title;
  final String titleAr;
  final int count;
  final int totalAvailable;
  final String file;
  final int sizeBytes;

  const HadithCategory({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.count,
    this.totalAvailable = 0,
    required this.file,
    this.sizeBytes = 0,
  });

  factory HadithCategory.fromJson(Map<String, dynamic> json) {
    return HadithCategory(
      id: json["id"]?.toString() ?? "",
      title: json["title"]?.toString() ?? "",
      titleAr: json["title_ar"]?.toString() ?? "",
      count: (json["count"] as num?)?.toInt() ?? 0,
      totalAvailable: (json["total_available"] as num?)?.toInt() ?? 0,
      file: json["file"]?.toString() ?? "",
      sizeBytes: (json["size_bytes"] as num?)?.toInt() ?? 0,
    );
  }
}

class HadithEntry {
  final String id;
  final String categoryId;
  final String title;
  final String hadeeth;
  final String hadeethAr;
  final String attribution;
  final String attributionAr;
  final String grade;
  final String gradeAr;
  final String explanation;
  final List<String> hints;

  const HadithEntry({
    required this.id,
    required this.categoryId,
    required this.title,
    required this.hadeeth,
    required this.hadeethAr,
    required this.attribution,
    this.attributionAr = "",
    required this.grade,
    this.gradeAr = "",
    this.explanation = "",
    this.hints = const <String>[],
  });

  factory HadithEntry.fromJson(Map<String, dynamic> json) {
    final rawHints = json["hints"];
    final hints = rawHints is List
        ? rawHints
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];
    return HadithEntry(
      id: json["id"]?.toString() ?? "",
      categoryId: json["category_id"]?.toString() ?? "",
      title: json["title"]?.toString().trim() ?? "",
      hadeeth: json["hadeeth"]?.toString().trim() ?? "",
      hadeethAr: json["hadeeth_ar"]?.toString().trim() ?? "",
      attribution: json["attribution"]?.toString().trim() ?? "",
      attributionAr: json["attribution_ar"]?.toString().trim() ?? "",
      grade: json["grade"]?.toString().trim() ?? "",
      gradeAr: json["grade_ar"]?.toString().trim() ?? "",
      explanation: json["explanation"]?.toString().trim() ?? "",
      hints: hints,
    );
  }
}
