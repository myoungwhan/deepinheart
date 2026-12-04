class DocumentCategory {
  final String apiName;
  final bool isRequired;

  const DocumentCategory({
    required this.apiName,
    this.isRequired = false,
  });
}

class DocumentCategories {
  DocumentCategories._();

  static const bankAccountApiName = 'Bank Account Copy';

  static const List<DocumentCategory> all = [
    DocumentCategory(apiName: 'Professional License'),
    DocumentCategory(apiName: 'Experience Letter'),
    DocumentCategory(apiName: 'Degree Certificate'),
    DocumentCategory(apiName: 'Training Certificate'),
    DocumentCategory(apiName: bankAccountApiName, isRequired: true),
    DocumentCategory(apiName: 'Other'),
  ];

  /// Maps legacy or alternate API names to one of the six fixed categories.
  static const Map<String, String> legacyAliases = {
    'Identity Document': 'Other',
    'Application Self Introduction': 'Other',
    'Background Check': 'Other',
    'Insurance Certificate': 'Other',
    'Certificates': 'Professional License',
    'Work Experience': 'Experience Letter',
    'Training Records': 'Training Certificate',
    'Copies of bank accounts': bankAccountApiName,
    'Other Documents': 'Other',
  };

  static String resolveCategory(String? name) {
    if (name == null || name.trim().isEmpty) return 'Other';
    final trimmed = name.trim();
    if (all.any((category) => category.apiName == trimmed)) {
      return trimmed;
    }
    return legacyAliases[trimmed] ?? 'Other';
  }

  static Map<String, List<Map<String, dynamic>>> groupByCategory(
    List<Map<String, dynamic>> documents,
  ) {
    final grouped = {
      for (final category in all) category.apiName: <Map<String, dynamic>>[],
    };

    for (final document in documents) {
      final rawName =
          (document['name'] ?? document['documentType'] ?? '').toString();
      final category = resolveCategory(rawName);
      grouped[category]!.add(document);
    }

    return grouped;
  }
}
