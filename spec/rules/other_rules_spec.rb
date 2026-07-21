# frozen_string_literal: true

RSpec.describe "advice-only rules" do
  describe WhyClasses::Rules::StatelessSingletonMethods do
    it "flags a class with only class methods" do
      source = <<~RUBY
        class Checksum
          def self.calculate(id)
            id
          end
        end
      RUBY

      offenses = analyze(source, only: "StatelessSingletonMethods")
      expect(rule_names(offenses)).to eq(["StatelessSingletonMethods"])
      expect(offenses.first).to be_correctable
    end

    it "ignores a class that also has instance methods" do
      source = <<~RUBY
        class Checksum
          def self.calculate(id) = id
          def instance_thing = 1
        end
      RUBY

      expect(analyze(source, only: "StatelessSingletonMethods")).to be_empty
    end

    it "ignores a class with a superclass" do
      source = <<~RUBY
        class Checksum < Base
          def self.calculate(id) = id
        end
      RUBY

      expect(analyze(source, only: "StatelessSingletonMethods")).to be_empty
    end
  end

  describe WhyClasses::Rules::FunctionBucket do
    it "flags a single-call service object" do
      source = <<~RUBY
        class CreateUser
          def call
            :ok
          end
        end
      RUBY

      expect(rule_names(analyze(source, only: "FunctionBucket"))).to eq(["FunctionBucket"])
    end

    it "ignores a class that keeps state via initialize" do
      source = <<~RUBY
        class CreateUser
          def initialize(repo)
            @repo = repo
          end

          def call
            @repo
          end
        end
      RUBY

      expect(analyze(source, only: "FunctionBucket")).to be_empty
    end

    it "ignores methods not in the configured list" do
      source = <<~RUBY
        class CreateUser
          def build = :ok
        end
      RUBY

      expect(analyze(source, only: "FunctionBucket")).to be_empty
    end
  end

  describe WhyClasses::Rules::InvalidInitialState do
    it "flags an object left invalid by initialize" do
      source = <<~RUBY
        class Director
          attr_accessor :builder

          def initialize
            @builder = nil
          end

          def build
            @builder.run
          end
        end
      RUBY

      expect(rule_names(analyze(source, only: "InvalidInitialState"))).to eq(["InvalidInitialState"])
    end

    it "does not flag when there is no setter for the nil field" do
      source = <<~RUBY
        class Director
          def initialize
            @builder = nil
          end

          def build
            @builder.run
          end
        end
      RUBY

      expect(analyze(source, only: "InvalidInitialState")).to be_empty
    end
  end

  describe WhyClasses::Rules::InheritanceForMixins do
    it "flags fat-base inheritance when Rails-aware" do
      source = <<~RUBY
        class Person < ActiveRecord::Base
        end
      RUBY

      expect(rule_names(analyze(source, only: "InheritanceForMixins"))).to eq(["InheritanceForMixins"])
    end

    it "is silent when Rails awareness is off" do
      source = <<~RUBY
        class Person < ActiveRecord::Base
        end
      RUBY

      cfg = config("AllRules" => { "Rails" => false })
      expect(analyze(source, only: "InheritanceForMixins", configuration: cfg)).to be_empty
    end
  end

  describe WhyClasses::Rules::SingleAttributeReader do
    it "flags a method reading a single field when explicitly enabled" do
      source = <<~RUBY
        class Person
          def initialize(dob)
            @dob = dob
          end

          def age_in_seconds
            Time.now - @dob
          end
        end
      RUBY

      cfg = config("Rules" => { "SingleAttributeReader" => { "Enabled" => true } })
      offenses = analyze(source, only: "SingleAttributeReader", configuration: cfg)
      expect(rule_names(offenses)).to eq(["SingleAttributeReader"])
    end

    it "is disabled by default" do
      expect(WhyClasses::Registry.active(configuration: config).map(&:rule_name))
        .not_to include("SingleAttributeReader")
    end

    it "is forced on when named explicitly in --only (mirrors RuboCop)" do
      source = <<~RUBY
        class Person
          def initialize(dob)
            @dob = dob
          end

          def age
            Time.now - @dob
          end
        end
      RUBY

      # No config change -- the rule is Enabled: false, but --only forces it.
      expect(rule_names(analyze(source, only: "SingleAttributeReader"))).to eq(["SingleAttributeReader"])
    end
  end
end
