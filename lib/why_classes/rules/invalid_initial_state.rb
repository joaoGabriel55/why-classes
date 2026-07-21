# frozen_string_literal: true

require_relative "../rule"

module WhyClasses
  module Rules
    # A red-flag pattern: initialize leaves a field nil, so the object is invalid
    # until a setter is called after `.new`. A signal the "object" is really a
    # sequence of function calls in disguise.
    class InvalidInitialState < Rule
      def self.description
        "Object constructed in an invalid state (initialize sets a field to nil, needs a setter first)."
      end

      def on_class(node)
        s = shape(node)
        return if s.name.nil?

        init = s.initialize_method
        return if init.nil?

        writers = s.attr_macros[:attr_writer] + s.attr_macros[:attr_accessor]
        nils = nil_assigned_ivars(init)
        return if nils.empty?

        nils.each do |ivar|
          field = ivar.to_s.delete_prefix("@").to_sym
          next unless writers.include?(field)
          next unless field_read_in_behavior?(s, ivar)

          add_offense(
            node,
            message: "#{s.name}#initialize sets #{ivar} = nil and exposes a setter, so a " \
                     "#{s.name} is invalid until `#{field}=` is called.",
            suggestion: "Require #{field} up front instead:\n" \
                        "    def initialize(#{field})\n      @#{field} = #{field}\n    end\n" \
                        "  or drop the object entirely and pass #{field} to a module function."
          )
        end
      end

      private

      def nil_assigned_ivars(init)
        H.body_statements(init.children[2]).select do |stmt|
          H.node?(stmt) && stmt.type == :ivasgn &&
            (val = stmt.children[1]) && H.node?(val) && val.type == :nil
        end.map { |stmt| stmt.children[0] }
      end

      def field_read_in_behavior?(s, ivar)
        s.behavior_methods.any? { |m| H.ivars_read(m).include?(ivar) }
      end
    end
  end
end
