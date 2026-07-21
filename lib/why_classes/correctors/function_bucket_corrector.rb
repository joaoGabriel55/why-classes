# frozen_string_literal: true

require_relative "../ast/node_helpers"

module WhyClasses
  module Correctors
    # Rewrites a single-function "service object" class into a module function:
    #
    #   class CreateUser        =>   module CreateUser
    #     def call                     module_function
    #       ...
    #     end                          def call
    #   end                              ...
    #                                    end
    #                                  end
    #
    # Unsafe-tier: `CreateUser.new.call` call sites elsewhere would break.
    module FunctionBucketCorrector
      module_function

      def correctable?(shape)
        return false if shape.module?
        return false if shape.superclass?
        return false if shape.uses_metaprogramming?
        return false unless shape.initialize_method.nil?
        return false unless shape.singleton_methods.empty?

        shape.behavior_methods.size == 1
      end

      def corrector(class_node, method_node)
        lambda do |rewriter|
          rewriter.replace(class_node.location.keyword, "module")
          inner = " " * (class_node.location.keyword.column + 2)
          rewriter.insert_before(method_node.location.expression, "module_function\n\n#{inner}")
        end
      end
    end
  end
end
