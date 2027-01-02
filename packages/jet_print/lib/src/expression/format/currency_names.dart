// Names of the currencies of ISO 4217 and of their subunits.
//
// The names of the units come from the Unicode CLDR, version 49, with a few
// plurals and disambiguations edited; its notice follows. CLDR names no
// subunits: those are written by hand.
//
// UNICODE LICENSE V3
//
// COPYRIGHT AND PERMISSION NOTICE
//
// Copyright © 2001–2026 Unicode, Inc.
//
// NOTICE TO USER: Carefully read the following legal agreement. BY
// DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
// SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
// TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
// DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.
//
// Permission is hereby granted, free of charge, to any person obtaining a
// copy of data files and any associated documentation (the "Data Files") or
// software and any associated documentation (the "Software") to deal in the
// Data Files or Software without restriction, including without limitation
// the rights to use, copy, modify, merge, publish, distribute, and/or sell
// copies of the Data Files or Software, and to permit persons to whom the
// Data Files or Software are furnished to do so, provided that either (a)
// this copyright and permission notice appear with all copies of the Data
// Files or Software, or (b) this copyright and permission notice appear in
// associated Documentation.
//
// THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
// KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
// MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
// THIRD PARTY RIGHTS.
//
// IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
// BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
// OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
// WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
// ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
// FILES OR SOFTWARE.
//
// Except as contained in this notice, the name of a copyright holder shall
// not be used in advertising or otherwise to promote the sale, use or other
// dealings in these Data Files or Software without prior written
// authorization of the copyright holder.
//
// SPDX-License-Identifier: Unicode-3.0
/// The names `MONEYWORDS` prints, in English, German and Turkish.
library;

/// The names of a unit: English after one and after another number, German after
/// one and after another number with the word for "one" before it, and Turkish,
/// written as one word.
typedef CurrencyUnitNames = (
  String enOne,
  String enMany,
  String deOne,
  String deMany,
  String deArticle,
  String tr,
);

/// A currency: how many decimals ISO 4217 gives it and what it is called.
///
/// [subunit] is null for a currency without decimals, and for the ouguiya and
/// the ariary, whose subunit is a fifth and not a hundredth.
typedef CurrencyNames = ({
  int digits,
  CurrencyUnitNames unit,
  CurrencyUnitNames? subunit,
});

/// Every currency in circulation by its ISO 4217 code, and a few that were
/// replaced lately, which older documents still carry. Left out are the codes
/// that are no money one pays with: metals, units of account, funds, tests.
const Map<String, CurrencyNames> currencyNames = <String, CurrencyNames>{
  'AED': (
    digits: 2,
    unit: (
      'UAE dirham',
      'UAE dirhams',
      'VAE-Dirham',
      'VAE-Dirham',
      'ein',
      'birleşikarapemirlikleridirhemi'
    ),
    subunit: _fils
  ),
  'AFN': (
    digits: 2,
    unit: (
      'Afghan Afghani',
      'Afghan Afghanis',
      'Afghanischer Afghani',
      'Afghanische Afghani',
      'ein',
      'afganistanafganisi'
    ),
    subunit: _pul
  ),
  'ALL': (
    digits: 2,
    unit: (
      'Albanian lek',
      'Albanian lekë',
      'Albanischer Lek',
      'Albanische Lek',
      'ein',
      'arnavutlukleki'
    ),
    subunit: _qindarka
  ),
  'AMD': (
    digits: 2,
    unit: (
      'Armenian dram',
      'Armenian drams',
      'Armenischer Dram',
      'Armenische Dram',
      'ein',
      'ermenistandramı'
    ),
    subunit: _luma
  ),
  'ANG': (
    digits: 2,
    unit: (
      'Netherlands Antillean guilder',
      'Netherlands Antillean guilders',
      'Antillen-Gulden',
      'Antillen-Gulden',
      'ein',
      'hollandaantilleriguldeni'
    ),
    subunit: _cent
  ),
  'AOA': (
    digits: 2,
    unit: (
      'Angolan kwanza',
      'Angolan kwanzas',
      'Angolanischer Kwanza',
      'Angolanische Kwanza',
      'ein',
      'angolakvanzası'
    ),
    subunit: _centimoPt
  ),
  'ARS': (
    digits: 2,
    unit: (
      'Argentine peso',
      'Argentine pesos',
      'Argentinischer Peso',
      'Argentinische Pesos',
      'ein',
      'arjantinpesosu'
    ),
    subunit: _centavo
  ),
  'AUD': (
    digits: 2,
    unit: (
      'Australian dollar',
      'Australian dollars',
      'Australischer Dollar',
      'Australische Dollar',
      'ein',
      'avustralyadoları'
    ),
    subunit: _cent
  ),
  'AWG': (
    digits: 2,
    unit: (
      'Aruban florin',
      'Aruban florin',
      'Aruba-Florin',
      'Aruba-Florin',
      'ein',
      'arubaflorini'
    ),
    subunit: _cent
  ),
  'AZN': (
    digits: 2,
    unit: (
      'Azerbaijani manat',
      'Azerbaijani manats',
      'Aserbaidschan-Manat',
      'Aserbaidschan-Manat',
      'ein',
      'azerbaycanmanatı'
    ),
    subunit: _qapik
  ),
  'BAM': (
    digits: 2,
    unit: (
      'Bosnia-Herzegovina convertible mark',
      'Bosnia-Herzegovina convertible marks',
      'Konvertible Mark',
      'Konvertible Mark',
      'eine',
      'konvertiblbosnahersekmarkı'
    ),
    subunit: _fening
  ),
  'BBD': (
    digits: 2,
    unit: (
      'Barbadian dollar',
      'Barbadian dollars',
      'Barbados-Dollar',
      'Barbados-Dollar',
      'ein',
      'barbadosdoları'
    ),
    subunit: _cent
  ),
  'BDT': (
    digits: 2,
    unit: (
      'Bangladeshi taka',
      'Bangladeshi takas',
      'Bangladesch-Taka',
      'Bangladesch-Taka',
      'ein',
      'bangladeştakası'
    ),
    subunit: _poisha
  ),
  'BGN': (
    digits: 2,
    unit: (
      'Bulgarian lev',
      'Bulgarian leva',
      'Bulgarischer Lew',
      'Bulgarische Lew',
      'ein',
      'bulgarlevası'
    ),
    subunit: _stotinka
  ),
  'BHD': (
    digits: 3,
    unit: (
      'Bahraini dinar',
      'Bahraini dinars',
      'Bahrain-Dinar',
      'Bahrain-Dinar',
      'ein',
      'bahreyndinarı'
    ),
    subunit: _fils
  ),
  'BIF': (
    digits: 0,
    unit: (
      'Burundian franc',
      'Burundian francs',
      'Burundi-Franc',
      'Burundi-Francs',
      'ein',
      'burundifrangı'
    ),
    subunit: null
  ),
  'BMD': (
    digits: 2,
    unit: (
      'Bermudan dollar',
      'Bermudan dollars',
      'Bermuda-Dollar',
      'Bermuda-Dollar',
      'ein',
      'bermudadoları'
    ),
    subunit: _cent
  ),
  'BND': (
    digits: 2,
    unit: (
      'Brunei dollar',
      'Brunei dollars',
      'Brunei-Dollar',
      'Brunei-Dollar',
      'ein',
      'bruneidoları'
    ),
    subunit: _cent
  ),
  'BOB': (
    digits: 2,
    unit: (
      'Bolivian boliviano',
      'Bolivian bolivianos',
      'Bolivianischer Boliviano',
      'Bolivianische Bolivianos',
      'ein',
      'bolivyabolivyanosu'
    ),
    subunit: _centavo
  ),
  'BRL': (
    digits: 2,
    unit: (
      'Brazilian real',
      'Brazilian reals',
      'Brasilianischer Real',
      'Brasilianische Real',
      'ein',
      'brezilyareali'
    ),
    subunit: _centavo
  ),
  'BSD': (
    digits: 2,
    unit: (
      'Bahamian dollar',
      'Bahamian dollars',
      'Bahamas-Dollar',
      'Bahamas-Dollar',
      'ein',
      'bahamadoları'
    ),
    subunit: _cent
  ),
  'BTN': (
    digits: 2,
    unit: (
      'Bhutanese ngultrum',
      'Bhutanese ngultrums',
      'Bhutan-Ngultrum',
      'Bhutan-Ngultrum',
      'ein',
      'butanngultrumu'
    ),
    subunit: _chhertum
  ),
  'BWP': (
    digits: 2,
    unit: (
      'Botswanan pula',
      'Botswanan pulas',
      'Botswanischer Pula',
      'Botswanische Pula',
      'ein',
      'botsvanapulası'
    ),
    subunit: _thebe
  ),
  'BYN': (
    digits: 2,
    unit: (
      'Belarusian ruble',
      'Belarusian rubles',
      'Weißrussischer Rubel',
      'Weißrussische Rubel',
      'ein',
      'belarusrublesi'
    ),
    subunit: _kopeck
  ),
  'BZD': (
    digits: 2,
    unit: (
      'Belize dollar',
      'Belize dollars',
      'Belize-Dollar',
      'Belize-Dollar',
      'ein',
      'belizedoları'
    ),
    subunit: _cent
  ),
  'CAD': (
    digits: 2,
    unit: (
      'Canadian dollar',
      'Canadian dollars',
      'Kanadischer Dollar',
      'Kanadische Dollar',
      'ein',
      'kanadadoları'
    ),
    subunit: _cent
  ),
  'CDF': (
    digits: 2,
    unit: (
      'Congolese franc',
      'Congolese francs',
      'Kongo-Franc',
      'Kongo-Francs',
      'ein',
      'kongofrangı'
    ),
    subunit: _centime
  ),
  'CHF': (
    digits: 2,
    unit: (
      'Swiss franc',
      'Swiss francs',
      'Schweizer Franken',
      'Schweizer Franken',
      'ein',
      'isviçrefrangı'
    ),
    subunit: _rappen
  ),
  'CLP': (
    digits: 0,
    unit: (
      'Chilean peso',
      'Chilean pesos',
      'Chilenischer Peso',
      'Chilenische Pesos',
      'ein',
      'şilipesosu'
    ),
    subunit: null
  ),
  'CNY': (
    digits: 2,
    unit: (
      'Chinese yuan',
      'Chinese yuan',
      'Chinesischer Yuan',
      'Chinesische Yuan',
      'ein',
      'çinyuanı'
    ),
    subunit: _fen
  ),
  'COP': (
    digits: 2,
    unit: (
      'Colombian peso',
      'Colombian pesos',
      'Kolumbianischer Peso',
      'Kolumbianische Pesos',
      'ein',
      'kolombiyapesosu'
    ),
    subunit: _centavo
  ),
  'CRC': (
    digits: 2,
    unit: (
      'Costa Rican colón',
      'Costa Rican colones',
      'Costa-Rica-Colón',
      'Costa-Rica-Colón',
      'ein',
      'kostarikakolonu'
    ),
    subunit: _centimo
  ),
  'CUC': (
    digits: 2,
    unit: (
      'Cuban convertible peso',
      'Cuban convertible pesos',
      'Kubanischer konvertibler Peso',
      'Kubanische konvertible Pesos',
      'ein',
      'konvertiblkübapesosu'
    ),
    subunit: _centavo
  ),
  'CUP': (
    digits: 2,
    unit: (
      'Cuban peso',
      'Cuban pesos',
      'Kubanischer Peso',
      'Kubanische Pesos',
      'ein',
      'kübapesosu'
    ),
    subunit: _centavo
  ),
  'CVE': (
    digits: 2,
    unit: (
      'Cape Verdean escudo',
      'Cape Verdean escudos',
      'Cabo-Verde-Escudo',
      'Cabo-Verde-Escudos',
      'ein',
      'capeverdeesküdosu'
    ),
    subunit: _centavo
  ),
  'CZK': (
    digits: 2,
    unit: (
      'Czech koruna',
      'Czech korunas',
      'Tschechische Krone',
      'Tschechische Kronen',
      'eine',
      'çekkorunası'
    ),
    subunit: _heller
  ),
  'DJF': (
    digits: 0,
    unit: (
      'Djiboutian franc',
      'Djiboutian francs',
      'Dschibuti-Franc',
      'Dschibuti-Franc',
      'ein',
      'cibutifrangı'
    ),
    subunit: null
  ),
  'DKK': (
    digits: 2,
    unit: (
      'Danish krone',
      'Danish kroner',
      'Dänische Krone',
      'Dänische Kronen',
      'eine',
      'danimarkakronu'
    ),
    subunit: _ore
  ),
  'DOP': (
    digits: 2,
    unit: (
      'Dominican peso',
      'Dominican pesos',
      'Dominikanischer Peso',
      'Dominikanische Pesos',
      'ein',
      'dominikpesosu'
    ),
    subunit: _centavo
  ),
  'DZD': (
    digits: 2,
    unit: (
      'Algerian dinar',
      'Algerian dinars',
      'Algerischer Dinar',
      'Algerische Dinar',
      'ein',
      'cezayirdinarı'
    ),
    subunit: _centime
  ),
  'EGP': (
    digits: 2,
    unit: (
      'Egyptian pound',
      'Egyptian pounds',
      'Ägyptisches Pfund',
      'Ägyptische Pfund',
      'ein',
      'mısırlirası'
    ),
    subunit: _piastre
  ),
  'ERN': (
    digits: 2,
    unit: (
      'Eritrean nakfa',
      'Eritrean nakfas',
      'Eritreischer Nakfa',
      'Eritreische Nakfa',
      'ein',
      'eritrenakfası'
    ),
    subunit: _cent
  ),
  'ETB': (
    digits: 2,
    unit: (
      'Ethiopian birr',
      'Ethiopian birrs',
      'Äthiopischer Birr',
      'Äthiopische Birr',
      'ein',
      'etiyopyabirri'
    ),
    subunit: _santim
  ),
  'EUR': (
    digits: 2,
    unit: ('euro', 'euros', 'Euro', 'Euro', 'ein', 'euro'),
    subunit: _cent
  ),
  'FJD': (
    digits: 2,
    unit: (
      'Fijian dollar',
      'Fijian dollars',
      'Fidschi-Dollar',
      'Fidschi-Dollar',
      'ein',
      'fijidoları'
    ),
    subunit: _cent
  ),
  'FKP': (
    digits: 2,
    unit: (
      'Falkland Islands pound',
      'Falkland Islands pounds',
      'Falkland-Pfund',
      'Falkland-Pfund',
      'ein',
      'falklandadalarılirası'
    ),
    subunit: _penny
  ),
  'GBP': (
    digits: 2,
    unit: (
      'British pound',
      'British pounds',
      'Britisches Pfund',
      'Britische Pfund',
      'ein',
      'ingilizsterlini'
    ),
    subunit: _penny
  ),
  'GEL': (
    digits: 2,
    unit: (
      'Georgian lari',
      'Georgian laris',
      'Georgischer Lari',
      'Georgische Lari',
      'ein',
      'gürcistanlarisi'
    ),
    subunit: _tetri
  ),
  'GHS': (
    digits: 2,
    unit: (
      'Ghanaian cedi',
      'Ghanaian cedis',
      'Ghanaischer Cedi',
      'Ghanaische Cedi',
      'ein',
      'ganasedisi'
    ),
    subunit: _pesewa
  ),
  'GIP': (
    digits: 2,
    unit: (
      'Gibraltar pound',
      'Gibraltar pounds',
      'Gibraltar-Pfund',
      'Gibraltar-Pfund',
      'ein',
      'cebelitarıklirası'
    ),
    subunit: _penny
  ),
  'GMD': (
    digits: 2,
    unit: (
      'Gambian dalasi',
      'Gambian dalasis',
      'Gambia-Dalasi',
      'Gambia-Dalasi',
      'ein',
      'gambiyadalasisi'
    ),
    subunit: _butut
  ),
  'GNF': (
    digits: 0,
    unit: (
      'Guinean franc',
      'Guinean francs',
      'Guinea-Franc',
      'Guinea-Franc',
      'ein',
      'ginefrangı'
    ),
    subunit: null
  ),
  'GTQ': (
    digits: 2,
    unit: (
      'Guatemalan quetzal',
      'Guatemalan quetzals',
      'Guatemaltekischer Quetzal',
      'Guatemaltekische Quetzales',
      'ein',
      'guatemalaquetzalı'
    ),
    subunit: _centavo
  ),
  'GYD': (
    digits: 2,
    unit: (
      'Guyanaese dollar',
      'Guyanaese dollars',
      'Guyana-Dollar',
      'Guyana-Dollar',
      'ein',
      'guyanadoları'
    ),
    subunit: _cent
  ),
  'HKD': (
    digits: 2,
    unit: (
      'Hong Kong dollar',
      'Hong Kong dollars',
      'Hongkong-Dollar',
      'Hongkong-Dollar',
      'ein',
      'hongkongdoları'
    ),
    subunit: _cent
  ),
  'HNL': (
    digits: 2,
    unit: (
      'Honduran lempira',
      'Honduran lempiras',
      'Honduras-Lempira',
      'Honduras-Lempira',
      'ein',
      'honduraslempirası'
    ),
    subunit: _centavo
  ),
  'HTG': (
    digits: 2,
    unit: (
      'Haitian gourde',
      'Haitian gourdes',
      'Haitianische Gourde',
      'Haitianische Gourdes',
      'eine',
      'haitigurdu'
    ),
    subunit: _centime
  ),
  'HUF': (
    digits: 2,
    unit: (
      'Hungarian forint',
      'Hungarian forints',
      'Ungarischer Forint',
      'Ungarische Forint',
      'ein',
      'macarforinti'
    ),
    subunit: _filler
  ),
  'IDR': (
    digits: 2,
    unit: (
      'Indonesian rupiah',
      'Indonesian rupiahs',
      'Indonesische Rupiah',
      'Indonesische Rupiah',
      'eine',
      'endonezyarupisi'
    ),
    subunit: _sen
  ),
  'ILS': (
    digits: 2,
    unit: (
      'Israeli new shekel',
      'Israeli new shekels',
      'Israelischer Neuer Schekel',
      'Israelische Neue Schekel',
      'ein',
      'yeniisrailşekeli'
    ),
    subunit: _agora
  ),
  'INR': (
    digits: 2,
    unit: (
      'Indian rupee',
      'Indian rupees',
      'Indische Rupie',
      'Indische Rupien',
      'eine',
      'hindistanrupisi'
    ),
    subunit: _paisa
  ),
  'IQD': (
    digits: 3,
    unit: (
      'Iraqi dinar',
      'Iraqi dinars',
      'Irakischer Dinar',
      'Irakische Dinar',
      'ein',
      'ırakdinarı'
    ),
    subunit: _fils
  ),
  'IRR': (
    digits: 2,
    unit: (
      'Iranian rial',
      'Iranian rials',
      'Iranischer Rial',
      'Iranische Rial',
      'ein',
      'iranriyali'
    ),
    subunit: _dinar
  ),
  'ISK': (
    digits: 0,
    unit: (
      'Icelandic króna',
      'Icelandic krónur',
      'Isländische Krone',
      'Isländische Kronen',
      'eine',
      'izlandakronu'
    ),
    subunit: null
  ),
  'JMD': (
    digits: 2,
    unit: (
      'Jamaican dollar',
      'Jamaican dollars',
      'Jamaika-Dollar',
      'Jamaika-Dollar',
      'ein',
      'jamaikadoları'
    ),
    subunit: _cent
  ),
  'JOD': (
    digits: 3,
    unit: (
      'Jordanian dinar',
      'Jordanian dinars',
      'Jordanischer Dinar',
      'Jordanische Dinar',
      'ein',
      'ürdündinarı'
    ),
    subunit: _fils
  ),
  'JPY': (
    digits: 0,
    unit: (
      'Japanese yen',
      'Japanese yen',
      'Japanischer Yen',
      'Japanische Yen',
      'ein',
      'japonyeni'
    ),
    subunit: null
  ),
  'KES': (
    digits: 2,
    unit: (
      'Kenyan shilling',
      'Kenyan shillings',
      'Kenia-Schilling',
      'Kenia-Schilling',
      'ein',
      'kenyaşilini'
    ),
    subunit: _cent
  ),
  'KGS': (
    digits: 2,
    unit: (
      'Kyrgyz som',
      'Kyrgyz soms',
      'Kirgisischer Som',
      'Kirgisische Som',
      'ein',
      'kırgızistansomu'
    ),
    subunit: _tiyin
  ),
  'KHR': (
    digits: 2,
    unit: (
      'Cambodian riel',
      'Cambodian riels',
      'Kambodschanischer Riel',
      'Kambodschanische Riel',
      'ein',
      'kamboçyarieli'
    ),
    subunit: _sen
  ),
  'KMF': (
    digits: 0,
    unit: (
      'Comorian franc',
      'Comorian francs',
      'Komoren-Franc',
      'Komoren-Francs',
      'ein',
      'komorlarfrangı'
    ),
    subunit: null
  ),
  'KPW': (
    digits: 2,
    unit: (
      'North Korean won',
      'North Korean won',
      'Nordkoreanischer Won',
      'Nordkoreanische Won',
      'ein',
      'kuzeykorewonu'
    ),
    subunit: _chon
  ),
  'KRW': (
    digits: 0,
    unit: (
      'South Korean won',
      'South Korean won',
      'Südkoreanischer Won',
      'Südkoreanische Won',
      'ein',
      'güneykorewonu'
    ),
    subunit: null
  ),
  'KWD': (
    digits: 3,
    unit: (
      'Kuwaiti dinar',
      'Kuwaiti dinars',
      'Kuwait-Dinar',
      'Kuwait-Dinar',
      'ein',
      'kuveytdinarı'
    ),
    subunit: _fils
  ),
  'KYD': (
    digits: 2,
    unit: (
      'Cayman Islands dollar',
      'Cayman Islands dollars',
      'Kaiman-Dollar',
      'Kaiman-Dollar',
      'ein',
      'caymanadalarıdoları'
    ),
    subunit: _cent
  ),
  'KZT': (
    digits: 2,
    unit: (
      'Kazakhstani tenge',
      'Kazakhstani tenges',
      'Kasachischer Tenge',
      'Kasachische Tenge',
      'ein',
      'kazakistantengesi'
    ),
    subunit: _tiyin
  ),
  'LAK': (
    digits: 2,
    unit: (
      'Laotian kip',
      'Laotian kips',
      'Laotischer Kip',
      'Laotische Kip',
      'ein',
      'laoskipi'
    ),
    subunit: _att
  ),
  'LBP': (
    digits: 2,
    unit: (
      'Lebanese pound',
      'Lebanese pounds',
      'Libanesisches Pfund',
      'Libanesische Pfund',
      'ein',
      'lübnanlirası'
    ),
    subunit: _piastre
  ),
  'LKR': (
    digits: 2,
    unit: (
      'Sri Lankan rupee',
      'Sri Lankan rupees',
      'Sri-Lanka-Rupie',
      'Sri-Lanka-Rupien',
      'eine',
      'srilankarupisi'
    ),
    subunit: _cent
  ),
  'LRD': (
    digits: 2,
    unit: (
      'Liberian dollar',
      'Liberian dollars',
      'Liberianischer Dollar',
      'Liberianische Dollar',
      'ein',
      'liberyadoları'
    ),
    subunit: _cent
  ),
  'LSL': (
    digits: 2,
    unit: (
      'Lesotho loti',
      'Lesotho maloti',
      'Lesothischer Loti',
      'Lesothische Maloti',
      'ein',
      'lesotholotisi'
    ),
    subunit: _sente
  ),
  'LYD': (
    digits: 3,
    unit: (
      'Libyan dinar',
      'Libyan dinars',
      'Libyscher Dinar',
      'Libysche Dinar',
      'ein',
      'libyadinarı'
    ),
    subunit: _dirham
  ),
  'MAD': (
    digits: 2,
    unit: (
      'Moroccan dirham',
      'Moroccan dirhams',
      'Marokkanischer Dirham',
      'Marokkanische Dirham',
      'ein',
      'fasdirhemi'
    ),
    subunit: _centime
  ),
  'MDL': (
    digits: 2,
    unit: (
      'Moldovan leu',
      'Moldovan lei',
      'Moldau-Leu',
      'Moldau-Leu',
      'ein',
      'moldovaleyi'
    ),
    subunit: _ban
  ),
  'MGA': (
    digits: 2,
    unit: (
      'Malagasy ariary',
      'Malagasy ariaries',
      'Madagaskar-Ariary',
      'Madagaskar-Ariary',
      'ein',
      'madagaskarariarisi'
    ),
    subunit: null
  ),
  'MKD': (
    digits: 2,
    unit: (
      'Macedonian denar',
      'Macedonian denari',
      'Mazedonischer Denar',
      'Mazedonische Denari',
      'ein',
      'makedonyadinarı'
    ),
    subunit: _deni
  ),
  'MMK': (
    digits: 2,
    unit: (
      'Myanmar kyat',
      'Myanmar kyats',
      'Myanmarischer Kyat',
      'Myanmarische Kyat',
      'ein',
      'myanmarkyatı'
    ),
    subunit: _pya
  ),
  'MNT': (
    digits: 2,
    unit: (
      'Mongolian tugrik',
      'Mongolian tugriks',
      'Mongolischer Tögrög',
      'Mongolische Tögrög',
      'ein',
      'moğolistantugriki'
    ),
    subunit: _mongo
  ),
  'MOP': (
    digits: 2,
    unit: (
      'Macanese pataca',
      'Macanese patacas',
      'Macao-Pataca',
      'Macao-Pataca',
      'eine',
      'makaopatakası'
    ),
    subunit: _avo
  ),
  'MRU': (
    digits: 2,
    unit: (
      'Mauritanian ouguiya',
      'Mauritanian ouguiyas',
      'Mauretanischer Ouguiya',
      'Mauretanische Ouguiya',
      'ein',
      'moritanyaugiyası'
    ),
    subunit: null
  ),
  'MUR': (
    digits: 2,
    unit: (
      'Mauritian rupee',
      'Mauritian rupees',
      'Mauritius-Rupie',
      'Mauritius-Rupien',
      'eine',
      'mauritiusrupisi'
    ),
    subunit: _cent
  ),
  'MVR': (
    digits: 2,
    unit: (
      'Maldivian rufiyaa',
      'Maldivian rufiyaas',
      'Malediven-Rufiyaa',
      'Malediven-Rufiyaa',
      'ein',
      'maldivrufiyaası'
    ),
    subunit: _laari
  ),
  'MWK': (
    digits: 2,
    unit: (
      'Malawian kwacha',
      'Malawian kwachas',
      'Malawi-Kwacha',
      'Malawi-Kwacha',
      'ein',
      'malavikvaçası'
    ),
    subunit: _tambala
  ),
  'MXN': (
    digits: 2,
    unit: (
      'Mexican peso',
      'Mexican pesos',
      'Mexikanischer Peso',
      'Mexikanische Pesos',
      'ein',
      'meksikapesosu'
    ),
    subunit: _centavo
  ),
  'MYR': (
    digits: 2,
    unit: (
      'Malaysian ringgit',
      'Malaysian ringgits',
      'Malaysischer Ringgit',
      'Malaysische Ringgit',
      'ein',
      'malezyaringgiti'
    ),
    subunit: _sen
  ),
  'MZN': (
    digits: 2,
    unit: (
      'Mozambican metical',
      'Mozambican meticals',
      'Mosambikanischer Metical',
      'Mosambikanische Meticais',
      'ein',
      'mozambikmetikali'
    ),
    subunit: _centavo
  ),
  'NAD': (
    digits: 2,
    unit: (
      'Namibian dollar',
      'Namibian dollars',
      'Namibia-Dollar',
      'Namibia-Dollar',
      'ein',
      'namibyadoları'
    ),
    subunit: _cent
  ),
  'NGN': (
    digits: 2,
    unit: (
      'Nigerian naira',
      'Nigerian nairas',
      'Nigerianischer Naira',
      'Nigerianische Naira',
      'ein',
      'nijeryanairası'
    ),
    subunit: _kobo
  ),
  'NIO': (
    digits: 2,
    unit: (
      'Nicaraguan córdoba',
      'Nicaraguan córdobas',
      'Nicaragua-Córdoba',
      'Nicaragua-Córdobas',
      'ein',
      'nikaraguakordobası'
    ),
    subunit: _centavo
  ),
  'NOK': (
    digits: 2,
    unit: (
      'Norwegian krone',
      'Norwegian kroner',
      'Norwegische Krone',
      'Norwegische Kronen',
      'eine',
      'norveçkronu'
    ),
    subunit: _ore
  ),
  'NPR': (
    digits: 2,
    unit: (
      'Nepalese rupee',
      'Nepalese rupees',
      'Nepalesische Rupie',
      'Nepalesische Rupien',
      'eine',
      'nepalrupisi'
    ),
    subunit: _paisa
  ),
  'NZD': (
    digits: 2,
    unit: (
      'New Zealand dollar',
      'New Zealand dollars',
      'Neuseeland-Dollar',
      'Neuseeland-Dollar',
      'ein',
      'yenizelandadoları'
    ),
    subunit: _cent
  ),
  'OMR': (
    digits: 3,
    unit: (
      'Omani rial',
      'Omani rials',
      'Omanischer Rial',
      'Omanische Rial',
      'ein',
      'ummanriyali'
    ),
    subunit: _baisa
  ),
  'PAB': (
    digits: 2,
    unit: (
      'Panamanian balboa',
      'Panamanian balboas',
      'Panamaischer Balboa',
      'Panamaische Balboas',
      'ein',
      'panamabalboası'
    ),
    subunit: _centesimo
  ),
  'PEN': (
    digits: 2,
    unit: (
      'Peruvian sol',
      'Peruvian soles',
      'Peruanischer Sol',
      'Peruanische Sol',
      'ein',
      'perusolü'
    ),
    subunit: _centimo
  ),
  'PGK': (
    digits: 2,
    unit: (
      'Papua New Guinean kina',
      'Papua New Guinean kina',
      'Papua-neuguineischer Kina',
      'Papua-neuguineische Kina',
      'ein',
      'papuayeniginekinası'
    ),
    subunit: _toea
  ),
  'PHP': (
    digits: 2,
    unit: (
      'Philippine peso',
      'Philippine pesos',
      'Philippinischer Peso',
      'Philippinische Pesos',
      'ein',
      'filipinlerpesosu'
    ),
    subunit: _centavo
  ),
  'PKR': (
    digits: 2,
    unit: (
      'Pakistani rupee',
      'Pakistani rupees',
      'Pakistanische Rupie',
      'Pakistanische Rupien',
      'eine',
      'pakistanrupisi'
    ),
    subunit: _paisa
  ),
  'PLN': (
    digits: 2,
    unit: (
      'Polish zloty',
      'Polish zlotys',
      'Polnischer Złoty',
      'Polnische Złoty',
      'ein',
      'polonyazlotisi'
    ),
    subunit: _grosz
  ),
  'PYG': (
    digits: 0,
    unit: (
      'Paraguayan guarani',
      'Paraguayan guaranis',
      'Paraguayischer Guaraní',
      'Paraguayische Guaraníes',
      'ein',
      'paraguayguaranisi'
    ),
    subunit: null
  ),
  'QAR': (
    digits: 2,
    unit: (
      'Qatari riyal',
      'Qatari riyals',
      'Katar-Riyal',
      'Katar-Riyal',
      'ein',
      'katarriyali'
    ),
    subunit: _dirham
  ),
  'RON': (
    digits: 2,
    unit: (
      'Romanian leu',
      'Romanian lei',
      'Rumänischer Leu',
      'Rumänische Leu',
      'ein',
      'romenleyi'
    ),
    subunit: _ban
  ),
  'RSD': (
    digits: 2,
    unit: (
      'Serbian dinar',
      'Serbian dinars',
      'Serbischer Dinar',
      'Serbische Dinar',
      'ein',
      'sırpdinarı'
    ),
    subunit: _para
  ),
  'RUB': (
    digits: 2,
    unit: (
      'Russian ruble',
      'Russian rubles',
      'Russischer Rubel',
      'Russische Rubel',
      'ein',
      'rusrublesi'
    ),
    subunit: _kopeck
  ),
  'RWF': (
    digits: 0,
    unit: (
      'Rwandan franc',
      'Rwandan francs',
      'Ruanda-Franc',
      'Ruanda-Francs',
      'ein',
      'ruandafrangı'
    ),
    subunit: null
  ),
  'SAR': (
    digits: 2,
    unit: (
      'Saudi riyal',
      'Saudi riyals',
      'Saudi-Rial',
      'Saudi-Rial',
      'ein',
      'suudiarabistanriyali'
    ),
    subunit: _halala
  ),
  'SBD': (
    digits: 2,
    unit: (
      'Solomon Islands dollar',
      'Solomon Islands dollars',
      'Salomonen-Dollar',
      'Salomonen-Dollar',
      'ein',
      'solomonadalarıdoları'
    ),
    subunit: _cent
  ),
  'SCR': (
    digits: 2,
    unit: (
      'Seychellois rupee',
      'Seychellois rupees',
      'Seychellen-Rupie',
      'Seychellen-Rupien',
      'eine',
      'seyşellerrupisi'
    ),
    subunit: _cent
  ),
  'SDG': (
    digits: 2,
    unit: (
      'Sudanese pound',
      'Sudanese pounds',
      'Sudanesisches Pfund',
      'Sudanesische Pfund',
      'ein',
      'sudanlirası'
    ),
    subunit: _piastre
  ),
  'SEK': (
    digits: 2,
    unit: (
      'Swedish krona',
      'Swedish kronor',
      'Schwedische Krone',
      'Schwedische Kronen',
      'eine',
      'isveçkronu'
    ),
    subunit: _oreSe
  ),
  'SGD': (
    digits: 2,
    unit: (
      'Singapore dollar',
      'Singapore dollars',
      'Singapur-Dollar',
      'Singapur-Dollar',
      'ein',
      'singapurdoları'
    ),
    subunit: _cent
  ),
  'SHP': (
    digits: 2,
    unit: (
      'St. Helena pound',
      'St. Helena pounds',
      'St.-Helena-Pfund',
      'St.-Helena-Pfund',
      'ein',
      'sainthelenalirası'
    ),
    subunit: _penny
  ),
  'SLE': (
    digits: 2,
    unit: (
      'Sierra Leonean leone',
      'Sierra Leonean leones',
      'Sierra-leonischer Leone',
      'Sierra-leonische Leones',
      'ein',
      'sierraleoneleonesi'
    ),
    subunit: _cent
  ),
  'SOS': (
    digits: 2,
    unit: (
      'Somali shilling',
      'Somali shillings',
      'Somalia-Schilling',
      'Somalia-Schilling',
      'ein',
      'somalişilini'
    ),
    subunit: _cent
  ),
  'SRD': (
    digits: 2,
    unit: (
      'Surinamese dollar',
      'Surinamese dollars',
      'Suriname-Dollar',
      'Suriname-Dollar',
      'ein',
      'surinamdoları'
    ),
    subunit: _cent
  ),
  'SSP': (
    digits: 2,
    unit: (
      'South Sudanese pound',
      'South Sudanese pounds',
      'Südsudanesisches Pfund',
      'Südsudanesische Pfund',
      'ein',
      'güneysudanlirası'
    ),
    subunit: _piastre
  ),
  'STN': (
    digits: 2,
    unit: (
      'São Tomé and Príncipe dobra',
      'São Tomé and Príncipe dobras',
      'São-toméischer Dobra',
      'São-toméische Dobras',
      'ein',
      'saotomeveprincipedobrası'
    ),
    subunit: _centimoPt
  ),
  'SVC': (
    digits: 2,
    unit: (
      'Salvadoran colón',
      'Salvadoran colones',
      'El-Salvador-Colón',
      'El-Salvador-Colones',
      'ein',
      'elsalvadorkolonu'
    ),
    subunit: _centavo
  ),
  'SYP': (
    digits: 2,
    unit: (
      'Syrian pound',
      'Syrian pounds',
      'Syrisches Pfund',
      'Syrische Pfund',
      'ein',
      'suriyelirası'
    ),
    subunit: _piastre
  ),
  'SZL': (
    digits: 2,
    unit: (
      'Swazi lilangeni',
      'Swazi emalangeni',
      'Swasiländischer Lilangeni',
      'Swasiländische Emalangeni',
      'ein',
      'svazilandlilangenisi'
    ),
    subunit: _cent
  ),
  'THB': (
    digits: 2,
    unit: (
      'Thai baht',
      'Thai baht',
      'Thailändischer Baht',
      'Thailändische Baht',
      'ein',
      'taylandbahtı'
    ),
    subunit: _satang
  ),
  'TJS': (
    digits: 2,
    unit: (
      'Tajikistani somoni',
      'Tajikistani somonis',
      'Tadschikistan-Somoni',
      'Tadschikistan-Somoni',
      'ein',
      'tacikistansomonisi'
    ),
    subunit: _diram
  ),
  'TMT': (
    digits: 2,
    unit: (
      'Turkmenistani manat',
      'Turkmenistani manat',
      'Turkmenistan-Manat',
      'Turkmenistan-Manat',
      'ein',
      'türkmenistanmanatı'
    ),
    subunit: _tenge
  ),
  'TND': (
    digits: 3,
    unit: (
      'Tunisian dinar',
      'Tunisian dinars',
      'Tunesischer Dinar',
      'Tunesische Dinar',
      'ein',
      'tunusdinarı'
    ),
    subunit: _millime
  ),
  'TOP': (
    digits: 2,
    unit: (
      'Tongan pa’anga',
      'Tongan pa’anga',
      'Tongaischer Pa’anga',
      'Tongaische Pa’anga',
      'ein',
      'tongapaangası'
    ),
    subunit: _seniti
  ),
  'TRY': (
    digits: 2,
    unit: (
      'Turkish lira',
      'Turkish lira',
      'Türkische Lira',
      'Türkische Lira',
      'eine',
      'türklirası'
    ),
    subunit: _kurus
  ),
  'TTD': (
    digits: 2,
    unit: (
      'Trinidad and Tobago dollar',
      'Trinidad and Tobago dollars',
      'Trinidad-und-Tobago-Dollar',
      'Trinidad-und-Tobago-Dollar',
      'ein',
      'trinidadvetobagodoları'
    ),
    subunit: _cent
  ),
  'TWD': (
    digits: 2,
    unit: (
      'New Taiwan dollar',
      'New Taiwan dollars',
      'Neuer Taiwan-Dollar',
      'Neue Taiwan-Dollar',
      'ein',
      'yenitayvandoları'
    ),
    subunit: _cent
  ),
  'TZS': (
    digits: 2,
    unit: (
      'Tanzanian shilling',
      'Tanzanian shillings',
      'Tansania-Schilling',
      'Tansania-Schilling',
      'ein',
      'tanzanyaşilini'
    ),
    subunit: _cent
  ),
  'UAH': (
    digits: 2,
    unit: (
      'Ukrainian hryvnia',
      'Ukrainian hryvnias',
      'Ukrainische Hrywnja',
      'Ukrainische Hrywen',
      'eine',
      'ukraynagrivnası'
    ),
    subunit: _kopiyka
  ),
  'UGX': (
    digits: 0,
    unit: (
      'Ugandan shilling',
      'Ugandan shillings',
      'Uganda-Schilling',
      'Uganda-Schilling',
      'ein',
      'ugandaşilini'
    ),
    subunit: null
  ),
  'USD': (
    digits: 2,
    unit: (
      'US dollar',
      'US dollars',
      'US-Dollar',
      'US-Dollar',
      'ein',
      'abddoları'
    ),
    subunit: _cent
  ),
  'UYU': (
    digits: 2,
    unit: (
      'Uruguayan peso',
      'Uruguayan pesos',
      'Uruguayischer Peso',
      'Uruguayische Pesos',
      'ein',
      'uruguaypesosu'
    ),
    subunit: _centesimo
  ),
  'UZS': (
    digits: 2,
    unit: (
      'Uzbekistani som',
      'Uzbekistani som',
      'Usbekistan-Sum',
      'Usbekistan-Sum',
      'ein',
      'özbekistansomu'
    ),
    subunit: _tiyin
  ),
  'VED': (
    digits: 2,
    unit: (
      'digital bolívar',
      'digital bolívares',
      'Digitaler Bolívar',
      'Digitale Bolívares',
      'ein',
      'dijitalbolivar'
    ),
    subunit: _centimo
  ),
  'VES': (
    digits: 2,
    unit: (
      'Venezuelan bolívar',
      'Venezuelan bolívares',
      'Venezolanischer Bolívar',
      'Venezolanische Bolívares',
      'ein',
      'venezuelabolivarı'
    ),
    subunit: _centimo
  ),
  'VND': (
    digits: 0,
    unit: (
      'Vietnamese dong',
      'Vietnamese dong',
      'Vietnamesischer Dong',
      'Vietnamesische Dong',
      'ein',
      'vietnamdongu'
    ),
    subunit: null
  ),
  'VUV': (
    digits: 0,
    unit: (
      'Vanuatu vatu',
      'Vanuatu vatus',
      'Vanuatu-Vatu',
      'Vanuatu-Vatu',
      'ein',
      'vanuatuvatusu'
    ),
    subunit: null
  ),
  'WST': (
    digits: 2,
    unit: (
      'Samoan tala',
      'Samoan tala',
      'Samoanischer Tala',
      'Samoanische Tala',
      'ein',
      'samoatalası'
    ),
    subunit: _sene
  ),
  'XAF': (
    digits: 0,
    unit: (
      'Central African CFA franc',
      'Central African CFA francs',
      'CFA-Franc',
      'CFA-Francs',
      'ein',
      'ortaafrikacfafrangı'
    ),
    subunit: null
  ),
  'XCD': (
    digits: 2,
    unit: (
      'East Caribbean dollar',
      'East Caribbean dollars',
      'Ostkaribischer Dollar',
      'Ostkaribische Dollar',
      'ein',
      'doğukarayipdoları'
    ),
    subunit: _cent
  ),
  'XCG': (
    digits: 2,
    unit: (
      'Caribbean guilder',
      'Caribbean guilders',
      'Karibischer Gulden',
      'Karibische Gulden',
      'ein',
      'karayipguldeni'
    ),
    subunit: _cent
  ),
  'XOF': (
    digits: 0,
    unit: (
      'West African CFA franc',
      'West African CFA francs',
      'CFA-Franc',
      'CFA-Francs',
      'ein',
      'batıafrikacfafrangı'
    ),
    subunit: null
  ),
  'XPF': (
    digits: 0,
    unit: (
      'CFP franc',
      'CFP francs',
      'CFP-Franc',
      'CFP-Franc',
      'ein',
      'cfpfrangı'
    ),
    subunit: null
  ),
  'YER': (
    digits: 2,
    unit: (
      'Yemeni rial',
      'Yemeni rials',
      'Jemen-Rial',
      'Jemen-Rial',
      'ein',
      'yemenriyali'
    ),
    subunit: _fils
  ),
  'ZAR': (
    digits: 2,
    unit: (
      'South African rand',
      'South African rand',
      'Südafrikanischer Rand',
      'Südafrikanische Rand',
      'ein',
      'güneyafrikarandı'
    ),
    subunit: _cent
  ),
  'ZMW': (
    digits: 2,
    unit: (
      'Zambian kwacha',
      'Zambian kwachas',
      'Sambischer Kwacha',
      'Sambische Kwacha',
      'ein',
      'zambiyakvaçası'
    ),
    subunit: _ngwee
  ),
  'ZWG': (
    digits: 2,
    unit: (
      'Zimbabwean gold',
      'Zimbabwean gold',
      'Simbabwe-Gold',
      'Simbabwe-Gold',
      'ein',
      'zimbabvealtını'
    ),
    subunit: _cent
  ),
};

const CurrencyUnitNames _cent =
    ('cent', 'cents', 'Cent', 'Cent', 'ein', 'sent');
const CurrencyUnitNames _centavo =
    ('centavo', 'centavos', 'Centavo', 'Centavos', 'ein', 'sentavo');
const CurrencyUnitNames _centime =
    ('centime', 'centimes', 'Centime', 'Centimes', 'ein', 'santim');
const CurrencyUnitNames _centimo =
    ('céntimo', 'céntimos', 'Céntimo', 'Céntimos', 'ein', 'sentimo');
const CurrencyUnitNames _centimoPt =
    ('cêntimo', 'cêntimos', 'Cêntimo', 'Cêntimos', 'ein', 'sentimo');
const CurrencyUnitNames _centesimo =
    ('centésimo', 'centésimos', 'Centésimo', 'Centésimos', 'ein', 'sentesimo');
const CurrencyUnitNames _penny =
    ('penny', 'pence', 'Penny', 'Pence', 'ein', 'peni');
const CurrencyUnitNames _piastre =
    ('piastre', 'piastres', 'Piaster', 'Piaster', 'ein', 'kuruş');
const CurrencyUnitNames _fils = ('fils', 'fils', 'Fils', 'Fils', 'ein', 'fils');
const CurrencyUnitNames _dirham =
    ('dirham', 'dirhams', 'Dirham', 'Dirham', 'ein', 'dirhem');
const CurrencyUnitNames _paisa =
    ('paisa', 'paise', 'Paisa', 'Paise', 'eine', 'paisa');
const CurrencyUnitNames _poisha =
    ('poisha', 'poisha', 'Poisha', 'Poisha', 'ein', 'poisha');
const CurrencyUnitNames _ore = ('øre', 'øre', 'Öre', 'Öre', 'ein', 'öre');
const CurrencyUnitNames _oreSe = ('öre', 'öre', 'Öre', 'Öre', 'ein', 'öre');
const CurrencyUnitNames _kopeck =
    ('kopeck', 'kopecks', 'Kopeke', 'Kopeken', 'eine', 'kopek');
const CurrencyUnitNames _kopiyka =
    ('kopiyka', 'kopiykas', 'Kopijka', 'Kopijky', 'eine', 'kopiyka');
const CurrencyUnitNames _ban = ('ban', 'bani', 'Ban', 'Bani', 'ein', 'ban');
const CurrencyUnitNames _sen = ('sen', 'sen', 'Sen', 'Sen', 'ein', 'sen');
const CurrencyUnitNames _tiyin =
    ('tiyin', 'tiyin', 'Tijin', 'Tijin', 'ein', 'tiyin');
const CurrencyUnitNames _pul = ('pul', 'puls', 'Pul', 'Pul', 'ein', 'pul');
const CurrencyUnitNames _qindarka =
    ('qindarka', 'qindarka', 'Qindarka', 'Qindarka', 'ein', 'kindarka');
const CurrencyUnitNames _luma = ('luma', 'luma', 'Luma', 'Luma', 'ein', 'luma');
const CurrencyUnitNames _qapik =
    ('qapik', 'qapiks', 'Qepik', 'Qepik', 'ein', 'kepik');
const CurrencyUnitNames _fening =
    ('fening', 'fenings', 'Fening', 'Fening', 'ein', 'fenik');
const CurrencyUnitNames _stotinka =
    ('stotinka', 'stotinki', 'Stotinka', 'Stotinki', 'eine', 'stotinka');
const CurrencyUnitNames _chhertum =
    ('chhertum', 'chhertum', 'Chhetrum', 'Chhetrum', 'ein', 'çetrum');
const CurrencyUnitNames _thebe =
    ('thebe', 'thebe', 'Thebe', 'Thebe', 'ein', 'thebe');
const CurrencyUnitNames _rappen =
    ('rappen', 'rappen', 'Rappen', 'Rappen', 'ein', 'rappen');
const CurrencyUnitNames _fen = ('fen', 'fen', 'Fen', 'Fen', 'ein', 'fen');
const CurrencyUnitNames _heller =
    ('haler', 'halers', 'Heller', 'Heller', 'ein', 'haler');
const CurrencyUnitNames _santim =
    ('santim', 'santim', 'Santim', 'Santim', 'ein', 'santim');
const CurrencyUnitNames _tetri =
    ('tetri', 'tetri', 'Tetri', 'Tetri', 'ein', 'tetri');
const CurrencyUnitNames _pesewa =
    ('pesewa', 'pesewas', 'Pesewa', 'Pesewa', 'ein', 'pesewa');
const CurrencyUnitNames _butut =
    ('butut', 'bututs', 'Butut', 'Butut', 'ein', 'butut');
const CurrencyUnitNames _filler =
    ('fillér', 'fillér', 'Fillér', 'Fillér', 'ein', 'filler');
const CurrencyUnitNames _agora =
    ('agora', 'agorot', 'Agora', 'Agorot', 'eine', 'agora');
const CurrencyUnitNames _dinar =
    ('dinar', 'dinars', 'Dinar', 'Dinar', 'ein', 'dinar');
const CurrencyUnitNames _chon = ('chon', 'chon', 'Chon', 'Chon', 'ein', 'çon');
const CurrencyUnitNames _att = ('att', 'att', 'Att', 'Att', 'ein', 'att');
const CurrencyUnitNames _sente =
    ('sente', 'lisente', 'Sente', 'Lisente', 'ein', 'sente');
const CurrencyUnitNames _deni = ('deni', 'deni', 'Deni', 'Deni', 'ein', 'deni');
const CurrencyUnitNames _pya = ('pya', 'pyas', 'Pya', 'Pya', 'ein', 'pya');
const CurrencyUnitNames _mongo =
    ('möngö', 'möngö', 'Möngö', 'Möngö', 'ein', 'möngö');
const CurrencyUnitNames _avo = ('avo', 'avos', 'Avo', 'Avos', 'ein', 'avo');
const CurrencyUnitNames _laari =
    ('laari', 'laari', 'Laari', 'Laari', 'ein', 'laari');
const CurrencyUnitNames _tambala =
    ('tambala', 'tambala', 'Tambala', 'Tambala', 'ein', 'tambala');
const CurrencyUnitNames _kobo = ('kobo', 'kobo', 'Kobo', 'Kobo', 'ein', 'kobo');
const CurrencyUnitNames _baisa =
    ('baisa', 'baisa', 'Baisa', 'Baisa', 'ein', 'baisa');
const CurrencyUnitNames _toea = ('toea', 'toea', 'Toea', 'Toea', 'ein', 'toea');
const CurrencyUnitNames _grosz =
    ('grosz', 'groszy', 'Grosz', 'Groszy', 'ein', 'groş');
const CurrencyUnitNames _para = ('para', 'para', 'Para', 'Para', 'ein', 'para');
const CurrencyUnitNames _halala =
    ('halala', 'halalas', 'Halala', 'Halala', 'ein', 'halala');
const CurrencyUnitNames _satang =
    ('satang', 'satang', 'Satang', 'Satang', 'ein', 'satang');
const CurrencyUnitNames _diram =
    ('diram', 'dirams', 'Diram', 'Diram', 'ein', 'diram');
const CurrencyUnitNames _tenge =
    ('tenge', 'tenge', 'Tenge', 'Tenge', 'ein', 'tenge');
const CurrencyUnitNames _millime =
    ('millime', 'millimes', 'Millime', 'Millimes', 'ein', 'milim');
const CurrencyUnitNames _seniti =
    ('seniti', 'seniti', 'Seniti', 'Seniti', 'ein', 'seniti');
const CurrencyUnitNames _kurus =
    ('kuruş', 'kuruş', 'Kuruş', 'Kuruş', 'ein', 'kuruş');
const CurrencyUnitNames _sene = ('sene', 'sene', 'Sene', 'Sene', 'ein', 'sene');
const CurrencyUnitNames _ngwee =
    ('ngwee', 'ngwee', 'Ngwee', 'Ngwee', 'ein', 'ngwee');
