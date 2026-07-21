# frozen_string_literal: true

module WhyClasses
  # Honours inline suppression comments:
  #   # why-classes:disable RuleA, RuleB      (whole file)
  #   # why-classes:disable-line RuleA        (that line only)
  # A bare `disable`/`disable-line` with no rule names (or `all`) suppresses
  # every rule.
  module DisableComments
    DIRECTIVE = /#\s*why-classes:disable(?<line>-line)?\s*(?<rules>[\w:,\s]*)$/

    Directives = Data.define(:file_rules, :line_rules) do
      def allow?(offense)
        return false if suppressed?(file_rules, offense.rule_name)

        !suppressed?(line_rules.fetch(offense.line, nil), offense.rule_name)
      end

      def suppressed?(set, rule_name)
        return false if set.nil?

        set.include?(:all) || set.include?(rule_name)
      end
    end

    module_function

    def parse(comments)
      file_rules = []
      line_rules = Hash.new { |h, k| h[k] = [] }

      comments.each do |comment|
        match = DIRECTIVE.match(comment.text)
        next unless match

        names = rule_names(match[:rules])
        if match[:line]
          line_rules[comment.location.line].concat(names)
        else
          file_rules.concat(names)
        end
      end

      Directives.new(file_rules: file_rules.uniq, line_rules: line_rules.transform_values(&:uniq))
    end

    def filter(offenses, comments)
      directives = parse(comments)
      offenses.select { |offense| directives.allow?(offense) }
    end

    def rule_names(raw)
      names = raw.to_s.split(/[,\s]+/).reject(&:empty?)
      return [:all] if names.empty? || names.include?("all")

      names
    end
  end
end
