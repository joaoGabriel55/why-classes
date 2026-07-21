# frozen_string_literal: true

# Test helpers for running rules over inline source strings.
module AnalysisHelpers
  # Build a Configuration from the packaged defaults, optionally overriding
  # arbitrary keys (deep-merged).
  def config(overrides = {})
    base = WhyClasses::ConfigLoader.load(start_dir: Dir.mktmpdir).raw
    WhyClasses::Configuration.new(WhyClasses::ConfigLoader.deep_merge(base, overrides))
  end

  # Run the given rule(s) over source and return the offenses.
  def analyze(source, only: nil, except: nil, configuration: config, path: "(test).rb")
    options = WhyClasses::Options.defaults(only: Array(only), except: Array(except))
    runner = WhyClasses::Runner.new(options, configuration: configuration)
    runner.offenses_for(WhyClasses::SourceFile.new(path, source))
  end

  # Apply corrections to source and return the rewritten string.
  def autocorrect(source, only: nil, configuration: config, path: "(test).rb", fix_unsafe: false)
    source_file = WhyClasses::SourceFile.new(path, source)
    offenses = analyze(source, only: only, configuration: configuration, path: path)
    correctable = WhyClasses::CorrectionPlan.applicable(
      offenses, configuration: configuration, fix_unsafe: fix_unsafe
    )
    WhyClasses::Correction.apply(source_file, correctable).source
  end

  def rule_names(offenses)
    offenses.map(&:rule_name)
  end
end

require "tmpdir"
