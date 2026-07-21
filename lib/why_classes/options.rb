# frozen_string_literal: true

module WhyClasses
  # Parsed CLI options (dogfooding the gem's own advice: a plain Data value).
  #
  # mode: :report | :diff | :fix
  Options = Data.define(
    :paths,
    :mode,
    :fix_unsafe,
    :only,
    :except,
    :format,
    :config_path,
    :rails,
    :fail_level,
    :cache,
    :cache_dir
  ) do
    def self.defaults(**overrides)
      new(**{
        paths: [],
        mode: :report,
        fix_unsafe: false,
        only: [],
        except: [],
        format: "progress",
        config_path: nil,
        rails: nil,
        fail_level: "convention",
        cache: false,
        cache_dir: ".why-classes-cache"
      }.merge(overrides))
    end
  end
end
