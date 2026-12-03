import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';

/// The rule types of paperless-ngx 3.5.1 (src-ui/src/app/data/filter-rule-type.ts),
/// with the parameter that the web app sends for each.
const _single = {
  1: 'content__icontains',
  2: 'archive_serial_number',
  8: 'created__date__lt',
  9: 'created__date__gt',
  10: 'created__year',
  11: 'created__month',
  12: 'created__day',
  13: 'added__date__lt',
  14: 'added__date__gt',
  15: 'modified__date__lt',
  16: 'modified__date__gt',
  20: 'query',
  21: 'more_like_id',
  23: 'archive_serial_number__gt',
  24: 'archive_serial_number__lt',
  32: 'owner__id',
  36: 'custom_fields__icontains',
  42: 'custom_field_query',
  43: 'created__date__lte',
  44: 'created__date__gte',
  45: 'added__date__lte',
  46: 'added__date__gte',
  47: 'mime_type',
};

const _multi = {
  6: 'tags__id__all',
  17: 'tags__id__none',
  22: 'tags__id__in',
  26: 'correspondent__id__in',
  27: 'correspondent__id__none',
  28: 'document_type__id__in',
  29: 'document_type__id__none',
  30: 'storage_path__id__in',
  31: 'storage_path__id__none',
  33: 'owner__id__in',
  35: 'owner__id__none',
  37: 'shared_by__id',
  38: 'custom_fields__id__all',
  39: 'custom_fields__id__in',
  40: 'custom_fields__id__none',
};

const _boolean = {
  5: 'is_in_inbox',
  7: 'is_tagged',
  18: 'archive_serial_number__isnull',
  34: 'owner__isnull',
  41: 'has_custom_fields',
  50: 'has_duplicates',
};

/// Single, with another parameter for "has none" and "has any".
const _withNull = {
  3: ('correspondent__id', 'correspondent__isnull'),
  4: ('document_type__id', 'document_type__isnull'),
  25: ('storage_path__id', 'storage_path__isnull'),
};

/// Text searches, which the web app sends with the parameters of the new search.
const _search = {0: 'title_search', 48: 'title_search', 19: 'text', 49: 'text'};

Map<String, String> _of(List<FilterRule> rules) => filterParameters(rules);

void main() {
  test('every rule type of 3.5.1 is known', () {
    final all = {
      ..._single.keys,
      ..._multi.keys,
      ..._boolean.keys,
      ..._withNull.keys,
      ..._search.keys,
    };
    expect(all, hasLength(51));
    for (final type in all) {
      expect(() => _of([FilterRule(type, '1')]), returnsNormally);
    }
  });

  test('a single value is sent as it is', () {
    for (final MapEntry(key: type, value: name) in _single.entries) {
      expect(_of([FilterRule(type, '2026-01-15')]), {
        name: '2026-01-15',
      }, reason: '$type');
    }
  });

  test('values of the same type are joined with commas', () {
    for (final MapEntry(key: type, value: name) in _multi.entries) {
      expect(_of([FilterRule(type, '4'), FilterRule(type, '9')]), {
        name: '4,9',
      }, reason: '$type');
    }
  });

  test('a yes or no is sent as 1 or 0', () {
    for (final MapEntry(key: type, value: name) in _boolean.entries) {
      expect(_of([FilterRule(type, 'true')]), {name: '1'}, reason: '$type');
      expect(_of([FilterRule(type, '1')]), {name: '1'}, reason: '$type');
      expect(_of([FilterRule(type, 'false')]), {name: '0'}, reason: '$type');
      expect(_of([FilterRule(type, null)]), {name: '0'}, reason: '$type');
    }
  });

  test('null stands for "has none", and -1 for "has any"', () {
    for (final MapEntry(key: type, value: (name, isNull))
        in _withNull.entries) {
      expect(_of([FilterRule(type, '12')]), {name: '12'}, reason: '$type');
      expect(_of([FilterRule(type, null)]), {isNull: '1'}, reason: '$type');
      expect(_of([FilterRule(type, '-1')]), {isNull: '0'}, reason: '$type');
    }
  });

  test('text searches use the parameters of the new search', () {
    for (final MapEntry(key: type, value: name) in _search.entries) {
      expect(_of([FilterRule(type, 'bill')]), {name: 'bill'}, reason: '$type');
    }
  });

  test('rules of different types are combined', () {
    expect(
      _of(const [
        FilterRule(6, '4'),
        FilterRule(3, '12'),
        FilterRule(5, 'true'),
        FilterRule(44, '2026-01-01'),
        FilterRule(6, '5'),
      ]),
      {
        'tags__id__all': '4,5',
        'correspondent__id': '12',
        'is_in_inbox': '1',
        'created__date__gte': '2026-01-01',
      },
    );
  });

  test('a later single value replaces an earlier one, as in the web app', () {
    expect(_of(const [FilterRule(2, '1'), FilterRule(2, '2')]), {
      'archive_serial_number': '2',
    });
  });

  test('a value that is not there is not sent', () {
    expect(_of(const [FilterRule(1, null), FilterRule(6, null)]), isEmpty);
    expect(_of(const [FilterRule(6, '4'), FilterRule(6, null)]), {
      'tags__id__all': '4',
    });
  });

  test('no rules, no parameters', () {
    expect(_of(const []), isEmpty);
  });

  test('a rule type of a newer server is an error', () {
    expect(
      () => _of(const [FilterRule(6, '4'), FilterRule(51, 'x')]),
      throwsA(
        isA<UnknownFilterRuleException>().having((e) => e.type, 'type', 51),
      ),
    );
  });

  group('ordering', () {
    String? order(
      String? field, {
      bool reverse = false,
      Map<String, String>? p,
    }) => viewOrdering(field, reverse: reverse, parameters: p ?? const {});

    test('is the field, with a minus when reversed, and the ID after it', () {
      expect(order('created'), 'created,id');
      expect(order('created', reverse: true), '-created,-id');
      expect(order('correspondent__name'), 'correspondent__name,id');
    });

    test('is nothing without a field', () {
      expect(order(null), isNull);
      expect(order(''), isNull);
      expect(order(null, reverse: true), isNull);
    });

    test('has no ID after a custom field, which the server would refuse', () {
      expect(order('custom_field_5', reverse: true), '-custom_field_5');
    });

    test('has no ID after the ID or the search score', () {
      expect(order('id', reverse: true), '-id');
      expect(order('score'), 'score');
    });

    test('has no ID with a full text search, which reads one field', () {
      for (final name in ['text', 'title_search', 'query', 'more_like_id']) {
        expect(order('created', p: {name: 'x'}), 'created', reason: name);
      }
    });
  });
}
