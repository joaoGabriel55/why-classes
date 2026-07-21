# frozen_string_literal: true

require_relative "../ast/node_helpers"

module WhyClasses
  module Correctors
    # Decides whether a data-bucket class can be mechanically rewritten to a
    # Struct/Data one-liner, and generates the replacement source.
    #
    # Conservative by design: anything it is unsure about is reported as
    # advice-only (analysis returns nil) rather than rewritten incorrectly.
    module DataBucketCorrector
      H = AST::NodeHelpers

      Analysis = Data.define(:fields, :kind, :keyword) do
        def replacement(name)
          list = fields.map { |f| ":#{f}" }.join(", ")
          case kind
          when :data
            "#{name} = Data.define(#{list})"
          when :struct
            keyword ? "#{name} = Struct.new(#{list}, keyword_init: true)" : "#{name} = Struct.new(#{list})"
          end
        end
      end

      module_function

      # Returns an Analysis when the class is a safely-convertible data bucket,
      # else nil (caller downgrades to advice-only).
      def analyze(shape, prefer_data:)
        return nil unless viable?(shape)

        fields = fields_for(shape)
        return nil if fields.empty?

        init = shape.initialize_method
        # attr fields must be covered by the constructor's parameters.
        return nil unless shape.attr_fields.all? { |f| fields.include?(f) }

        keyword = init ? H.keyword_params?(init.children[1]) : false
        Analysis.new(fields: fields, kind: kind_for(shape, prefer_data), keyword: keyword)
      end

      # The structural preconditions for treating a class as a pure data bucket.
      def viable?(shape)
        return false if shape.module?
        return false if shape.uses_metaprogramming?
        return false unless superclass_ok?(shape)
        return false unless shape.behavior_methods.empty?
        return false unless shape.singleton_methods.empty?
        return false unless shape.other_statements.empty?

        init = shape.initialize_method
        # No initialize: a bare attr_* container still qualifies.
        return !shape.attr_fields.empty? if init.nil?

        H.initialize_only_assigns_params?(shape.node)
      end

      def superclass_ok?(shape)
        shape.superclass.nil? || shape.superclass == "Object"
      end

      def fields_for(shape)
        init = shape.initialize_method
        init ? H.param_names(init.children[1]) : shape.attr_fields
      end

      # attr_accessor/attr_writer imply mutation -> Struct; otherwise Data.
      def kind_for(shape, prefer_data)
        writable = !(shape.attr_macros[:attr_writer] + shape.attr_macros[:attr_accessor]).empty?
        return :struct if writable && !prefer_data

        :data
      end
    end
  end
end
