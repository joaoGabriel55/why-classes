# frozen_string_literal: true

require "optparse"
require_relative "version"
require_relative "options"
require_relative "runner"
require_relative "registry"

module WhyClasses
  # Command-line entry point. Parses ARGV into Options, runs, returns an exit code.
  class CLI
    VALID_FORMATS = %w[progress clang json diff].freeze
    VALID_FAIL_LEVELS = %w[none convention warning].freeze

    def initialize(argv, io: $stdout, err: $stderr)
      @argv = argv
      @io = io
      @err = err
    end

    def run
      overrides = parse_options
      return @early_exit if @early_exit

      options = Options.defaults(**overrides, paths: @argv)
      Runner.new(options).run(io: @io)
    rescue OptionParser::ParseError => e
      @err.puts "why-classes: #{e.message}"
      2
    rescue StandardError => e
      @err.puts "why-classes: #{e.class}: #{e.message}"
      2
    end

    private

    def parse_options # rubocop:disable Metrics/MethodLength
      overrides = {}
      parser.parse!(@argv)
      apply_validations(overrides)
      overrides
    rescue SystemExit
      overrides
    end

    def parser # rubocop:disable Metrics/MethodLength,Metrics/AbcSize
      @collected ||= {}
      OptionParser.new do |o|
        o.banner = "Usage: why-classes [options] [paths...]"

        o.on("--diff", "--dry-run", "Show a diff of proposed rewrites; write nothing") { @collected[:mode] = :diff }
        o.on("-a", "--fix", "Apply suggested (safe-tier) corrections and write files") { @collected[:mode] = :fix }
        o.on("--fix-unsafe", "Also apply unsafe-tier corrections (implies --fix)") do
          @collected[:fix_unsafe] = true
          @collected[:mode] ||= :fix
        end
        o.on("--only RULES", Array, "Run only these rules") { |v| @collected[:only] = v }
        o.on("--except RULES", Array, "Skip these rules") { |v| @collected[:except] = v }
        o.on("--format FORMAT", "Output format: #{VALID_FORMATS.join(', ')}") { |v| @collected[:format] = v }
        o.on("--config PATH", "Path to a .why-classes.yml") { |v| @collected[:config_path] = v }
        o.on("--[no-]rails", "Toggle Rails awareness") { |v| @collected[:rails] = v }
        o.on("--fail-level LEVEL", "CI exit threshold: #{VALID_FAIL_LEVELS.join(', ')}") { |v| @collected[:fail_level] = v }
        o.on("--cache", "Cache analysis results on disk (report modes only)") { @collected[:cache] = true }
        o.on("--cache-dir PATH", "Directory for the cache (default .why-classes-cache)") { |v| @collected[:cache_dir] = v }
        o.on("--list-rules", "List all rules and exit") { list_rules_and_exit }
        o.on("-v", "--version", "Print version and exit") { print_version_and_exit }
        o.on("-h", "--help", "Print this help and exit") { print_help_and_exit(o) }
      end
    end

    def apply_validations(overrides)
      overrides.merge!(@collected)
      if overrides[:format] && !VALID_FORMATS.include?(overrides[:format])
        raise OptionParser::InvalidArgument, "unknown format #{overrides[:format].inspect}"
      end
      if overrides[:fail_level] && !VALID_FAIL_LEVELS.include?(overrides[:fail_level])
        raise OptionParser::InvalidArgument, "unknown fail-level #{overrides[:fail_level].inspect}"
      end
    end

    TIER_LABELS = {
      suggested: "[--fix]       ",
      unsafe: "[--fix-unsafe]",
      none: "[advice]      "
    }.freeze

    def list_rules_and_exit
      Registry.all.sort_by(&:rule_name).each do |rule|
        mark = TIER_LABELS.fetch(rule.tier, "[advice]      ")
        @io.puts "#{mark} #{rule.rule_name.ljust(28)} #{rule.description}"
      end
      @early_exit = 0
      raise SystemExit
    end

    def print_version_and_exit
      @io.puts WhyClasses::VERSION
      @early_exit = 0
      raise SystemExit
    end

    def print_help_and_exit(parser)
      @io.puts parser
      @early_exit = 0
      raise SystemExit
    end
  end
end
