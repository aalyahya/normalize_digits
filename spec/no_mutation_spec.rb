# frozen_string_literal: true

RSpec.describe NormalizeDigits do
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

  describe ".convert_string" do
    describe "never changes its argument" do
      {
        "a string from Symbol#to_s" => -> { :en.to_s },
        # eval'd code has no `frozen_string_literal: true`, so Ruby 4.0
        # "chills" this literal: changing it warns.
        "a chilled string literal" => -> { eval('"رقم ١٢٣"') }, # rubocop:disable Security/Eval
        "a frozen string" => -> { "رقم ١٢٣".freeze },
        "a mutable string" => -> { +"رقم ١٢٣" }
      }.each do |kind, build|
        context "given #{kind}" do
          let(:input) { build.call }

          it "emits no 'will be frozen' warning" do
            warnings = warnings_during { described_class.convert_string(input) }

            expect(warnings.grep(/will be frozen/)).to be_empty
          end

          it "leaves the content and encoding of the input unchanged" do
            content = input.b
            encoding = input.encoding
            frozen = input.frozen?

            expect { described_class.convert_string(input) }.not_to raise_error
            expect(input.b).to eq(content)
            expect(input.encoding).to eq(encoding)
            expect(input.frozen?).to eq(frozen)
          end
        end
      end

      it "returns a new string when it converts digits" do
        input = +"١٢٣"

        expect(described_class.convert_string(input)).not_to be(input)
      end

      it "returns the argument itself when a UTF-8 string has no foreign digit" do
        [ +"0555 Ali", "عبدالله".freeze ].each do |input|
          expect(described_class.convert_string(input)).to be(input)
        end
      end
    end

    it "converts Arabic and Urdu digits" do
      expect(described_class.convert_string("٠١٢٣٤٥٦٧٨٩")).to eq("0123456789")
      expect(described_class.convert_string("۰۱۲۳۴۵۶۷۸۹")).to eq("0123456789")
    end

    it "converts digits in mixed text and leaves the rest alone" do
      expect(described_class.convert_string("رقم ١٢٣ and ۴۵۶")).to eq("رقم 123 and 456")
      expect(described_class.convert_string("a٠b۰c 7")).to eq("a0b0c 7")
    end

    it "leaves Hindi (Devanagari) digits unchanged" do
      input = "फ़ोन ०१२३४५६७८९"

      expect(described_class.convert_string(input)).to be(input)
      expect(described_class.convert_string("٣ and ३")).to eq("3 and ३")
    end

    it "returns a UTF-8 copy of a string tagged with another encoding" do
      input = "رقم ١٢٣".b

      result = described_class.convert_string(input)

      expect(result).to eq("رقم 123")
      expect(result.encoding).to eq(Encoding::UTF_8)
      expect(input.encoding).to eq(Encoding::BINARY)
    end

    # Pins down the behaviour of 0.1.1 and earlier: a string whose bytes are
    # not valid UTF-8 (after tagging it as UTF-8) makes String#tr raise, even
    # when it holds no foreign digit.
    describe "with bytes that are not valid UTF-8" do
      [
        [ "a UTF-8 string with a digit", -> { (+"\xFF ١").force_encoding(Encoding::UTF_8) } ],
        [ "a UTF-8 string without a digit", -> { (+"\xFFab").force_encoding(Encoding::UTF_8) } ],
        [ "a binary string", -> { "\xFF \xD9\xA1".b } ],
        [ "an ISO-8859-1 string", -> { (+"caf\xE9").force_encoding(Encoding::ISO_8859_1) } ]
      ].each do |kind, build|
        it "raises ArgumentError for #{kind} and leaves it unchanged" do
          input = build.call
          content = input.b
          encoding = input.encoding

          expect { described_class.convert_string(input) }
            .to raise_error(ArgumentError, /invalid byte sequence in UTF-8/)
          expect(input.b).to eq(content)
          expect(input.encoding).to eq(encoding)
        end
      end
    end
  end

  describe ".convert" do
    it "returns values that are not strings unchanged" do
      now = Time.now

      expect(described_class.convert(nil)).to be_nil
      expect(described_class.convert(5)).to eq(5)
      expect(described_class.convert(1.5)).to eq(1.5)
      expect(described_class.convert(:val)).to eq(:val)
      expect(described_class.convert(now)).to be(now)
    end
  end

  # ActiveRecord and ActiveAttr models are written through `[]=`; a plain
  # ActiveModel::Attributes model only through its setters.
  {
    "a record written through []=" => true,
    "a plain ActiveModel::Attributes record" => false
  }.each do |kind, bracket_writer|
  describe "on #{kind}" do
    let(:writer) { bracket_writer ? :[]= : :phone= }
    let(:model) do
      with_bracket_writer = bracket_writer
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

    it "has the expected writer" do
      expect(model.new.respond_to?(:[]=)).to eq(bracket_writer)
    end

    def saved_record(**attrs)
      model.new(**attrs).tap(&:changes_applied)
    end

    it "emits no 'will be frozen' warning while validating" do
      record = saved_record(name: eval('"Ali"'), phone: "٠٥٥", locale: :en.to_s) # rubocop:disable Security/Eval

      warnings = warnings_during { record.valid? }

      expect(warnings.grep(/will be frozen/)).to be_empty
    end

    it "does not write or mark changed attributes without foreign digits" do
      record = saved_record(name: +"علي", phone: +"0555", locale: :en.to_s, count: 3)
      expect(record).not_to receive(:[]=)
      expect(record).not_to receive(:name=)
      expect(record).not_to receive(:phone=)
      expect(record).not_to receive(:locale=)

      record.valid?

      expect(record).not_to be_changed
    end

    it "writes and marks changed only the attributes with foreign digits" do
      record = saved_record(name: +"Ali", phone: +"٠٥٥ ۴ ۷")

      record.valid?

      expect(record.phone).to eq("055 4 7")
      expect(record.changed).to eq([ "phone" ])
    end

    it "leaves nil, numbers and password attributes alone" do
      record = saved_record(name: nil, count: 5, password: "١٢٣")

      record.valid?

      expect(record.name).to be_nil
      expect(record.count).to eq(5)
      expect(record.password).to eq("١٢٣")
      expect(record).not_to be_changed
    end

    it "still tags a binary attribute holding UTF-8 text as UTF-8" do
      record = saved_record(name: "علي".b)

      record.valid?

      expect(record.name).to eq("علي")
      expect(record.name.encoding).to eq(Encoding::UTF_8)
    end
  end
  end
end
