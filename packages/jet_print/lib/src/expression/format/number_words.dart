/// Numbers written out in words, in English, German and Turkish, and as Roman
/// numerals. Pure text building: the functions that take report values are in
/// `functions/number_words_functions.dart`.
library;

import 'currency_names.dart';

/// The languages [numberInWords] and [moneyInWords] know.
const List<String> numberWordLanguages = <String>['en', 'de', 'tr'];

/// [value] in words in [language], one of [numberWordLanguages], for a
/// magnitude below 10^15: `forty-two`, `zweiundvierzig`, `kırk iki`.
String numberInWords(int value, String language) {
  final int n = value.abs();
  final String words = switch (language) {
    'de' => _german(n, 'eins'),
    'tr' => _turkish(n).join(' '),
    _ => _english(n),
  };
  return value < 0 ? '${_minus(language)} $words' : words;
}

/// An amount in words with the names of its [currency], a key of
/// [currencyNames].
///
/// [minor] counts the currency's last decimal: cents, or the thousandths of a
/// dinar. It is left out when it is zero, and so is a [major] of zero beside it:
/// `elli kuruş`, not `sıfır lira elli kuruş`. Where the subunit has no name that
/// fits the decimals, it is a fraction: `two Malagasy ariaries and 50/100`.
///
/// Turkish is written as one word, as on a cheque, so that nothing can be added
/// between the words.
String moneyInWords(int major, int minor, String currency, String language,
    {bool negative = false}) {
  final CurrencyNames names = currencyNames[currency]!;
  final CurrencyUnitNames? subunit = names.subunit;
  final List<String> parts = <String>[
    if (major > 0 || minor == 0 || subunit == null)
      _amount(major, names.unit, language),
    if (minor > 0)
      subunit == null
          ? '${'$minor'.padLeft(names.digits, '0')}/1${'0' * names.digits}'
          : _amount(minor, subunit, language),
  ];
  final String words = parts
      .join(switch (language) { 'de' => ' und ', 'tr' => '', _ => ' and ' });
  return negative ? '${_minus(language)} $words' : words;
}

/// [value], from 1 to 3999, as a Roman numeral.
String romanNumeral(int value) {
  const List<(int, String)> steps = <(int, String)>[
    (1000, 'M'), (900, 'CM'), (500, 'D'), (400, 'CD'), //
    (100, 'C'), (90, 'XC'), (50, 'L'), (40, 'XL'), //
    (10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I'),
  ];
  final StringBuffer out = StringBuffer();
  int rest = value;
  for (final (int step, String letters) in steps) {
    while (rest >= step) {
      out.write(letters);
      rest -= step;
    }
  }
  return out.toString();
}

String _amount(int n, CurrencyUnitNames unit, String language) {
  final (
    String enOne,
    String enMany,
    String deOne,
    String deMany,
    String deArticle,
    String tr
  ) = unit;
  return switch (language) {
    'de' => '${_german(n, deArticle)} ${n == 1 ? deOne : deMany}',
    'tr' => '${_turkish(n).join()}$tr',
    _ => '${_english(n)} ${n == 1 ? enOne : enMany}',
  };
}

String _minus(String language) => language == 'tr' ? 'eksi' : 'minus';

/// [n] in groups of three digits, the highest first, each with its power of a
/// thousand. Empty groups are left out.
List<(int, int)> _groups(int n) {
  final List<(int, int)> groups = <(int, int)>[];
  for (int rest = n, power = 0; rest > 0; rest ~/= 1000, power++) {
    if (rest % 1000 > 0) groups.insert(0, (rest % 1000, power));
  }
  return groups;
}

const List<String> _enOnes = <String>[
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
  'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', //
  'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const List<String> _enTens = <String>[
  '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', //
  'eighty', 'ninety',
];
const List<String> _enPowers = <String>[
  '', 'thousand', 'million', 'billion', 'trillion', //
];

String _english(int n) {
  if (n == 0) return _enOnes[0];
  String below100(int v) => v < 20
      ? _enOnes[v]
      : v % 10 == 0
          ? _enTens[v ~/ 10]
          : '${_enTens[v ~/ 10]}-${_enOnes[v % 10]}';
  return <String>[
    for (final (int group, int power) in _groups(n)) ...<String>[
      if (group >= 100) '${_enOnes[group ~/ 100]} hundred',
      if (group % 100 > 0) below100(group % 100),
      if (power > 0) _enPowers[power],
    ],
  ].join(' ');
}

const List<String> _deOnes = <String>[
  'null', 'ein', 'zwei', 'drei', 'vier', 'fünf', 'sechs', 'sieben', 'acht', //
  'neun', 'zehn', 'elf', 'zwölf', 'dreizehn', 'vierzehn', 'fünfzehn', //
  'sechzehn', 'siebzehn', 'achtzehn', 'neunzehn',
];
const List<String> _deTens = <String>[
  '', '', 'zwanzig', 'dreißig', 'vierzig', 'fünfzig', 'sechzig', 'siebzig', //
  'achtzig', 'neunzig',
];
const List<(String, String)> _dePowers = <(String, String)>[
  ('Million', 'Millionen'),
  ('Milliarde', 'Milliarden'),
  ('Billion', 'Billionen'),
];

/// [n] in German. [one] is the word a final 1 takes: `eins` alone, `ein` or
/// `eine` before a noun. What is below a million is one word.
String _german(int n, String one) {
  if (n == 0) return _deOnes[0];
  String below1000(int v, String one) {
    final int tail = v % 100;
    final String hundreds = v >= 100 ? '${_deOnes[v ~/ 100]}hundert' : '';
    if (tail == 0) return hundreds;
    if (tail == 1) return '$hundreds$one';
    if (tail < 20) return '$hundreds${_deOnes[tail]}';
    final String ones = tail % 10 == 0 ? '' : '${_deOnes[tail % 10]}und';
    return '$hundreds$ones${_deTens[tail ~/ 10]}';
  }

  final List<String> words = <String>[];
  String small = '';
  for (final (int group, int power) in _groups(n)) {
    if (power >= 2) {
      final (String single, String plural) = _dePowers[power - 2];
      words.add('${below1000(group, 'eine')} ${group == 1 ? single : plural}');
    } else if (power == 1) {
      small = '${below1000(group, 'ein')}tausend';
    } else {
      small += below1000(group, one);
    }
  }
  return <String>[...words, if (small.isNotEmpty) small].join(' ');
}

const List<String> _trOnes = <String>[
  '', 'bir', 'iki', 'üç', 'dört', 'beş', 'altı', 'yedi', 'sekiz', 'dokuz', //
];
const List<String> _trTens = <String>[
  '', 'on', 'yirmi', 'otuz', 'kırk', 'elli', 'altmış', 'yetmiş', 'seksen', //
  'doksan',
];
const List<String> _trPowers = <String>[
  '', 'bin', 'milyon', 'milyar', 'trilyon', //
];

/// The words of [n] in Turkish. One hundred is `yüz` and one thousand `bin`,
/// without a `bir`; one million is `bir milyon`.
List<String> _turkish(int n) => n == 0
    ? const <String>['sıfır']
    : <String>[
        for (final (int group, int power) in _groups(n)) ...<String>[
          if (group >= 200) _trOnes[group ~/ 100],
          if (group >= 100) 'yüz',
          if (group % 100 >= 10) _trTens[group % 100 ~/ 10],
          if (group % 10 > 0 && !(power == 1 && group == 1))
            _trOnes[group % 10],
          if (power > 0) _trPowers[power],
        ],
      ];
