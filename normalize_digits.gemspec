# frozen_string_literal: true

lib = File.expand_path("lib", __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require "normalize_digits/version"

Gem::Specification.new do |spec|
  spec.name = "normalize_digits"
  spec.version = NormalizeDigits::VERSION
  spec.authors = ["aalyahya"]
  spec.email = ["abdullah@alyahya.cc"]

  spec.summary = "Converts Arabic and Urdu digits in ActiveModel attributes to 0-9"
  spec.description = "An ActiveModel extension that converts Arabic-Indic (٠-٩) and Extended Arabic-Indic (۰-۹) digits to 0-9 " \
      "before validation. https://github.com/aalyahya/normalize_digits"
  spec.homepage = "https://github.com/aalyahya/normalize_digits"
  spec.license = "MIT"

  spec.metadata = {
    "source_code_uri" => spec.homepage,
    "changelog_uri" => "#{spec.homepage}/blob/main/CHANGELOG.md"
  }

  # Only the library and its documents go in the package: no tests, CI or
  # development files.
  spec.files = Dir.chdir(__dir__) do
    Dir["lib/**/*.rb", "CHANGELOG.md", "LICENSE.txt", "README.md"]
  end
  spec.require_paths = ["lib"]

  spec.add_runtime_dependency "activemodel", ">= 8.0", "< 9.0"
  spec.add_development_dependency "active_attr", "~> 0.17"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "minitest", "~> 6.0"
  spec.add_development_dependency "rubocop-rails-omakase", "~> 1.0"

  spec.required_ruby_version = ">= 3.3"
end
