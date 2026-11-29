/// Kept with the data of a server that was filled completely.
class SeedRecord {
  const SeedRecord({required this.version, required this.secretKey});

  /// Returns null if [text] is not exactly a record.
  static SeedRecord? parse(String text) {
    final match = _format.firstMatch(text);
    if (match == null) return null;
    return SeedRecord(version: match[1]!, secretKey: match[2]!);
  }

  static final _format = RegExp(
    r'^satchel-seed 1\nversion ([0-9][0-9A-Za-z.-]*)\nkey ([0-9a-f]{64})\n$',
  );

  /// The paperless-ngx version that made the data.
  final String version;
  final String secretKey;

  String get text => 'satchel-seed 1\nversion $version\nkey $secretKey\n';

  @override
  String toString() => 'SeedRecord($version)';
}

/// What the Compose file pins.
class PinnedImages {
  const PinnedImages({required this.version, required this.broker});

  factory PinnedImages.parse(String compose) {
    final version = RegExp(
      r'image: \S+/paperless-ngx:([0-9]+\.[0-9]+\.[0-9]+)@sha256:',
    ).firstMatch(compose);
    final broker = RegExp(r'image: (\S+/valkey:\S+@sha256:[0-9a-f]{64})')
        .firstMatch(compose);
    if (version == null || broker == null) {
      throw const FormatException('compose.yaml does not pin both images');
    }
    return PinnedImages(version: version[1]!, broker: broker[1]!);
  }

  /// The version of paperless-ngx.
  final String version;

  /// The broker's image, which is small and has the usual commands.
  final String broker;
}
