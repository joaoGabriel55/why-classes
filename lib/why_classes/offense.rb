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
    # Whether a corrector is available (display marker). Stays true across cache
    # round-trips even though the non-serializable corrector proc is dropped;
    # actually applying an edit checks #corrector directly (see CorrectionPlan).
    def correctable?
      correctable
    end

    # Sort key: by position within a file.
    def position
      [line, column]
    end
  end
end
