# 0016 — Amounts in words, and functions named as in DevExpress Reporting

**Status:** Accepted — 2027-01-02

## Context

An invoice often has to state its total in words, and [0009](0009-hosts-may-register-expression-functions.md)
left that to the host. The sixteen built-in functions also did no arithmetic on
dates: "due in 30 days" had to be prepared in the data.

The owner asked for amounts in words and Roman numerals, pointed to DevExpress
Reporting as the model for functions, and asked for every ISO currency with its
subunit.

## Decision

1. **`WORDS`, `MONEYWORDS` and `ROMAN` are built in.** No function of this kind
   turned up in what we could read of DevExpress Reporting's documentation, so
   these names are ours.

2. **The languages are those of the designer: English, German and Turkish.** The
   render locale decides, and an argument overrides it. Another language is an
   error and never falls back to English: an amount in words is there to be
   relied on.

3. **`MONEYWORDS` knows the currencies in circulation by ISO 4217 code**, and a
   few replaced lately. Metals, units of account, fund and test codes are left
   out. It rounds to the decimals ISO gives the currency. The names of the units
   come from the Unicode CLDR; the CLDR has none for subunits, so those are
   written by hand. The ouguiya and the ariary divide into fifths, so their
   hundredths print as `50/100`.

4. **Turkish amounts are one word**, as on a cheque; English and German ones are
   written with spaces as usual.

5. **The general functions take DevExpress's names and rules**, in capitals:
   `ADDDAYS`, `ADDMONTHS`, `ADDYEARS`, `GETDAY`, `GETMONTH`, `GETYEAR`,
   `DATEDIFFDAY`, `DATEDIFFMONTH`, `PADLEFT`, `PADRIGHT`, `REPLACE`, `CONTAINS`,
   `STARTSWITH`, `ENDSWITH`, `IIF`, `INRANGE`. So `INRANGE` leaves its upper bound
   out and the differences count boundaries, not elapsed time. `IF` stays as it
   is beside `IIF`. Searching is case-sensitive, as `==` is here.

6. **No `TODAY` and no `NOW`.** A report prints the same for the same data, which
   the preview and the PDF rely on. The host passes the day as a parameter.

7. **The new names are not reserved**, as 0009 promises: a host function of the
   same name wins.

## Consequences

- The library ships about 160 currencies in three languages. A new ISO code
  prints `!ERR` until its row is added to
  `lib/src/expression/format/currency_names.dart`.
- A fourth language needs its number words and a name for every currency.
