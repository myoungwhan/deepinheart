/// Plain text for banner copy that may contain HTML from the admin panel.
String stripHtmlTags(String? input) {
  if (input == null || input.isEmpty) return '';
  return input
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
