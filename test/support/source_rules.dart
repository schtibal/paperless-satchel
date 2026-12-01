import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;

import 'violation.dart';

const _ownPackage = 'package:paperless_satchel/';

/// Dart cannot intercept these, so the network guard cannot block them.
const _rawSockets = {
  'RawSocket',
  'SecureSocket',
  'RawSecureSocket',
  'RawDatagramSocket',
  'RawServerSocket',
  'SecureServerSocket',
  'RawSecureServerSocket',
};

/// These can turn off the verification of certificates.
const _tlsBypasses = {'badCertificateCallback', 'HttpOverrides'};

/// These write files as they are. Content goes through encrypted_file.dart.
const _plainWrites = {
  'writeAsBytes',
  'writeAsBytesSync',
  'writeAsString',
  'writeAsStringSync',
  'openWrite',
  'writeFrom',
  'writeFromSync',
  'writeString',
  'writeStringSync',
};

final _impurePackage = RegExp(
  r'^(http|material_ui|cupertino_ui|(flutter|drift|sqlite3|sqlcipher)(_.*)?)$',
);

/// The PDF package and its parts, and the only file that uses them.
final _pdfPackage = RegExp(r'^package:(pdfrx|pdfium)[a-z_]*/');
const _pdfWidget = 'lib/features/documents/presentation/pdf_view.dart';

/// The package that asks for a face or fingerprint, and the only file that uses it.
final _authPackage = RegExp(r'^package:local_auth[a-z_]*/');
const _authFile = 'lib/core/lock/device_auth.dart';

/// Checks the layer rules in one file. [path] starts with lib/ and uses
/// forward slashes.
List<Violation> checkSource(String path, String source) {
  final parsed = parseString(content: source, throwIfDiagnostics: false);
  final violations = <Violation>[];

  void report(AstNode node, String rule, String detail) {
    violations.add(
      Violation.at(
        node,
        parsed: parsed,
        path: path,
        rule: rule,
        detail: detail,
      ),
    );
  }

  final from = _Location(path);
  final directives = parsed.unit.directives.whereType<UriBasedDirective>();
  for (final directive in directives) {
    for (final uri in _uris(directive)) {
      for (final rule in _brokenRules(from, uri)) {
        report(directive, rule, uri);
      }
    }
  }

  final mayDeclareDto = from.layer == 'data' && path.endsWith('_dto.dart');
  parsed.unit.accept(
    _NameVisitor(
      onClass: (node, name) {
        if (name.endsWith('Dto') && !mayDeclareDto) {
          report(node, 'dto-location', name);
        }
      },
      onName: (node, name) {
        if (_rawSockets.contains(name)) report(node, 'no-raw-sockets', name);
        if (_tlsBypasses.contains(name)) report(node, 'no-tls-bypass', name);
        if (_plainWrites.contains(name)) report(node, 'no-plain-files', name);
      },
    ),
  );
  return violations;
}

/// The URI of a directive, including those of conditional imports.
Iterable<String> _uris(UriBasedDirective directive) sync* {
  if (directive.uri.stringValue case final uri?) yield uri;
  if (directive is NamespaceDirective) {
    for (final configuration in directive.configurations) {
      if (configuration.uri.stringValue case final uri?) yield uri;
    }
  }
}

Iterable<String> _brokenRules(_Location from, String uri) sync* {
  final target = _resolve(from.path, uri);
  if (target == null) {
    if (_pdfPackage.hasMatch(uri) && from.path != _pdfWidget) {
      yield 'one-pdf-widget';
    }
    if (_authPackage.hasMatch(uri) && from.path != _authFile) {
      yield 'one-device-auth';
    }
    if (from.layer == 'domain' && _isImpure(uri)) yield 'pure-domain';
    return;
  }

  final to = _Location(target);
  if (from.layer == 'domain' &&
      (to.layer == 'data' || to.layer == 'presentation')) {
    yield 'pure-domain';
  }
  if (from.layer == 'presentation' && target.endsWith('_dto.dart')) {
    yield 'no-dto-in-presentation';
  }
  if (from.feature != null &&
      to.layer == 'data' &&
      to.feature != from.feature) {
    yield 'no-foreign-data';
  }
}

bool _isImpure(String uri) {
  if (uri == 'dart:ui' || uri == 'dart:io') return true;
  if (!uri.startsWith('package:')) return false;
  final package = uri.substring('package:'.length).split('/').first;
  return _impurePackage.hasMatch(package);
}

/// The lib/ path that [uri] refers to, or null when it is in another package.
String? _resolve(String from, String uri) {
  if (uri.startsWith(_ownPackage)) {
    return 'lib/${uri.substring(_ownPackage.length)}';
  }
  if (uri.contains(':')) return null;
  return p.posix.normalize(p.posix.join(p.posix.dirname(from), uri));
}

/// Where a file sits in lib/features/(feature)/(layer)/.
class _Location {
  _Location(this.path) : _parts = p.posix.split(path);

  final String path;
  final List<String> _parts;

  bool get _inFeature => _parts.length > 3 && _parts[1] == 'features';
  String? get feature => _inFeature ? _parts[2] : null;
  String? get layer => _inFeature ? _parts[3] : null;
}

class _NameVisitor extends RecursiveAstVisitor<void> {
  _NameVisitor({required this.onClass, required this.onName});

  final void Function(AstNode node, String name) onClass;
  final void Function(AstNode node, String name) onName;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    onClass(node, node.namePart.typeName.lexeme);
    super.visitClassDeclaration(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    onName(node, node.name);
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitNamedType(NamedType node) {
    onName(node, node.name.lexeme);
    super.visitNamedType(node);
  }
}
