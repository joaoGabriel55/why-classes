# frozen_string_literal: true

require_relative "base_formatter"

module WhyClasses
  module Formatters
    # The default human-readable formatter: one block per offense with its
    # suggestion, then a summary line.
    class ProgressFormatter < BaseFormatter
      def call(reports)
        reports.each do |report|
          report.offenses.each { |offense| print_offense(report, offense) }
        end
        print_summary(reports)
      end

      private

      def print_offense(report, offense)
        marker = offense.correctable? ? " [correctable]" : ""
        io.puts "#{report.path}:#{offense.line}:#{offense.column + 1}: " \
                "[#{offense.rule_name}]#{marker} #{offense.message}"
        offense.suggestion.to_s.each_line { |line| io.puts "  #{line.chomp}" }
        io.puts
      end

      def print_summary(reports)
        files = reports.size
        offenses = total_offenses(reports)
        corrected = total_corrected(reports)
        summary = "#{files} file#{'s' unless files == 1} inspected, " \
                  "#{offenses} offense#{'s' unless offenses == 1} detected"
        summary += ", #{corrected} corrected" if corrected.positive?
        io.puts summary
      end
    end
  end
end
