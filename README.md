# NormalizeDigits

[![Gem Version](https://badge.fury.io/rb/normalize_digits.svg)](https://badge.fury.io/rb/normalize_digits)

NormalizeDigits converts Arabic, Persian and Urdu digits in your
model's string attributes to `0`–`9` before validation. Users who type
`٠٥٠١٢٣٤٥٦٧` on an Arabic keyboard end up with `0501234567` in the database,
so format validations, uniqueness checks and searches behave the same for
everyone.

```ruby
class User < ApplicationRecord
  normalize_digits
end

user = User.new(phone_number: "٠٥٠١٢٣٤٥٦٧", address: "شقة ٣، شارع ۱۲")
user.valid?
user.phone_number # => "0501234567"
user.address      # => "شقة 3، شارع 12"
```

## Installation

Add the gem to your Gemfile and run `bundle install`:

```ruby
gem "normalize_digits"
```

Requires Ruby 3.3 or newer and Rails (ActiveModel) 8.0 or 8.1. Older Rubies
and Rails versions can use version 0.1.1.

## Usage

Call `normalize_digits` in the model. With no options it converts every
string attribute:

```ruby
class User < ApplicationRecord
  normalize_digits                                # every string attribute
  # normalize_digits only: :phone_number          # just these
  # normalize_digits only: %i[phone_number iban]
  # normalize_digits except: :notes               # all but these
end
```

`only:` and `except:` take a name or an array of names. Use one of them, not
both. Any other option raises `ArgumentError` when the class loads.

The conversion runs in a `before_validation` callback, so it happens on
`valid?`, `save` and `create`, and not when validation is skipped
(`save(validate: false)`, `update_column`, `insert_all`).

### What is converted

| Digits | Characters |
|---|---|
| Arabic-Indic | `٠١٢٣٤٥٦٧٨٩` |
| Extended Arabic-Indic (Persian, Urdu) | `۰۱۲۳۴۵۶۷۸۹` |

Only the digits change; the rest of the text is kept as it is, so mixed text
such as `"رقم ١٢٣ and ۴۵۶"` becomes `"رقم 123 and 456"`. Digits of other
scripts, such as Hindi (Devanagari) `०-९`, are left as they are.

### What is left alone

- Attributes whose name contains `password` (`password`,
  `password_confirmation`, `encrypted_password` ...).
- `nil` and values that are not strings.
- Attributes whose value has no foreign digit: they are not written to, so
  they do not show up as changed.

### Numeric attributes

Rails casts the value of an integer or decimal attribute when it is assigned,
before validation runs. Ruby reads `"٤٢"` as no number at all, so such an
attribute holds `0` by the time NormalizeDigits could see it. The gem only
fixes string attributes. If users type numbers into a numeric column, convert
the input before assigning it, for example in the controller:

```ruby
user.age = NormalizeDigits.convert(params[:user][:age])
```

### Models without ActiveRecord

Any ActiveModel model with validation callbacks works, including plain
`ActiveModel::Attributes` models and ActiveAttr models:

```ruby
class SignupForm
  include ActiveModel::Model
  include ActiveModel::Attributes
  include ActiveModel::Validations::Callbacks # provides before_validation

  attribute :phone_number, :string

  normalize_digits
end
```

### Converting a string directly

```ruby
NormalizeDigits.convert("Flat ٣, ۱۲ Main St") # => "Flat 3, 12 Main St"
NormalizeDigits.convert(42)                   # => 42 (not a string: returned as is)
```

The string you pass in is never changed. A string that is not UTF-8 is read
as UTF-8, and one whose bytes are not valid UTF-8 raises `ArgumentError`.

## Testing your models

The gem ships an RSpec matcher:

```ruby
require "normalize_digits/matchers"

RSpec.describe User do
  include NormalizeDigits::Matchers

  it { is_expected.to normalize_digits_for(:phone_number) }
  it { is_expected.not_to normalize_digits_for(:password) }
end
```

The matcher assigns foreign digits to the attribute, runs `valid?` and checks
the result, so the subject's attribute must already hold a string.

## Development

```shell
bin/setup             # install dependencies
bundle exec rspec     # run the specs
bundle exec rubocop   # check the style
```

To run the specs against one Rails version, use its gemfile:

```shell
BUNDLE_GEMFILE=gemfiles/activemodel-8.0.gemfile bundle install
BUNDLE_GEMFILE=gemfiles/activemodel-8.0.gemfile bundle exec rspec
```

CI runs the specs on Ruby 3.3, 3.4 and 4.0 with Rails 8.0 and 8.1, and
against Rails main.

## Contributing

Bug reports and pull requests are welcome at
https://github.com/aalyahya/normalize_digits. Please add a spec for any change
in behaviour and an entry in [CHANGELOG.md](CHANGELOG.md). Everyone taking
part is expected to follow the [code of conduct](CODE_OF_CONDUCT.md).

## License

Available as open source under the terms of the [MIT License](LICENSE.txt).
