# frozen_string_literal: true

require "test_helper"

class NormalizeDigitsTest < Minitest::Test
  module MockAttributes
    def self.included(base)
      base.include ActiveAttr::BasicModel
      base.include ActiveAttr::TypecastedAttributes
      base.include ActiveAttr::Serialization
      base.include ActiveModel::Validations::Callbacks
      %i[a b c d e f g h access_token current_password].each { |name| base.attribute name }
    end
  end

  class EnglishizeAll
    include MockAttributes
    normalize_digits
  end

  class EnglishizeOnlyOne
    include MockAttributes
    normalize_digits only: :a
  end

  class EnglishizeOnlyTwo
    include MockAttributes
    normalize_digits only: %i[a b]
  end

  class EnglishizeExceptOne
    include MockAttributes
    normalize_digits except: :a
  end

  class EnglishizeExceptTwo
    include MockAttributes
    normalize_digits except: %i[a b]
  end

  def instance_for(klass)
    attrs = { a: "٩", b: " 1٦1 ", c: :val, d: "۰٠", e: "", f: 5, g: Time.now, h: nil, current_password: "١٢٣٤٥٦٧٨٩" }
    klass.new(attrs).tap(&:valid?)
  end

  def test_module_is_defined
    assert Object.const_defined?(:NormalizeDigits)
  end

  def test_has_a_version_number
    refute_nil NormalizeDigits::VERSION
  end

  def test_all_attrs_normalizes_strings
    record = instance_for(EnglishizeAll)

    %i[a b d e].each { |attr| assert_normalizes_digits(record, attr) }
  end

  def test_all_attrs_ignores_non_string_attributes
    record = instance_for(EnglishizeAll)

    %i[c f g h].each { |attr| refute_normalizes_digits(record, attr) }
  end

  def test_all_attrs_ignores_password_attributes
    refute_normalizes_digits(instance_for(EnglishizeAll), :current_password)
  end

  def test_only_one_attr
    assert_normalizes_digits(instance_for(EnglishizeOnlyOne), :a)
    refute_normalizes_digits(instance_for(EnglishizeOnlyOne), :b)
  end

  def test_only_two_attrs
    record = instance_for(EnglishizeOnlyTwo)

    assert_normalizes_digits(record, :a)
    assert_normalizes_digits(record, :b)
    refute_normalizes_digits(instance_for(EnglishizeOnlyTwo), :d)
  end

  def test_except_one_attr
    assert_normalizes_digits(instance_for(EnglishizeExceptOne), :b)
    refute_normalizes_digits(instance_for(EnglishizeExceptOne), :a)
  end

  def test_except_two_attrs
    assert_normalizes_digits(instance_for(EnglishizeExceptTwo), :d)

    record = instance_for(EnglishizeExceptTwo)
    refute_normalizes_digits(record, :a)
    refute_normalizes_digits(record, :b)
  end

  def test_invalid_options_raise_argument_error
    assert_raises(ArgumentError) do
      NormalizeDigits.validate_options(invalid_option: :x)
    end
  end
end
