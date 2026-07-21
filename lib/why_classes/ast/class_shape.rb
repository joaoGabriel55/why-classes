# frozen_string_literal: true

require_relative "node_helpers"

module WhyClasses
  module AST
    # A computed-once summary of a single class (or module) node. Rules read a
    # ClassShape instead of re-walking the AST.
    class ClassShape
      H = NodeHelpers

      attr_reader :node

      def initialize(node)
        @node = node
      end

      def module?
        node.type == :module
      end

      def name
        @name ||= H.class_name(node)
      end

      def superclass
        return nil if module?

        @superclass ||= H.superclass_path(node)
      end

      def superclass?
        !superclass.nil?
      end

      def instance_methods
        @instance_methods ||= H.instance_methods(node)
      end

      def instance_method_names
        instance_methods.map { |m| m.children[0] }
      end

      def singleton_methods
        @singleton_methods ||= H.singleton_methods(node)
      end

      def singleton_method_names
        singleton_methods.map { |m| m.children[1] || m.children[0] }
      end

      def initialize_method
        @initialize_method ||= H.initialize_method(node)
      end

      def attr_macros
        @attr_macros ||= H.attr_macros(node)
      end

      def attr_fields
        @attr_fields ||= H.attr_fields(node)
      end

      # Body statements that are neither method defs, attr macros, nor bare
      # comments -- e.g. constants, includes, other macro calls.
      def other_statements
        @other_statements ||= begin
          skip = instance_methods + singleton_methods
          H.body_statements(H.class_body(node)).reject do |s|
            skip.include?(s) ||
              (H.node?(s) && s.type == :send && %i[attr_reader attr_writer attr_accessor].include?(s.children[1]))
          end.select { |s| H.node?(s) }
        end
      end

      def uses_metaprogramming?
        return @meta if defined?(@meta)

        @meta = H.uses_metaprogramming?(node)
      end

      def instance_variables_written
        @ivw ||= H.ivars_assigned(node)
      end

      def instance_variables_read
        @ivr ||= H.ivars_read(node)
      end

      # Instance methods other than initialize.
      def behavior_methods
        instance_methods.reject { |m| m.children[0] == :initialize }
      end

      # A class "has state" if it stores instance variables that are not merely
      # the constructor writing attr-backed fields.
      def stateful?
        !instance_variables_written.empty? || !instance_variables_read.empty?
      end

      def location
        node.location
      end
    end
  end
end
