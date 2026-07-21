# frozen_string_literal: true

require_relative "parser"

module WhyClasses
  # A single Ruby source file: its path, raw source and lazily-parsed AST.
  class SourceFile
    attr_reader :path

    def self.from_path(path)
      new(path, File.read(path))
    end

    def initialize(path, source)
      @path = path
      @source = source
    end

    attr_reader :source

    def result
      @result ||= Parser.parse(@source, @path)
    end

    def ast
      result.ast
    end

    def buffer
      result.buffer
    end

    def comments
      result.comments
    end

    def parsed?
      !ast.nil?
    end

    def parse_error
      result.error
    end
  end
end
