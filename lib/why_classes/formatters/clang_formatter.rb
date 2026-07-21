# frozen_string_literal: true

require_relative "base_formatter"

module WhyClasses
  module Formatters
    # One line per offense: `path:line:col: [Rule] message`. Editor/CI friendly.
    class ClangFormatter < BaseFormatter
      def call(reports)
        reports.each do |report|
          report.offenses.each do |offense|
            io.puts "#{report.path}:#{offense.line}:#{offense.column + 1}: " \
                    "[#{offense.rule_name}] #{offense.message}"
          end
        end
      end
    end
  end
end
