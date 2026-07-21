# frozen_string_literal: true

require_relative "../rule"

module WhyClasses
  module Rules
    # Thomas criticises inheriting from a fat base class purely to inject
    # behaviour (e.g. `< ActiveRecord::Base` pulls in hundreds of methods) rather
    # than to specialise. Advice-only: safe rewriting needs whole-program
    # knowledge of which inherited methods are actually used.
    class InheritanceForMixins < Rule
      def self.description
        "Inheriting a fat base class to inject methods -> include only the mixins you use."
      end

      def on_class(node)
        return unless rails?

        s = shape(node)
        return if s.name.nil?
        return unless s.superclass?

        mixins = configuration.mixin_suggestions_for(s.superclass)
        return if mixins.nil?

        add_offense(
          node,
          message: "#{s.name} < #{s.superclass} inherits a large surface just to gain behaviour.",
          suggestion: "If you only need part of it, include the specific mixins instead:\n" \
                      "    class #{s.name}\n" +
                      mixins.map { |m| "      include #{m}" }.join("\n") +
                      "\n    end\n  Inherit only when you are genuinely specialising #{s.superclass}."
        )
      end
    end
  end
end
