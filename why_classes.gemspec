
# frozen_string_literal: true

require_relative "lib/why_classes/version"

Gem::Specification.new do |spec|
  spec.name        = "why-classes"
  spec.version     = WhyClasses::VERSION
  spec.authors     = ["Gabriel Quaresma"]
  spec.email       = ["gabriel.quaresma@codeminer42.com"]

  spec.summary     = "Detect over-use of classes in Ruby and refactor toward modules, Struct and Data."
  spec.description = <<~DESC
    why-classes is a linter and refactoring tool inspired by Dave Thomas's talk on the
    over-use of classes in Ruby. It scans a Ruby/Rails codebase (or a single file) for
    "class smells" -- stateless singleton-method classes, function buckets, invalid
    initial state, fat-base inheritance, and data buckets -- and reports each one with a
    concrete refactoring suggestion toward modules, composition, Struct or Data. The
    mechanically-safe refactorings (notably data bucket -> Struct/Data) can be applied
    automatically with --fix.
  DESC

  spec.homepage      = "https://github.com/gabriel-quaresma/why-classes"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir[
    "lib/**/*.rb",
    "config/**/*.yml",
    "exe/*",
    "README.md",
    "LICENSE.txt"
  ]
  spec.bindir      = "exe"
  spec.executables = ["why-classes"]
  spec.require_paths = ["lib"]

  # Prism is the parsing engine; parser supplies the AST node interface, source
  # buffer, ranges and the TreeRewriter used for autocorrection. We drive parser
  # through Prism::Translation::Parser so detection and rewriting share one
  # coordinate system.
  spec.add_dependency "parser", ">= 3.2"
  spec.add_dependency "prism", ">= 1.0"
end
