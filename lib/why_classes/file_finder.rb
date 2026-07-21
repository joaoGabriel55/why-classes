# frozen_string_literal: true

module WhyClasses
  # Expands CLI paths into a concrete list of Ruby files, honouring the
  # configuration's Include/Exclude globs. Explicitly-named files are always
  # included; Exclude only filters directory expansion.
  module FileFinder
    module_function

    def find(paths, configuration)
      paths = ["."] if paths.nil? || paths.empty?
      files = []
      paths.each do |path|
        if File.file?(path)
          files << normalize(path)
        elsif File.directory?(path)
          files.concat(expand_dir(path, configuration))
        end
      end
      files.uniq
    end

    def expand_dir(dir, configuration)
      configuration.include_globs
                   .flat_map { |glob| Dir.glob(File.join(dir, glob), File::FNM_EXTGLOB) }
                   .select { |f| File.file?(f) }
                   .map { |f| normalize(f) }
                   .reject { |f| excluded?(f, configuration) }
                   .uniq
    end

    def excluded?(file, configuration)
      configuration.exclude_globs.any? do |glob|
        File.fnmatch?(glob, file, File::FNM_PATHNAME | File::FNM_EXTGLOB) ||
          File.fnmatch?("**/#{glob}", file, File::FNM_PATHNAME | File::FNM_EXTGLOB)
      end
    end

    def normalize(path)
      path.delete_prefix("./")
    end
  end
end
