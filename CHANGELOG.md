# Changelog

## 0.3.0 (2026-12-17)

### Breaking

- The RSpec matcher `normalize_digits_for` (`normalize_digits/matchers`) is
  removed. To test a model, assign foreign digits to the attribute, call
  `valid?` and check that it holds English digits.

### Development

- The test suite moves from RSpec to Minitest.

## 0.2.0 (2026-12-17)

### Breaking

- Requires Ruby 3.3 or newer (was 2.7) and ActiveModel 8.0 or 8.1 (was 3.0
  to 8.x). Ruby 3.2 and older and Rails 7.2 and older are no longer
  maintained upstream. Apps still on them can stay on 0.1.1.
- Hindi (Devanagari) digits `०-९` are no longer converted; only Arabic-Indic
  `٠-٩` and Extended Arabic-Indic (Persian, Urdu) `۰-۹` digits are. The
  `NormalizeDigits::HI_DIGITS` constant is removed.
- `NormalizeDigits.convert_string` returns its argument itself, not a copy,
  when it is a UTF-8 string with no foreign digit.

### Fixed

- `NormalizeDigits.convert_string` no longer changes the string it is given.
  It used to call `force_encoding` on the attribute's own string, which on
  Ruby 4.0 printed `warning: string returned by :en.to_s will be frozen in the
  future` or `warning: literal string will be frozen in the future` on every
  validation, and would have stopped working once Ruby freezes those strings.
  A string in another encoding is still read as UTF-8, from a copy.
- `normalize_digits` works on plain `ActiveModel::Attributes` models. It used
  to raise `NoMethodError: undefined method '[]='` on them; models without
  `[]=` are now written through the attribute's setter.
- `normalize_digits` writes an attribute back only when the conversion changed
  it, so records without foreign digits are no longer written to on every
  validation.

### Changed

- Faster: ASCII-only strings and strings without foreign digits are no longer
  copied or translated. A `valid?` call on a record with 20 string attributes
  takes about 11 µs instead of 100 µs, with 8 object allocations instead of
  348 (Ruby 4.0.10, ActiveModel 8.1).
- The package contains only `lib/`, the README, the licence and this
  changelog; the specs and development files are no longer shipped.

### Development

- CI moves from Travis CI to GitHub Actions: Ruby 3.3, 3.4 and 4.0 with
  ActiveModel 8.0 and 8.1, plus Rails main (allowed to fail). The test
  gemfiles for ActiveModel 6.0 to 7.2 are removed; one for 8.1 is added.
- Development dependencies updated: `rspec` replaces `rspec-rails`,
  `active_attr` 0.17.2 (supports Rails 8.1), `rubocop-rails-omakase` 1.1, and
  the `bundler ~> 2.0` requirement is removed so Bundler 4 (shipped with
  Ruby 4.0) can be used.

### Unchanged

- A string whose bytes are not valid UTF-8 still raises
  `ArgumentError: invalid byte sequence in UTF-8`, as in 0.1.1 (now covered
  by a test). `nil`, non-string values and attributes whose name contains
  "password" are still left alone.
