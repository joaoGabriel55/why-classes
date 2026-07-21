# frozen_string_literal: true

require "why_classes"
require_relative "support/analysis_helpers"

RSpec.configure do |config|
  config.expect_with(:rspec) { |c| c.syntax = :expect }
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed

  config.include AnalysisHelpers
end
