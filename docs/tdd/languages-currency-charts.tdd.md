# Languages, currency and charts: test evidence

**Source plan:** agreed in conversation, no plan file. The chart journeys were added during the work.

## User journeys

1. As a user, I want the app in the language of my phone, or in one I choose, so that I understand it.
2. As a user outside the euro area, I want prices and savings in my currency.
3. As a user, I want to leave a chosen bar, so that I can see the whole chart again.
4. As a user, I want to hide a series, so that I can read the other one.

## Task report

| Task | RED | GREEN |
|---|---|---|
| Languages and currency | `b481bdf`: the suite does not compile, `Formats`, `Currency`, `ApiFailure` and the translations are missing | `1be8658`: 357 tests pass |
| Chart, and findings of the independent review | 9 of 10 chart tests fail, plus 2 on the setup form and the country of the phone, 2 on texts; `format_test.dart` does not compile | 376 tests pass |
| Chart steady with very large text, from the second review | The chart moves down by 32 pixels | 377 tests pass |

Commands: `fvm flutter test --coverage`, `fvm flutter analyze` (no issues).

## Test specification

| # | What is guaranteed | Test file | Type |
|---|---|---|---|
| 1 | The app follows the phone, falls back to English, and remembers a chosen language | `test/features/language_test.dart` | widget |
| 2 | Deleting all data keeps the language | `test/features/language_test.dart` | widget |
| 3 | Every screen fits a small phone with very large text, in each language | `test/features/language_test.dart` | widget |
| 4 | No text or value is missing from a translation, and every failure is explained | `test/l10n/translations_test.dart` | unit |
| 5 | No screen holds a text of its own | `test/l10n/no_fixed_text_test.dart` | static |
| 6 | Numbers, money and dates follow language and country | `test/features/format_test.dart` | unit |
| 7 | A new currency is shown everywhere and converts nothing | `test/features/currency_test.dart` | widget |
| 8 | Settings saved without a currency are in euro | `test/core/data/settings_store_test.dart` | unit |
| 9 | Touching a bar again, or the button, brings the whole chart back | `test/features/chart_test.dart` | widget |
| 10 | A series can be hidden and shown, never both hidden, also after a change of period | `test/features/chart_test.dart` | widget |

## Known gaps

- No native speaker has checked the translations.
- Coverage counts the generated translation code, so the total is lower than that of the code written by hand.
- Looked at on an Android 16 emulator in English, German and French; not on a phone.
