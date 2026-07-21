# frozen_string_literal: true

require_relative "registry"

module WhyClasses
  # Decides which correctable offenses should actually be applied, given the
  # configuration and whether --fix-unsafe was requested. Detection ("is there a
  # corrector?") is separate from application ("should we run it?"): a rule can
  # report a rewrite as available while the plan declines to apply it.
  module CorrectionPlan
    module_function

    def applicable(offenses, configuration:, fix_unsafe: false)
      offenses.select { |offense| apply?(offense, configuration, fix_unsafe) }
    end

    def apply?(offense, configuration, fix_unsafe)
      return false if offense.corrector.nil?

      # No Enabled re-check here: offenses only exist for rules that were active
      # (see Registry.active), so a --only-forced rule can still autocorrect.
      tier = Registry.fetch(offense.rule_name).tier
      case tier
      when :suggested
        configuration.autocorrect?(offense.rule_name)
      when :unsafe
        fix_unsafe
      else
        false
      end
    end
  end
end
