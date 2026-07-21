# frozen_string_literal: true

module WhyClasses
  module AST
    # Predicates over the parser-gem AST. Every helper operates on the *direct*
    # body of a class/module node and never recurses into nested classes, so a
    # rule handling an outer class does not accidentally analyse an inner one.
    module NodeHelpers
      module_function

      Node = ::Parser::AST::Node

      def node?(obj)
        obj.is_a?(Node)
      end

      # The list of top-level statements in a class/module/def body.
      def body_statements(body)
        return [] if body.nil?
        return body.children if body.type == :begin

        [body]
      end

      # Body node of a :class (children[2]) or :module (children[1]).
      def class_body(class_node)
        class_node.type == :module ? class_node.children[1] : class_node.children[2]
      end

      # "Foo::Bar" for a const node, else nil.
      def const_path(const_node)
        return nil unless node?(const_node) && const_node.type == :const

        scope, name = const_node.children
        scope.nil? ? name.to_s : "#{const_path(scope)}::#{name}"
      end

      def class_name(class_node)
        const_path(class_node.children[0])
      end

      # Superclass const path for a :class node, or nil.
      def superclass_path(class_node)
        return nil unless class_node.type == :class

        const_path(class_node.children[1])
      end

      # Instance method definitions declared directly in the body (:def).
      def instance_methods(class_node)
        body_statements(class_body(class_node)).select { |n| node?(n) && n.type == :def }
      end

      # Singleton methods: `def self.foo` (:defs) plus methods inside
      # `class << self` (:sclass) blocks.
      def singleton_methods(class_node)
        stmts = body_statements(class_body(class_node))
        defs = stmts.select { |n| node?(n) && n.type == :defs }
        sclass_defs = stmts.select { |n| node?(n) && n.type == :sclass }
                           .flat_map { |sc| body_statements(sc.children[1]) }
                           .select { |n| node?(n) && n.type == :def }
        defs + sclass_defs
      end

      # attr_reader/attr_writer/attr_accessor macro calls -> flat list of field
      # symbols keyed by macro name.
      def attr_macros(class_node)
        result = { attr_reader: [], attr_writer: [], attr_accessor: [] }
        body_statements(class_body(class_node)).each do |stmt|
          next unless node?(stmt) && stmt.type == :send && stmt.children[0].nil?

          macro = stmt.children[1]
          next unless result.key?(macro)

          fields = stmt.children[2..].select { |a| node?(a) && a.type == :sym }.map { |a| a.children[0] }
          result[macro].concat(fields)
        end
        result
      end

      # All field symbols exposed by any attr_* macro.
      def attr_fields(class_node)
        attr_macros(class_node).values.flatten.uniq
      end

      # Instance variables assigned anywhere in the subtree.
      def ivars_assigned(node)
        collect(node) { |n| n.type == :ivasgn }.map { |n| n.children[0] }.uniq
      end

      # Instance variables read anywhere in the subtree.
      def ivars_read(node)
        collect(node) { |n| n.type == :ivar }.map { |n| n.children[0] }.uniq
      end

      # Names of `def initialize` in the body.
      def initialize_method(class_node)
        instance_methods(class_node).find { |m| m.children[0] == :initialize }
      end

      # True when initialize only assigns instance variables straight from its
      # own parameters (no logic, no defaults, no computed values).
      def initialize_only_assigns_params?(class_node)
        init = initialize_method(class_node)
        return false unless init

        params = param_names(init.children[1])
        # No default values / splats / blocks allowed.
        return false unless simple_params?(init.children[1])

        assignments = body_statements(init.children[2])
        return false if assignments.empty?

        assignments.all? do |stmt|
          node?(stmt) && stmt.type == :ivasgn &&
            (value = stmt.children[1]) &&
            value.type == :lvar &&
            params.include?(value.children[0])
        end
      end

      # Parameter names of an :args node.
      def param_names(args_node)
        return [] unless node?(args_node)

        args_node.children.map { |a| a.children[0] }
      end

      # True when every parameter is a plain required positional (:arg) or
      # required keyword (:kwarg) -- no defaults, splats, or blocks.
      def simple_params?(args_node)
        return true if args_node.nil?

        args_node.children.all? { |a| node?(a) && %i[arg kwarg].include?(a.type) }
      end

      # True when all parameters are keyword arguments.
      def keyword_params?(args_node)
        return false if args_node.nil? || args_node.children.empty?

        args_node.children.all? { |a| node?(a) && %i[kwarg kwoptarg].include?(a.type) }
      end

      METAPROGRAMMING_SENDS = %i[
        define_method define_singleton_method instance_variable_set
        instance_variable_get method_missing respond_to_missing?
        class_eval instance_eval module_eval const_set
        attr define_attribute_methods
      ].freeze

      # Static analysis is unreliable in the presence of metaprogramming, so any
      # rule that would rewrite code must bail to advice-only when this is true.
      def uses_metaprogramming?(class_node)
        collect(class_node) do |n|
          (n.type == :send && METAPROGRAMMING_SENDS.include?(n.children[1])) ||
            n.type == :def && %i[method_missing respond_to_missing?].include?(n.children[0])
        end.any?
      end

      # Recursively collect nodes matching the block. By default the walk stays
      # within the current type definition: it descends into method bodies
      # (def/defs) and `class << self` (sclass) but not into *nested* class or
      # module definitions, so a class's analysis never bleeds into an inner one.
      def collect(node, cross_scopes: false, &block)
        found = []
        walk_local(node, cross_scopes, found, &block)
        found
      end

      NESTED_SCOPE_TYPES = %i[class module].freeze

      def walk_local(node, cross_scopes, found, &block)
        return unless node?(node)

        found << node if block.call(node)
        node.children.each do |child|
          next unless node?(child)
          next if !cross_scopes && NESTED_SCOPE_TYPES.include?(child.type)

          walk_local(child, cross_scopes, found, &block)
        end
      end
      private_class_method :walk_local
    end
  end
end
