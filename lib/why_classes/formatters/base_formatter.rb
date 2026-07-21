# frozen_string_literal: true

module WhyClasses
  module Formatters
    # Formatters receive the array of FileReport objects produced by the Runner
    # and write output to an IO.
    class BaseFormatter
      def initialize(io = $stdout)
        @io = io
      end

      # @param reports [Array<Runner::FileReport>]
      def call(reports)
        raise NotImplementedError
      end

      private

      attr_reader :io

      def total_offenses(reports)
        reports.sum { |r| r.offenses.size }
      end

      def total_corrected(reports)
        reports.sum(&:applied)
      end
    end
  end
end
