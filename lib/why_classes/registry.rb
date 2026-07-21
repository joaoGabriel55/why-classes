# frozen_string_literal: true

module WhyClasses
  # Tracks every Rule subclass and resolves the active set from --only/--except
  # and the configuration.
  module Registry
    @rules = {}

    module_function

    def register(rule_class)
      @rules[rule_class.rule_name] = rule_class
    end

    def all
      @rules.values
    end

    def names
      @rules.keys
    end

    def fetch(name)
      @rules.fetch(name)
    end

    def known?(name)
      @rules.key?(name)
    end

    # Resolve the rule classes to run given config + CLI selection.
    #
    # An explicit --only forces the listed rules on even if they are disabled by
    # default/config (mirrors RuboCop's --only); otherwise the config's Enabled
    # flag decides.
    def active(configuration:, only: nil, except: nil)
      only = Array(only)
      except = Array(except)
      selected = all.reject { |r| except.include?(r.rule_name) }

      return selected.select { |r| only.include?(r.rule_name) } unless only.empty?

      selected.select { |r| configuration.enabled?(r.rule_name) }
    end
  end
end
