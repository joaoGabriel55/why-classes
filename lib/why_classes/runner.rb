# frozen_string_literal: true

require_relative "config_loader"
require_relative "registry"
require_relative "source_file"
require_relative "file_finder"
require_relative "disable_comments"
require_relative "correction"
require_relative "correction_plan"
require_relative "cache"
require_relative "formatters/progress_formatter"
require_relative "formatters/clang_formatter"
require_relative "formatters/json_formatter"
require_relative "formatters/diff_formatter"

module WhyClasses
  # Orchestrates a run: find files, analyse each with the active rules, optionally
  # apply corrections, hand the results to a formatter, and compute an exit code.
  class Runner
    FileReport = Data.define(:path, :offenses, :original_source, :corrected_source, :applied) do
      def changed?
        corrected_source != original_source
      end
    end

    SEVERITY_RANK = { none: 0, convention: 1, warning: 2 }.freeze

    FORMATTERS = {
      "progress" => Formatters::ProgressFormatter,
      "clang" => Formatters::ClangFormatter,
      "json" => Formatters::JsonFormatter,
      "diff" => Formatters::DiffFormatter
    }.freeze

    def initialize(options, configuration: nil)
      @options = options
      @configuration = configuration || build_configuration
    end

    attr_reader :configuration

    def run(io: $stdout)
      reports = analyze_files(FileFinder.find(@options.paths, @configuration))
      formatter_for(@options.mode, io).call(reports)
      exit_code(reports)
    end

    # Analyse a single already-built SourceFile and return its filtered,
    # position-sorted offenses. Handy for specs.
    def offenses_for(source_file)
      return [] unless source_file.parsed?

      rules = Registry.active(configuration: @configuration, only: @options.only, except: @options.except)
      raw = rules.flat_map { |rule_class| rule_class.new(@configuration).call(source_file) }
      DisableComments.filter(raw, source_file.comments).sort_by(&:position)
    end

    private

    def analyze_files(paths)
      paths.map { |path| process(SourceFile.from_path(path)) }
    end

    def process(source_file)
      offenses = analyze_with_cache(source_file)
      corrected, applied = maybe_correct(source_file, offenses)
      FileReport.new(
        path: source_file.path,
        offenses: offenses,
        original_source: source_file.source,
        corrected_source: corrected,
        applied: applied
      )
    end

    def maybe_correct(source_file, offenses)
      return [source_file.source, 0] unless correcting?

      correctable = CorrectionPlan.applicable(
        offenses, configuration: @configuration, fix_unsafe: @options.fix_unsafe
      )
      result = Correction.apply(source_file, correctable)
      write_file(source_file.path, result.source) if @options.mode == :fix && result.source != source_file.source
      [result.source, result.applied]
    end

    def correcting?
      %i[fix diff].include?(@options.mode)
    end

    # Cache is only consulted in report modes: correcting needs live corrector
    # procs, which are never serialized.
    def analyze_with_cache(source_file)
      return offenses_for(source_file) unless cache

      cache.fetch(source_file) || cache.store(source_file, offenses_for(source_file))
    end

    def cache
      return @cache if defined?(@cache)

      @cache =
        if @options.cache && !correcting?
          require "json"
          Cache.new(
            dir: @options.cache_dir,
            config_digest: Digest::SHA256.hexdigest(@configuration.raw.to_json),
            rule_names: Registry.active(configuration: @configuration, only: @options.only, except: @options.except).map(&:rule_name)
          )
        end
    end

    def write_file(path, source)
      File.write(path, source)
    end

    def formatter_for(mode, io)
      klass = mode == :diff ? Formatters::DiffFormatter : FORMATTERS.fetch(@options.format, Formatters::ProgressFormatter)
      klass.new(io)
    end

    def exit_code(reports)
      threshold = SEVERITY_RANK.fetch(@options.fail_level.to_sym, 1)
      return 0 if threshold.zero?

      offending = reports.any? do |report|
        report.offenses.any? { |o| SEVERITY_RANK.fetch(o.severity, 1) >= threshold }
      end
      offending ? 1 : 0
    end

    def build_configuration
      config = ConfigLoader.load(explicit_path: @options.config_path)
      return config if @options.rails.nil?

      Configuration.new(ConfigLoader.deep_merge(config.raw, { "AllRules" => { "Rails" => @options.rails } }))
    end
  end
end
