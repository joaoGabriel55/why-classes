# frozen_string_literal: true

RSpec.describe WhyClasses::Rules::DataBucket do
  it "flags an attr_reader data bucket and rewrites it to Data.define" do
    source = <<~RUBY
      class Point
        attr_reader :x, :y

        def initialize(x, y)
          @x = x
          @y = y
        end
      end
    RUBY

    offenses = analyze(source, only: "DataBucket")
    expect(offenses.size).to eq(1)
    expect(offenses.first).to be_correctable
    expect(autocorrect(source, only: "DataBucket")).to eq("Point = Data.define(:x, :y)\n")
  end

  it "rewrites a mutable attr_accessor bucket to Struct.new" do
    source = <<~RUBY
      class Money
        attr_accessor :amount, :currency

        def initialize(amount, currency)
          @amount = amount
          @currency = currency
        end
      end
    RUBY

    expect(autocorrect(source, only: "DataBucket")).to eq("Money = Struct.new(:amount, :currency)\n")
  end

  it "adds keyword_init for a keyword-argument Struct" do
    source = <<~RUBY
      class Config
        attr_accessor :host, :port

        def initialize(host:, port:)
          @host = host
          @port = port
        end
      end
    RUBY

    expect(autocorrect(source, only: "DataBucket")).to eq("Config = Struct.new(:host, :port, keyword_init: true)\n")
  end

  it "honours PreferData by emitting Data.define even for accessors" do
    source = <<~RUBY
      class Money
        attr_accessor :amount

        def initialize(amount)
          @amount = amount
        end
      end
    RUBY

    cfg = config("Rules" => { "DataBucket" => { "PreferData" => true } })
    expect(autocorrect(source, only: "DataBucket", configuration: cfg)).to eq("Money = Data.define(:amount)\n")
  end

  it "handles a bare attr_accessor container with no initialize" do
    source = <<~RUBY
      class Row
        attr_accessor :a, :b
      end
    RUBY

    expect(autocorrect(source, only: "DataBucket")).to eq("Row = Struct.new(:a, :b)\n")
  end

  it "reports but does not autocorrect when a superclass is present" do
    source = <<~RUBY
      class Point < Base
        attr_reader :x

        def initialize(x)
          @x = x
        end
      end
    RUBY

    offenses = analyze(source, only: "DataBucket")
    expect(offenses.size).to eq(1)
    expect(offenses.first).not_to be_correctable
    expect(offenses.first.suggestion).to include("couldn't rewrite automatically")
  end

  it "does not flag a class with real behaviour" do
    source = <<~RUBY
      class Point
        attr_reader :x, :y

        def initialize(x, y)
          @x = x
          @y = y
        end

        def distance_to(other)
          Math.hypot(x - other.x, y - other.y)
        end
      end
    RUBY

    expect(analyze(source, only: "DataBucket")).to be_empty
  end

  it "does not flag when metaprogramming is present" do
    source = <<~RUBY
      class Dynamic
        attr_reader :x

        def initialize(x)
          @x = x
        end

        define_method(:y) { 1 }
      end
    RUBY

    expect(analyze(source, only: "DataBucket")).to be_empty
  end

  it "does not treat a class with computed initialize as a data bucket" do
    source = <<~RUBY
      class Point
        attr_reader :x

        def initialize(x)
          @x = x * 2
        end
      end
    RUBY

    expect(analyze(source, only: "DataBucket")).to be_empty
  end
end
