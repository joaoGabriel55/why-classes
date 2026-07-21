# frozen_string_literal: true

require "yaml"
require_relative "configuration"

module WhyClasses
  # Loads config/default.yml and deep-merges a project .why-classes.yml over it.
  module ConfigLoader
    DEFAULT_PATH = File.expand_path("../../config/default.yml", __dir__)
    PROJECT_FILE = ".why-classes.yml"

    module_function

    def load(explicit_path: nil, start_dir: Dir.pwd)
      base = read(DEFAULT_PATH)
      project = explicit_path ? read(explicit_path) : read(discover(start_dir))
      Configuration.new(deep_merge(base, project))
    end

    # Walk up from start_dir looking for .why-classes.yml.
    def discover(start_dir)
      dir = File.expand_path(start_dir)
      loop do
        candidate = File.join(dir, PROJECT_FILE)
        return candidate if File.file?(candidate)

        parent = File.dirname(dir)
        break if parent == dir

        dir = parent
      end
      nil
    end

    def read(path)
      return {} if path.nil? || !File.file?(path)

      YAML.safe_load_file(path) || {}
    end

    def deep_merge(base, override)
      base.merge(override) do |_key, base_val, over_val|
        if base_val.is_a?(Hash) && over_val.is_a?(Hash)
          deep_merge(base_val, over_val)
        else
          over_val
        end
      end
    end
  end
end
