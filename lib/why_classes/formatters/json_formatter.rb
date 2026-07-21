# frozen_string_literal: true

require "json"
require_relative "base_formatter"

module WhyClasses
  module Formatters
    # Machine-readable output (editors, LSP bridges, CI dashboards).
    class JsonFormatter < BaseFormatter
      def call(reports)
        payload = {
          "summary" => {
            "files_inspected" => reports.size,
            "offenses" => total_offenses(reports),
            "corrected" => total_corrected(reports)
          },
          "files" => reports.map { |report| file_payload(report) }
        }
        io.puts JSON.pretty_generate(payload)
      end

      private

      def file_payload(report)
        {
          "path" => report.path,
          "offenses" => report.offenses.map do |offense|
            {
              "rule" => offense.rule_name,
              "message" => offense.message,
              "suggestion" => offense.suggestion,
              "line" => offense.line,
              "column" => offense.column + 1,
              "severity" => offense.severity.to_s,
              "correctable" => offense.correctable?
            }
          end
        }
      end
    end
  end
end
