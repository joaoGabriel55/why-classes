# frozen_string_literal: true

require_relative "../rule"
require_relative "../correctors/polymorphic_function_corrector"

module WhyClasses
  module Rules
    # Decoupled polymorphism: an instance method that only reads a single field
    # could be a freestanding function that works on anything responding to that
    # field. Off by default -- it is a stylistic nudge and can be noisy.
    class SingleAttributeReader < Rule
      def self.description
        "Instance method that only reads one field -> consider a freestanding polymorphic function."
      end

      def self.tier
        :unsafe
      end

      def on_class(node)
        s = shape(node)
        return if s.name.nil?
        return if s.uses_metaprogramming?

        s.behavior_methods.each do |method|
          read = H.ivars_read(method)
          written = H.ivars_assigned(method)
          next unless written.empty?
          next unless read.size == 1

          field = read.first.to_s.delete_prefix("@")
          add_offense(
            method,
            message: "#{s.name}##{method.children[0]} only reads @#{field}; it isn't tied to #{s.name}.",
            suggestion: suggestion(method, field),
            corrector: build_corrector(node, s, method)
          )
        end
      end

      private

      def build_corrector(class_node, shape, method)
        return nil unless Correctors::PolymorphicFunctionCorrector.correctable?(shape, method)

        Correctors::PolymorphicFunctionCorrector.corrector(class_node, method, style: parameter_style)
      end

      def parameter_style
        rule_option("ParameterStyle", "entity").to_sym
      end

      def suggestion(method, field)
        name = method.children[0]
        if parameter_style == :attribute
          "A freestanding function is more flexible; pass the value directly:\n" \
            "    def #{name}(#{field})\n      # use #{field} instead of @#{field}\n    end"
        else
          "A freestanding function works on any object exposing `#{field}`:\n" \
            "    def #{name}(entity)\n      # use entity.#{field} instead of @#{field}\n    end"
        end
      end
    end
  end
end
