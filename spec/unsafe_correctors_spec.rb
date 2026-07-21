# frozen_string_literal: true

RSpec.describe "unsafe-tier correctors" do
  describe "StatelessSingletonMethods -> module + extend self" do
    it "converts a class of class-methods into a module" do
      source = <<~RUBY
        class Checksum
          def self.calculate(id)
            id
          end
        end
      RUBY

      expect(autocorrect(source, only: "StatelessSingletonMethods", fix_unsafe: true)).to eq(<<~RUBY)
        module Checksum
          def calculate(id)
            id
          end

          extend self
        end
      RUBY
    end

    it "handles several class methods" do
      source = <<~RUBY
        class Checksum
          def self.calculate(id) = id
          def self.width = 9
        end
      RUBY

      result = autocorrect(source, only: "StatelessSingletonMethods", fix_unsafe: true)
      expect(result).to include("module Checksum")
      expect(result).to include("def calculate(id) = id")
      expect(result).to include("def width = 9")
      expect(result).to include("extend self")
      expect(WhyClasses::Parser.parse(result).ast).not_to be_nil
    end

    it "reports but does not rewrite when a `class << self` block is used" do
      source = <<~RUBY
        class Checksum
          class << self
            def calculate(id) = id
          end
        end
      RUBY

      offenses = analyze(source, only: "StatelessSingletonMethods")
      expect(offenses.size).to eq(1)
      expect(offenses.first).not_to be_correctable
    end
  end

  describe "FunctionBucket -> module_function" do
    it "converts a single-method service object into a module" do
      source = <<~RUBY
        class CreateUser
          def call
            :ok
          end
        end
      RUBY

      expect(autocorrect(source, only: "FunctionBucket", fix_unsafe: true)).to eq(<<~RUBY)
        module CreateUser
          module_function

          def call
            :ok
          end
        end
      RUBY
    end
  end

  describe WhyClasses::CorrectionPlan do
    let(:source) { "class CreateUser\n  def call = :ok\nend\n" }

    it "does not apply unsafe-tier corrections without fix_unsafe" do
      expect(autocorrect(source, only: "FunctionBucket", fix_unsafe: false)).to eq(source)
    end

    it "applies unsafe-tier corrections with fix_unsafe" do
      expect(autocorrect(source, only: "FunctionBucket", fix_unsafe: true)).to include("module CreateUser")
    end

    it "applies suggested-tier (DataBucket) without fix_unsafe" do
      data = "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n"
      expect(autocorrect(data, only: "DataBucket")).to eq("Point = Data.define(:x)\n")
    end

    it "respects a disabled Autocorrect flag for a suggested rule" do
      data = "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n"
      cfg = config("Rules" => { "DataBucket" => { "Autocorrect" => false } })
      expect(autocorrect(data, only: "DataBucket", configuration: cfg)).to eq(data)
    end
  end
end
