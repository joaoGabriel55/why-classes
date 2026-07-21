# frozen_string_literal: true

require "parser/source/tree_rewriter"
require_relative "parser"

module WhyClasses
  # Applies correctable offenses to a file's source via Parser::Source::TreeRewriter,
  # which shares the coordinate system used for detection. Every rewrite is
  # re-parsed as a fail-safe: if the result no longer parses, it is discarded and
  # the original source is kept (the offense is still reported as advice).
  module Correction
    Result = Data.define(:source, :applied)

    module_function

    def apply(source_file, correctable_offenses)
      return Result.new(source: source_file.source, applied: 0) if correctable_offenses.empty?

      rewriter = ::Parser::Source::TreeRewriter.new(source_file.buffer)
      applied = 0
      correctable_offenses.each do |offense|
        offense.corrector.call(rewriter)
        applied += 1
      rescue ::Parser::ClobberingError
        # Overlapping edit -- skip this one, keep the rest.
        next
      end

      new_source = rewriter.process
      return Result.new(source: source_file.source, applied: 0) unless reparses?(new_source, source_file.path)

      Result.new(source: new_source, applied: applied)
    rescue ::Parser::ClobberingError
      Result.new(source: source_file.source, applied: 0)
    end

    # Strict validation: the detection parser is intentionally error-tolerant,
    # so use native Prism (which reports errors) to reject any rewrite that
    # produced syntactically invalid Ruby.
    def reparses?(source, _path)
      ::Prism.parse(source).success?
    end
  end
end
