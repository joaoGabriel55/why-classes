# frozen_string_literal: true

require_relative "offense"
require_relative "registry"
require_relative "ast/node_helpers"
require_relative "ast/class_shape"

module WhyClasses
  # Base class for every detector. A rule walks the parser-style AST, dispatches
  # to `on_<type>` handlers a subclass defines, and emits Offenses via
  # #add_offense. Rules never mutate source; a correctable offense carries a
  # `corrector` callable that queues edits on a Parser::Source::TreeRewriter.
  class Rule
    H = AST::NodeHelpers

    class << self
      def rule_name
        name.split("::").last
      end

      # Human-readable one-liner shown by `--list-rules`. Override in subclasses.
      def description
        ""
      end

      # Whether this rule can ever autocorrect. Advice-only rules return false.
      def autocorrectable?
        tier != :none
      end

      # Autocorrection tier:
      #   :suggested -- mechanical and low-risk; applied by --fix
      #   :unsafe    -- correct in-file but may break cross-file call sites;
      #                 applied only by --fix-unsafe
      #   :none      -- advice only, no corrector
      def tier
        :none
      end

      def inherited(subclass)
        super
        # Anonymous subclasses (in specs) are not registered.
        Registry.register(subclass) unless subclass.name.nil?
      end
    end

    def initialize(configuration)
      @configuration = configuration
    end

    # Run this rule over a SourceFile and return its offenses.
    def call(source_file)
      @source_file = source_file
      @offenses = []
      walk(source_file.ast)
      @offenses
    end

    private

    attr_reader :configuration, :source_file

    def rails?
      configuration.rails?
    end

    def rule_option(key, default = nil)
      configuration.rule_option(self.class.rule_name, key, default)
    end

    def shape(class_node)
      AST::ClassShape.new(class_node)
    end

    def walk(node)
      return unless node.is_a?(::Parser::AST::Node)

      handler = "on_#{node.type}"
      send(handler, node) if respond_to?(handler, true)
      node.children.each { |child| walk(child) }
    end

    def add_offense(node, message:, suggestion:, severity: :convention, corrector: nil)
      range = node.location.expression
      @offenses << Offense.new(
        rule_name: self.class.rule_name,
        message: message,
        suggestion: suggestion,
        path: source_file.path,
        line: range.line,
        column: range.column,
        severity: severity,
        correctable: !corrector.nil?,
        corrector: corrector
      )
    end
  end
end
