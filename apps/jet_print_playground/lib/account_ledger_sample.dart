/// The playground's Turkish subsidiary ledger (*muavin defter*): every account
/// with its movements, three levels of totals **above** what they total, and
/// totals carried from page to page (*nakli yekûn*) — authored entirely through
/// the library's public API (`package:jet_print/jet_print.dart`), the way an
/// external consumer would.
///
/// * One data row is one account. The main account and the account itself are
///   groups of the report, and their headers show their totals, which the report
///   reads from the movements below.
/// * The months are groups of the nested `hareketler` list.
/// * The column header repeats the captions, with the total brought forward; the
///   page footer carries it on. Debit and credit of the whole ledger are equal.
///
/// Field/label names are illustrative sample data and intentionally not
/// localized; only the designer's own chrome is.
library;

import 'package:jet_print/jet_print.dart';

/// The ledger's data structure. Accounts must arrive ordered by `anaHesap`, and
/// movements by date, since a group prints once per run of equal keys. `borc` or
/// `alacak` is null where a movement has none, and `bakiye` is the account's
/// balance after the movement.
const JetDataSchema accountLedgerSchema = JetDataSchema(
  name: 'Hesaplar',
  fields: <FieldDef>[
    FieldDef('anaHesap', type: JetFieldType.string),
    FieldDef('anaHesapAdi', type: JetFieldType.string),
    FieldDef('hesap', type: JetFieldType.string),
    FieldDef('hesapAdi', type: JetFieldType.string),
    FieldDef(
      'hareketler',
      type: JetFieldType.collection,
      fields: <FieldDef>[
        FieldDef('tarih', type: JetFieldType.dateTime),
        FieldDef('fisNo', type: JetFieldType.string),
        FieldDef('aciklama', type: JetFieldType.string),
        FieldDef('borc', type: JetFieldType.double),
        FieldDef('alacak', type: JetFieldType.double),
        FieldDef('bakiye', type: JetFieldType.double),
      ],
    ),
  ],
);

const JetColor _ink = JetColor(0xFF1F3A4D);
const JetColor _grey = JetColor(0xFF6B7680);
const JetColor _mainFill = JetColor(0xFFDCE6ED);
const JetColor _accountFill = JetColor(0xFFF1F5F8);

const String _money = '#,##0.00';

/// A credit balance stands in parentheses.
const String _balance = '#,##0.00;(#,##0.00)';

/// The width between the margins of a landscape A4 sheet.
const double _width = 785;

/// The three columns of amounts: left edge and width.
const (double, double) _debitColumn = (385, 115);
const (double, double) _creditColumn = (505, 115);
const (double, double) _balanceColumn = (625, 156);

const BoolProperty _notFirstPage =
    BoolProperty(expression: r'$V{PAGE_NUMBER} != "1"');
const BoolProperty _notLastPage =
    BoolProperty(expression: r'$V{PAGE_NUMBER} != $V{PAGE_COUNT}');

/// An amount in one of the three columns. [name] is what the Outline calls it.
TextElement _amount(
  String id,
  String name,
  (double, double) column,
  double y,
  String expression, {
  String format = _money,
  JetTextStyle style = const JetTextStyle(fontSize: 9),
  BoolProperty visible = const BoolProperty(),
}) =>
    TextElement(
      id: id,
      name: name,
      bounds: JetRect(x: column.$1, y: y, width: column.$2, height: 13),
      style: style.copyWith(align: JetTextAlign.right),
      expression: expression,
      format: format,
      visible: visible,
    );

/// Debit, credit and balance of whatever the band totals.
List<TextElement> _totals(String id, double y, JetTextStyle style) =>
    <TextElement>[
      _amount('${id}Borc', 'Borç toplamı', _debitColumn, y, r'SUM($F{borc})',
          style: style),
      _amount(
          '${id}Alacak', 'Alacak toplamı', _creditColumn, y, r'SUM($F{alacak})',
          style: style),
      _amount('${id}Bakiye', 'Bakiye', _balanceColumn, y,
          r'SUM($F{borc}) - SUM($F{alacak})',
          format: _balance, style: style),
    ];

TextElement _caption(String id, (double, double) column, String text,
        [JetTextAlign align = JetTextAlign.left]) =>
    TextElement(
      id: id,
      bounds: JetRect(x: column.$1, y: 3, width: column.$2, height: 13),
      text: text,
      style: JetTextStyle(
          fontSize: 9, weight: JetFontWeight.bold, color: _ink, align: align),
    );

ShapeElement _bar(String id, double y, double height, JetColor fill) =>
    ShapeElement(
      id: id,
      bounds: JetRect(x: 0, y: y, width: _width, height: height),
      kind: ShapeKind.rectangle,
      style: JetBoxStyle(fill: fill),
    );

const JetTextStyle _bold =
    JetTextStyle(fontSize: 9, weight: JetFontWeight.bold, color: _ink);
const JetTextStyle _month =
    JetTextStyle(fontSize: 9, italic: true, color: _grey);

/// The ledger authored in the reified band model.
ReportDefinition accountLedgerDefinition() => ReportDefinition(
      name: 'Muavin Defter',
      page: const PageFormat(
        width: 841.89,
        height: 595.28,
        margins: JetEdgeInsets.all(28.35),
      ),
      parameters: const <ReportParameter>[
        ReportParameter(name: 'donem', type: JetFieldType.string),
      ],
      furniture: PageFurniture(
        columnHeader: Band(
          id: 'columnHeader',
          type: BandType.columnHeader,
          height: 40,
          elements: <ReportElement>[
            _caption('hTarih', const (18, 62), 'Tarih'),
            _caption('hFisNo', const (84, 56), 'Fiş no'),
            _caption('hAciklama', const (144, 236), 'Açıklama'),
            _caption('hBorc', _debitColumn, 'Borç', JetTextAlign.right),
            _caption('hAlacak', _creditColumn, 'Alacak', JetTextAlign.right),
            _caption('hBakiye', _balanceColumn, 'Bakiye', JetTextAlign.right),
            _bar('hRule', 19, 1, _ink),
            const TextElement(
              id: 'broughtLabel',
              bounds: JetRect(x: 144, y: 23, width: 236, height: 13),
              text: 'Önceki sayfadan devreden',
              style: _bold,
              visible: _notFirstPage,
            ),
            _amount('broughtBorc', 'Devreden borç', _debitColumn, 23,
                r'BROUGHT(SUM($F{borc}))',
                style: _bold, visible: _notFirstPage),
            _amount('broughtAlacak', 'Devreden alacak', _creditColumn, 23,
                r'BROUGHT(SUM($F{alacak}))',
                style: _bold, visible: _notFirstPage),
          ],
        ),
        pageFooter: Band(
          id: 'pageFooter',
          type: BandType.pageFooter,
          height: 36,
          elements: <ReportElement>[
            _bar('footerRule', 2, 1, _ink),
            const TextElement(
              id: 'carriedLabel',
              bounds: JetRect(x: 144, y: 6, width: 236, height: 13),
              text: 'Nakli yekûn',
              style: _bold,
              visible: _notLastPage,
            ),
            _amount('carriedBorc', 'Nakledilen borç', _debitColumn, 6,
                r'CARRIED(SUM($F{borc}))',
                style: _bold, visible: _notLastPage),
            _amount('carriedAlacak', 'Nakledilen alacak', _creditColumn, 6,
                r'CARRIED(SUM($F{alacak}))',
                style: _bold, visible: _notLastPage),
            const TextElement(
              id: 'pageNumber',
              name: 'Sayfa no',
              bounds: JetRect(x: 485, y: 22, width: 300, height: 12),
              style: JetTextStyle(
                  fontSize: 8, color: _grey, align: JetTextAlign.right),
              expression:
                  r'"Sayfa " + $V{PAGE_NUMBER} + " / " + $V{PAGE_COUNT}',
            ),
          ],
        ),
      ),
      body: ReportBody(
        title: const Band(
          id: 'title',
          type: BandType.title,
          height: 40,
          elements: <ReportElement>[
            TextElement(
              id: 'heading',
              bounds: JetRect(x: 0, y: 2, width: 400, height: 24),
              text: 'MUAVİN DEFTER',
              style: JetTextStyle(
                  fontSize: 17, weight: JetFontWeight.bold, color: _ink),
            ),
            TextElement(
              id: 'period',
              name: 'Dönem',
              bounds: JetRect(x: 485, y: 9, width: 300, height: 14),
              style: JetTextStyle(
                  fontSize: 10, color: _grey, align: JetTextAlign.right),
              expression: r'"Dönem: " + $P{donem}',
            ),
          ],
        ),
        root: DetailScope(
          id: 'root',
          groups: <GroupLevel>[
            GroupLevel(
              id: 'anaHesap',
              name: 'Ana hesap',
              key: r'$F{anaHesap}',
              reprintHeaderOnEachPage: true,
              header: Band(
                id: 'mainAccount',
                type: BandType.groupHeader,
                height: 24,
                elements: <ReportElement>[
                  _bar('mainFill', 4, 18, _mainFill),
                  const TextElement(
                    id: 'mainName',
                    name: 'Ana hesap',
                    bounds: JetRect(x: 4, y: 7, width: 376, height: 13),
                    style: _bold,
                    expression: r'$F{anaHesap} + "  " + $F{anaHesapAdi}',
                  ),
                  ..._totals('main', 7, _bold),
                ],
              ),
            ),
            GroupLevel(
              id: 'hesap',
              name: 'Hesap',
              key: r'$F{hesap}',
              reprintHeaderOnEachPage: true,
              header: Band(
                id: 'account',
                type: BandType.groupHeader,
                height: 20,
                elements: <ReportElement>[
                  _bar('accountFill', 1, 17, _accountFill),
                  const TextElement(
                    id: 'accountName',
                    name: 'Hesap',
                    bounds: JetRect(x: 11, y: 3, width: 369, height: 13),
                    style: JetTextStyle(fontSize: 9),
                    expression: r'$F{hesap} + "  " + $F{hesapAdi}',
                  ),
                  ..._totals('account', 3, const JetTextStyle(fontSize: 9)),
                ],
              ),
            ),
          ],
          children: <ScopeNode>[
            NestedScope(DetailScope(
              id: 'hareketler',
              collectionField: 'hareketler',
              groups: <GroupLevel>[
                GroupLevel(
                  id: 'ay',
                  name: 'Ay',
                  key: r'FORMAT($F{tarih}, "yyyy-MM")',
                  // A short month moves to the next page whole.
                  keepTogether: true,
                  header: Band(
                    id: 'month',
                    type: BandType.groupHeader,
                    height: 16,
                    elements: <ReportElement>[
                      const TextElement(
                        id: 'monthName',
                        name: 'Ay',
                        bounds: JetRect(x: 18, y: 2, width: 200, height: 13),
                        style: _month,
                        expression: r'$F{tarih}',
                        format: 'MMMM yyyy',
                      ),
                      _amount('monthBorc', 'Ayın borcu', _debitColumn, 2,
                          r'SUM($F{borc})',
                          style: _month),
                      _amount('monthAlacak', 'Ayın alacağı', _creditColumn, 2,
                          r'SUM($F{alacak})',
                          style: _month),
                    ],
                  ),
                ),
              ],
              children: <ScopeNode>[
                BandNode(Band(
                  id: 'movement',
                  type: BandType.detail,
                  height: 15,
                  elements: <ReportElement>[
                    const TextElement(
                      id: 'tarih',
                      name: 'Tarih',
                      bounds: JetRect(x: 18, y: 1, width: 62, height: 13),
                      style: JetTextStyle(fontSize: 9),
                      expression: r'$F{tarih}',
                      format: 'dd.MM.yyyy',
                    ),
                    const TextElement(
                      id: 'fisNo',
                      name: 'Fiş no',
                      bounds: JetRect(x: 84, y: 1, width: 56, height: 13),
                      style: JetTextStyle(fontSize: 9),
                      expression: r'$F{fisNo}',
                    ),
                    const TextElement(
                      id: 'aciklama',
                      name: 'Açıklama',
                      bounds: JetRect(x: 144, y: 1, width: 236, height: 13),
                      style: JetTextStyle(fontSize: 9),
                      expression: r'$F{aciklama}',
                    ),
                    _amount('borc', 'Borç', _debitColumn, 1, r'$F{borc}'),
                    _amount(
                        'alacak', 'Alacak', _creditColumn, 1, r'$F{alacak}'),
                    _amount(
                        'bakiye', 'Bakiye', _balanceColumn, 1, r'$F{bakiye}',
                        format: _balance),
                  ],
                )),
              ],
            )),
          ],
        ),
        summary: Band(
          id: 'summary',
          type: BandType.summary,
          height: 30,
          elements: <ReportElement>[
            _bar('summaryRule', 6, 1, _ink),
            const TextElement(
              id: 'grandLabel',
              bounds: JetRect(x: 144, y: 11, width: 236, height: 13),
              text: 'GENEL TOPLAM',
              style: _bold,
            ),
            ..._totals('grand', 11, _bold),
          ],
        ),
      ),
    );
