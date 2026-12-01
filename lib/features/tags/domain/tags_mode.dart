/// How the page shows tags.
enum TagsMode {
  list('list'),
  cloud('cloud');

  const TagsMode(this.saved);

  /// How it is stored.
  final String saved;

  TagsMode get other => this == list ? cloud : list;

  /// What was stored. The list if that is nothing or of a newer app.
  static TagsMode parse(String? saved) => saved == cloud.saved ? cloud : list;
}
