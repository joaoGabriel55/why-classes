# frozen_string_literal: true

require_relative "base_formatter"

module WhyClasses
  module Formatters
    # Shows a unified diff of the proposed rewrites (for --diff / --dry-run).
    # Only files that actually changed are printed.
    class DiffFormatter < BaseFormatter
      def call(reports)
        changed = reports.select(&:changed?)
        changed.each do |report|
          io.puts "--- #{report.path}"
          io.puts "+++ #{report.path}"
          io.print UnifiedDiff.render(report.original_source, report.corrected_source)
        end
        corrections = total_corrected(reports)
        io.puts "#{changed.size} file#{'s' unless changed.size == 1} would change, " \
                "#{corrections} correction#{'s' unless corrections == 1}."
      end

      # A small LCS-based unified diff over lines. Sufficient for the localized
      # rewrites this tool produces. Ops carry the actual line text.
      module UnifiedDiff
        Op = Struct.new(:kind, :text, :a_line, :b_line) # kind: :eq/:del/:add

        module_function

        def render(before, after, context: 3)
          a = before.lines
          b = after.lines
          ops = diff_ops(a, b)
          hunks(ops, context).map { |slice| format_hunk(slice) }.join
        end

        def diff_ops(a, b)
          table = lcs_table(a, b)
          ops = []
          i = a.size
          j = b.size
          while i.positive? && j.positive?
            if a[i - 1] == b[j - 1]
              ops.unshift(Op.new(:eq, a[i - 1], i, j))
              i -= 1
              j -= 1
            elsif table[i - 1][j] >= table[i][j - 1]
              ops.unshift(Op.new(:del, a[i - 1], i, nil))
              i -= 1
            else
              ops.unshift(Op.new(:add, b[j - 1], nil, j))
              j -= 1
            end
          end
          ops.unshift(Op.new(:del, a[(i -= 1)], i + 1, nil)) while i.positive?
          ops.unshift(Op.new(:add, b[(j -= 1)], nil, j + 1)) while j.positive?
          ops
        end

        def lcs_table(a, b)
          table = Array.new(a.size + 1) { Array.new(b.size + 1, 0) }
          a.size.times do |i|
            b.size.times do |j|
              table[i + 1][j + 1] = a[i] == b[j] ? table[i][j] + 1 : [table[i][j + 1], table[i + 1][j]].max
            end
          end
          table
        end

        # Slice ops into hunks around changes, keeping `context` equal lines.
        def hunks(ops, context)
          change_idx = ops.each_index.select { |k| ops[k].kind != :eq }
          return [] if change_idx.empty?

          ranges = []
          change_idx.each do |k|
            lo = [k - context, 0].max
            hi = [k + context, ops.size - 1].min
            if ranges.any? && lo <= ranges.last[1] + 1
              ranges.last[1] = hi
            else
              ranges << [lo, hi]
            end
          end
          ranges.map { |lo, hi| ops[lo..hi] }
        end

        def format_hunk(slice)
          a_lines = slice.select { |op| op.kind != :add }
          b_lines = slice.select { |op| op.kind != :del }
          a_start = a_lines.first&.a_line || 0
          b_start = b_lines.first&.b_line || 0
          header = "@@ -#{a_start},#{a_lines.size} +#{b_start},#{b_lines.size} @@\n"
          body = slice.map { |op| "#{prefix(op.kind)}#{ensure_newline(op.text)}" }.join
          header + body
        end

        def prefix(kind)
          { eq: " ", del: "-", add: "+" }.fetch(kind)
        end

        def ensure_newline(text)
          text.end_with?("\n") ? text : "#{text}\n"
        end
      end
    end
  end
end
