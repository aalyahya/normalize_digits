# frozen_string_literal: true

require "test_helper"

class ConvertStringTest < Minitest::Test
  INPUTS = {
    "a string from Symbol#to_s" => -> { :en.to_s },
    # eval'd code has no `frozen_string_literal: true`, so Ruby 4.0
    # "chills" this literal: changing it warns.
    "a chilled string literal" => -> { eval('"رقم ١٢٣"') }, # rubocop:disable Security/Eval
    "a frozen string" => -> { "رقم ١٢٣".freeze },
    "a mutable string" => -> { +"رقم ١٢٣" }
  }.freeze

  INPUTS.each do |kind, build|
    define_method("test_emits_no_will_be_frozen_warning_given_#{kind}") do
      input = build.call

      warnings = warnings_during { NormalizeDigits.convert_string(input) }

      assert_empty warnings.grep(/will be frozen/)
    end

    define_method("test_leaves_content_and_encoding_unchanged_given_#{kind}") do
      input = build.call
      content = input.b
      encoding = input.encoding
      frozen = input.frozen?

      NormalizeDigits.convert_string(input)

      assert_equal content, input.b
      assert_equal encoding, input.encoding
      assert_equal frozen, input.frozen?
    end
  end

  def test_returns_a_new_string_when_it_converts_digits
    input = +"١٢٣"

    refute_same input, NormalizeDigits.convert_string(input)
  end

  def test_returns_the_argument_itself_when_a_utf8_string_has_no_foreign_digit
    [ +"0555 Ali", "عبدالله".freeze ].each do |input|
      assert_same input, NormalizeDigits.convert_string(input)
    end
  end

  def test_converts_arabic_and_urdu_digits
    assert_equal "0123456789", NormalizeDigits.convert_string("٠١٢٣٤٥٦٧٨٩")
    assert_equal "0123456789", NormalizeDigits.convert_string("۰۱۲۳۴۵۶۷۸۹")
  end

  def test_converts_digits_in_mixed_text_and_leaves_the_rest_alone
    assert_equal "رقم 123 and 456", NormalizeDigits.convert_string("رقم ١٢٣ and ۴۵۶")
    assert_equal "a0b0c 7", NormalizeDigits.convert_string("a٠b۰c 7")
  end

  def test_leaves_hindi_digits_unchanged
    input = "फ़ोन ०१२३४५६७८९"

    assert_same input, NormalizeDigits.convert_string(input)
    assert_equal "3 and ३", NormalizeDigits.convert_string("٣ and ३")
  end

  def test_returns_a_utf8_copy_of_a_string_tagged_with_another_encoding
    input = "رقم ١٢٣".b

    result = NormalizeDigits.convert_string(input)

    assert_equal "رقم 123", result
    assert_equal Encoding::UTF_8, result.encoding
    assert_equal Encoding::BINARY, input.encoding
  end

  # Pins down the behaviour of 0.1.1 and earlier: a string whose bytes are
  # not valid UTF-8 (after tagging it as UTF-8) makes String#tr raise, even
  # when it holds no foreign digit.
  {
    "a UTF-8 string with a digit" => -> { (+"\xFF ١").force_encoding(Encoding::UTF_8) },
    "a UTF-8 string without a digit" => -> { (+"\xFFab").force_encoding(Encoding::UTF_8) },
    "a binary string" => -> { "\xFF \xD9\xA1".b },
    "an ISO-8859-1 string" => -> { (+"caf\xE9").force_encoding(Encoding::ISO_8859_1) }
  }.each do |kind, build|
    define_method("test_raises_argument_error_for_invalid_bytes_in_#{kind}") do
      input = build.call
      content = input.b
      encoding = input.encoding

      error = assert_raises(ArgumentError) { NormalizeDigits.convert_string(input) }

      assert_match(/invalid byte sequence in UTF-8/, error.message)
      assert_equal content, input.b
      assert_equal encoding, input.encoding
    end
  end
end

class ConvertTest < Minitest::Test
  def test_returns_values_that_are_not_strings_unchanged
    now = Time.now

    assert_nil NormalizeDigits.convert(nil)
    assert_equal 5, NormalizeDigits.convert(5)
    assert_in_delta 1.5, NormalizeDigits.convert(1.5)
    assert_equal :val, NormalizeDigits.convert(:val)
    assert_same now, NormalizeDigits.convert(now)
  end
end

# ActiveRecord and ActiveAttr models are written through `[]=`; a plain
# ActiveModel::Attributes model only through its setters.
module DirtyRecordTests
  def model
    with_bracket_writer = bracket_writer?
    Class.new do
      include ActiveModel::Model
      include ActiveModel::Attributes
      include ActiveModel::Dirty
      include ActiveModel::Validations::Callbacks

      def self.name
        "DirtyRecord"
      end

      attribute :name
      attribute :phone
      attribute :locale
      attribute :count
      attribute :password

      normalize_digits

      if with_bracket_writer
        # Like ActiveRecord's.
        def []=(attr, value)
          public_send("#{attr}=", value)
        end
      end
    end
  end

  def saved_record(**attrs)
    model.new(**attrs).tap(&:changes_applied)
  end

  def test_has_the_expected_writer
    assert_equal bracket_writer?, model.new.respond_to?(:[]=)
  end

  def test_emits_no_will_be_frozen_warning_while_validating
    record = saved_record(name: eval('"Ali"'), phone: "٠٥٥", locale: :en.to_s) # rubocop:disable Security/Eval

    warnings = warnings_during { record.valid? }

    assert_empty warnings.grep(/will be frozen/)
  end

  def test_does_not_write_or_mark_changed_attributes_without_foreign_digits
    record = saved_record(name: +"علي", phone: +"0555", locale: :en.to_s, count: 3)
    written = []
    %i[[]= name= phone= locale=].each do |writer|
      record.define_singleton_method(writer) { |*args| written << writer; super(*args) }
    end

    record.valid?

    assert_empty written
    refute_predicate record, :changed?
  end

  def test_writes_and_marks_changed_only_the_attributes_with_foreign_digits
    record = saved_record(name: +"Ali", phone: +"٠٥٥ ۴ ۷")

    record.valid?

    assert_equal "055 4 7", record.phone
    assert_equal [ "phone" ], record.changed
  end

  def test_leaves_nil_numbers_and_password_attributes_alone
    record = saved_record(name: nil, count: 5, password: "١٢٣")

    record.valid?

    assert_nil record.name
    assert_equal 5, record.count
    assert_equal "١٢٣", record.password
    refute_predicate record, :changed?
  end

  def test_still_tags_a_binary_attribute_holding_utf8_text_as_utf8
    record = saved_record(name: "علي".b)

    record.valid?

    assert_equal "علي", record.name
    assert_equal Encoding::UTF_8, record.name.encoding
  end
end

class BracketWriterRecordTest < Minitest::Test
  include DirtyRecordTests

  def bracket_writer? = true
end

class PlainAttributesRecordTest < Minitest::Test
  include DirtyRecordTests

  def bracket_writer? = false
end
