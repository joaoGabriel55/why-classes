# frozen_string_literal: true

require_relative "../rule"
require_relative "../correctors/stateless_module_corrector"

module WhyClasses
  module Rules
    # Rule 3 (summary): "If it has no state, it should not be a class." A class
    # whose body is only `self.` methods is a namespace for functions, not an
    # object factory -- it should be a module.
    class StatelessSingletonMethods < Rule
      def self.description
        "Class with only class methods and no state -> use a module with `extend self`."
      end

      def self.tier
        :unsafe
      end

      def on_class(node)
        s = shape(node)
        return if s.name.nil?
        return if s.superclass? # inheritance is a separate concern (see InheritanceForMixins)
        return if configuration.framework_base_class?(s.superclass)
        return unless only_singleton_methods?(s)

        corrector =
          if Correctors::StatelessModuleCorrector.correctable?(s)
            Correctors::StatelessModuleCorrector.corrector(node)
          end

        add_offense(
          node,
          message: "#{s.name} has only class methods and no state; it's a bucket of functions, " \
                   "not an object factory.",
          suggestion: "Make it a module and expose the methods with `extend self`:\n" \
                      "    module #{s.name}\n      def #{example_method(s)}(...)\n        ...\n      end\n\n" \
                      "      private\n      # helper methods here are now genuinely private\n\n" \
                      "      extend self\n    end",
          corrector: corrector
        )
      end

      private

      def only_singleton_methods?(s)
        return false if s.singleton_methods.empty?
        return false unless s.instance_methods.empty?
        return false unless s.attr_fields.empty?
        return false if s.uses_metaprogramming?

        # Allow only constants and `class << self` blocks as other statements.
        s.other_statements.all? { |n| %i[casgn sclass].include?(n.type) }
      end

      def example_method(s)
        s.singleton_method_names.first || "call"
      end
    end
  end
end
