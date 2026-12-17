# frozen_string_literal: true

require "bundler/setup"
require "normalize_digits"
require "active_attr"
require "minitest/autorun"

module NormalizeDigits
  module TestHelpers
    # Collects the warnings Ruby emits while the block runs, with deprecation
    # warnings (where "will be frozen in the future" belongs) switched on.
    def warnings_during
      collected = []
      deprecated = Warning[:deprecated]
      Warning[:deprecated] = true
      original_warn = Warning.method(:warn)
      Warning.singleton_class.define_method(:warn) { |message, **| collected << message }
      yield
      collected
    ensure
      Warning.singleton_class.define_method(:warn, original_warn)
      Warning[:deprecated] = deprecated
    end

    # Assigns foreign digits to the attribute, validates, and reports whether
    # they came back as English digits. The attribute must hold a string.
    def normalizes_digits?(record, attribute)
      return false unless record.public_send(attribute).is_a?(String)

      record.public_send("#{attribute}=", "۰٠")
      record.valid?
      record.public_send(attribute) == "00"
    end

    def assert_normalizes_digits(record, attribute)
      assert normalizes_digits?(record, attribute), "Expected #{attribute} to be normalized, but it was not"
    end

    def refute_normalizes_digits(record, attribute)
      refute normalizes_digits?(record, attribute), "Expected #{attribute} to be left alone, but it was normalized"
    end
  end
end

Minitest::Test.include NormalizeDigits::TestHelpers
