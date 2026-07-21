# frozen_string_literal: true

require_relative "../rule"
require_relative "../correctors/function_bucket_corrector"

module WhyClasses
  module Rules
    # Rule 2 (summary): "If it's named after a design pattern, it's probably a
    # workaround for a less flexible language." The classic service object -- a
    # class with a single `call`/`perform`/`run` instance method and no state --
    # is a bucket for a function.
    class FunctionBucket < Rule
      def self.description
        "Class with a single call/perform/run method and no state -> use a module function."
      end

      def self.tier
        :unsafe
      end

      def on_class(node)
        s = shape(node)
        return if s.name.nil?
        return if configuration.framework_base_class?(s.superclass)
        return if s.superclass? # framework/base subclasses handled above; other inheritance is separate
        return unless function_bucket?(s)

        method_node = s.behavior_methods.first
        method = method_node.children[0]
        corrector =
          if Correctors::FunctionBucketCorrector.correctable?(s)
            Correctors::FunctionBucketCorrector.corrector(node, method_node)
          end

        add_offense(
          node,
          message: "#{s.name} is a bucket for a single function (`##{method}`) with no state.",
          suggestion: "Prefer a module function or a plain method:\n" \
                      "    module #{s.name}\n      module_function\n\n" \
                      "      def #{method}(...)\n        ...\n      end\n    end\n" \
                      "  Callers become `#{s.name}.#{method}(...)` with no throwaway instance.",
          corrector: corrector
        )
      end

      private

      def function_bucket?(s)
        return false if s.uses_metaprogramming?

        behavior = s.behavior_methods
        return false unless behavior.size == 1
        return false unless method_names.include?(behavior.first.children[0])
        return false unless s.singleton_methods.empty?
        return false unless s.attr_fields.empty?

        # No real state: either no initialize, or an initialize that only stashes
        # collaborators (still a smell, but we require truly stateless here).
        s.initialize_method.nil?
      end

      def method_names
        Array(rule_option("MethodNames", %w[call perform run execute])).map(&:to_sym)
      end
    end
  end
end
