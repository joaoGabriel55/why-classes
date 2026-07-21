# frozen_string_literal: true

module WhyClasses
  # A merged configuration (project .why-classes.yml over config/default.yml),
  # exposing per-rule lookups and Rails awareness.
  class Configuration
    attr_reader :raw

    def initialize(data)
      @data = data
      @raw = data
    end

    def all_rules
      @data.fetch("AllRules", {})
    end

    def rules
      @data.fetch("Rules", {})
    end

    def rails_config
      @data.fetch("Rails", {})
    end

    def include_globs
      all_rules.fetch("Include", ["**/*.rb"])
    end

    def exclude_globs
      all_rules.fetch("Exclude", [])
    end

    def rails?
      all_rules.fetch("Rails", true)
    end

    def enabled?(rule_name)
      rule_config(rule_name).fetch("Enabled", true)
    end

    def autocorrect?(rule_name)
      rule_config(rule_name).fetch("Autocorrect", false)
    end

    def rule_option(rule_name, key, default = nil)
      rule_config(rule_name).fetch(key, default)
    end

    def rule_config(rule_name)
      rules.fetch(rule_name, {})
    end

    def framework_base_classes
      rails_config.fetch("FrameworkBaseClasses", [])
    end

    def framework_base_class?(const_path)
      return false if const_path.nil?

      framework_base_classes.include?(const_path)
    end

    def mixin_suggestions_for(const_path)
      rails_config.fetch("MixinSuggestions", {}).fetch(const_path, nil)
    end
  end
end
