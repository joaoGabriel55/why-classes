# frozen_string_literal: true

module WhyClasses
  # An immutable finding produced by a Rule.
  #
  # +corrector+ is nil for advice-only offenses, or a callable taking a
  # Parser::Source::TreeRewriter and queueing the edits that apply the
  # suggested refactoring.
  Offense = Data.define(
    :rule_name,
    :message,
    :suggestion,
    :path,
    :line,
    :column,
    :severity,
    :correctable,
    :corrector
  ) do
    def correctable?
      correctable && !corrector.nil?
    end

    # Sort key: by position within a file.
    def position
      [line, column]
    end
  end
end
