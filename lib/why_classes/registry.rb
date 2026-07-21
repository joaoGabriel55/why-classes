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
    def active(configuration:, only: nil, except: nil)
      selected = all
      selected = selected.select { |r| Array(only).include?(r.rule_name) } if only && !only.empty?
      selected = selected.reject { |r| Array(except).include?(r.rule_name) } if except && !except.empty?
      selected.select { |r| configuration.enabled?(r.rule_name) }
    end
  end
end
