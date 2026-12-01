/// The letters that become each other letter, in lower case. Made from the
/// decompositions of Unicode for Latin, Greek and Cyrillic, with some letters
/// that have none.
const _letters = {
  'a': 'àáâãäåāăąǎǟǡǻȁȃȧḁạảấầẩẫậắằẳẵặ',
  'ae': 'æǣǽ',
  'b': 'ḃḅḇ',
  'c': 'çćĉċčḉ',
  'd': 'ďḋḍḏḑḓđð',
  'e': 'èéêëēĕėęěȅȇȩḕḗḙḛḝẹẻẽếềểễệ',
  'f': 'ḟ',
  'g': 'ĝğġģǧǵḡ',
  'h': 'ĥȟḣḥḧḩḫẖħ',
  'i': 'ìíîïĩīĭįǐȉȋḭḯỉịı',
  'ij': 'ĳ',
  'j': 'ĵǰ',
  'k': 'ķǩḱḳḵ',
  'l': 'ĺļľḷḹḻḽłŀ',
  'm': 'ḿṁṃ',
  'n': 'ñńņňǹṅṇṉṋ',
  'o': 'òóôõöōŏőơǒǫǭȍȏȫȭȯȱṍṏṑṓọỏốồổỗộớờởỡợøǿ',
  'oe': 'œ',
  'p': 'ṕṗ',
  'r': 'ŕŗřȑȓṙṛṝṟ',
  's': 'śŝşšșṡṣṥṧṩ',
  'ss': 'ß',
  't': 'ţťțṫṭṯṱẗŧ',
  'th': 'þ',
  'u': 'ùúûüũūŭůűųưǔǖǘǚǜȕȗṳṵṷṹṻụủứừửữự',
  'v': 'ṽṿ',
  'w': 'ŵẁẃẅẇẉẘ',
  'x': 'ẋẍ',
  'y': 'ýÿŷȳẏẙỳỵỷỹ',
  'z': 'źżžẑẓẕ',
  'ſ': 'ẛ',
  'ʒ': 'ǯ',
  'α': 'άἀἁἂἃἄἅἆἇὰάᾀᾁᾂᾃᾄᾅᾆᾇᾰᾱᾲᾳᾴᾶᾷ',
  'ε': 'έἐἑἒἓἔἕὲέ',
  'η': 'ήἠἡἢἣἤἥἦἧὴήᾐᾑᾒᾓᾔᾕᾖᾗῂῃῄῆῇ',
  'ι': 'ΐίϊἰἱἲἳἴἵἶἷὶίιῐῑῒΐῖῗ',
  'ο': 'όὀὁὂὃὄὅὸό',
  'ρ': 'ῤῥ',
  'σ': 'ς',
  'υ': 'ΰϋύὐὑὒὓὔὕὖὗὺύῠῡῢΰῦῧ',
  'ω': 'ώὠὡὢὣὤὥὦὧὼώᾠᾡᾢᾣᾤᾥᾦᾧῲῳῴῶῷ',
  'а': 'ӑӓ',
  'г': 'ѓ',
  'е': 'ѐёӗ',
  'ж': 'ӂӝ',
  'з': 'ӟ',
  'и': 'йѝӣӥ',
  'к': 'ќ',
  'о': 'ӧ',
  'у': 'ўӯӱӳ',
  'ч': 'ӵ',
  'ы': 'ӹ',
  'э': 'ӭ',
  'і': 'ї',
  'ѵ': 'ѷ',
  'ә': 'ӛ',
  'ө': 'ӫ',
};

final _folded = {
  for (final MapEntry(key: folded, value: letters) in _letters.entries)
    for (final rune in letters.runes) rune: folded,
};

/// [text] in lower case and without diacritics, to search and sort by.
String fold(String text) {
  final result = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    // Combining marks.
    if (rune >= 0x300 && rune <= 0x36F) continue;
    if (_folded[rune] case final folded?) {
      result.write(folded);
    } else {
      result.writeCharCode(rune);
    }
  }
  return result.toString();
}
