# frozen_string_literal: true

require "normalize_digits/version"
require "active_model"

module ActiveModel::Validations::HelperMethods
  # Convert non-English digits from model fields to English.
  def normalize_digits(options = nil)
    NormalizeDigits.validate_options(options) unless options.nil? || options.keys.empty?

    before_validation do |record|
      NormalizeDigits.convert(record, options)
    end
  end
end

module NormalizeDigits
  VALID_OPTIONS = %i[only except].freeze
  EN_DIGITS = "0123456789"

  AR_DIGITS = "٠١٢٣٤٥٦٧٨٩"
  HI_DIGITS = "०१२३४५६७८९"
  UR_DIGITS = "۰۱۲۳۴۵۶۷۸۹"
  AVAILABLE_LANGUAGES = [AR_DIGITS, HI_DIGITS, UR_DIGITS].freeze
  FOREIGN_DIGITS = AVAILABLE_LANGUAGES.join.freeze
  ENGLISH_DIGITS_FOR_ALL = (EN_DIGITS * AVAILABLE_LANGUAGES.size).freeze
  FOREIGN_DIGIT = /[#{FOREIGN_DIGITS}]/

  def self.convert(record_or_attribute, options = nil)
    if record_or_attribute.respond_to?(:attributes)
      convert_record(record_or_attribute, options)
    elsif record_or_attribute.is_a?(String)
      convert_string(record_or_attribute)
    else
      record_or_attribute
    end
  end

  def self.convert_record(record, options = nil)
    attributes = narrow(record.attributes, options)

    attributes.each do |attr, value|
      # An ASCII-only string has no foreign digit and would convert to an equal
      # string, so it is skipped without being converted.
      next unless value.is_a?(String) && !value.ascii_only? && !attr.include?("password")

      converted = convert_string(value)
      write_attribute(record, attr, converted) unless converted == value
    end

    record
  end

  # Returns the string with foreign digits replaced by English ones. The
  # argument is never changed. The result is the argument itself when it is a
  # UTF-8 string with no foreign digit; a string in another encoding is read
  # as UTF-8 from a copy of it. Raises ArgumentError if the string's bytes are
  # not valid UTF-8.
  def self.convert_string(value)
    utf8 = value.encoding == Encoding::UTF_8
    return value if utf8 && value.ascii_only?

    value = value.dup.force_encoding(Encoding::UTF_8) unless utf8
    return value unless value.match?(FOREIGN_DIGIT)

    value.tr(FOREIGN_DIGITS, ENGLISH_DIGITS_FOR_ALL)
  end

  # ActiveRecord and ActiveAttr models write through `[]=`; a plain
  # ActiveModel::Attributes model has only the attribute's setter.
  def self.write_attribute(record, attr, value)
    if record.respond_to?(:[]=)
      record[attr] = value
    else
      record.public_send("#{attr}=", value)
    end
  end
  private_class_method :write_attribute

  # Necessary because Rails has removed the narrowing of attributes using :only
  # and :except on Base#attributes
  def self.narrow(attributes, options = {})
    return attributes if options.blank?

    if options[:except]
      except = options[:except]
      except = Array(except).map(&:to_s)
      attributes.except(*except)

    elsif options[:only]
      only = options[:only]
      only = Array(only).map(&:to_s)
      attributes.slice(*only)

    else
      attributes
    end
  end

  def self.validate_options(options)
    keys = options.keys
    invalid_options = (keys - VALID_OPTIONS)
    raise ArgumentError, "Options does not specify #{invalid_options.inspect}" unless invalid_options.empty?
  end
end
