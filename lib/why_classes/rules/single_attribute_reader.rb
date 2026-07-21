# frozen_string_literal: true

require_relative "../rule"

module WhyClasses
  module Rules
    # Decoupled polymorphism: an instance method that only reads a single field
    # could be a freestanding function that works on anything responding to that
    # field. Off by default -- it is a stylistic nudge and can be noisy.
    class SingleAttributeReader < Rule
      def self.description
        "Instance method that only reads one field -> consider a freestanding polymorphic function."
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
            suggestion: "A freestanding function is more flexible and works on any object " \
                        "exposing `#{field}`:\n" \
                        "    def #{method.children[0]}(#{field})\n      # use #{field} directly\n    end"
          )
        end
      end
    end
  end
end
