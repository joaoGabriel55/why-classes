# frozen_string_literal: true

require_relative "../rule"
require_relative "../correctors/data_bucket_corrector"

module WhyClasses
  module Rules
    # Rule 4 (summary): "If it's just a data bucket, use a Struct, Data object, or
    # a Hash." A class that only declares attr_* fields and an initialize that
    # assigns them, with no behaviour, is a data bucket.
    class DataBucket < Rule
      def self.description
        "Class that only holds data (attr_* + field-assigning initialize) -> use Struct or Data."
      end

      def self.autocorrectable?
        true
      end

      def on_class(node)
        s = shape(node)
        return if s.name.nil?
        return if configuration.framework_base_class?(s.superclass)
        return unless data_bucket?(s)

        analysis = Correctors::DataBucketCorrector.analyze(s, prefer_data: rule_option("PreferData", true))
        corrector = build_corrector(node, s, analysis)

        add_offense(
          node,
          message: "#{s.name} is a data bucket: it only stores fields and has no behaviour.",
          suggestion: suggestion_for(s, analysis),
          corrector: corrector
        )
      end

      private

      # Loose detection (for advice): has attr fields, no real behaviour, and
      # either no initialize or an initialize that only assigns fields.
      def data_bucket?(s)
        return false if s.attr_fields.empty? && s.initialize_method.nil?
        return false unless s.behavior_methods.empty?
        return false unless s.singleton_methods.empty?
        return false if s.uses_metaprogramming?

        init = s.initialize_method
        return true if init.nil? && !s.attr_fields.empty?

        H.initialize_only_assigns_params?(s.node)
      end

      def build_corrector(node, _shape, analysis)
        return nil if analysis.nil?
        return nil unless configuration.autocorrect?(self.class.rule_name)

        name = H.class_name(node)
        replacement = analysis.replacement(name)
        ->(rewriter) { rewriter.replace(node.location.expression, replacement) }
      end

      def suggestion_for(s, analysis)
        if analysis
          target = analysis.replacement(s.name)
          caveat =
            if analysis.kind == :data
              "Data objects are immutable and compare by value; `.new` keeps the same fields."
            else
              "Struct adds value equality plus `to_a`/`[]`/`each`; it stays mutable."
            end
          "Replace the class with:\n    #{target}\n  #{caveat}"
        else
          "Consider a Struct or Data.define for these fields instead of a hand-written class " \
            "(couldn't rewrite automatically: a superclass, default args, or extra logic is present)."
        end
      end
    end
  end
end
