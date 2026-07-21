# frozen_string_literal: true

RSpec.describe WhyClasses::Correction do
  it "keeps surrounding code intact when rewriting one class among many" do
    source = <<~RUBY
      module Geo
        class Point
          attr_reader :x, :y

          def initialize(x, y)
            @x = x
            @y = y
          end
        end
      end
    RUBY

    result = autocorrect(source, only: "DataBucket")
    expect(result).to eq(<<~RUBY)
      module Geo
        Point = Data.define(:x, :y)
      end
    RUBY
  end

  it "produces source that still parses" do
    source = "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n"
    result = autocorrect(source, only: "DataBucket")
    expect(WhyClasses::Parser.parse(result).ast).not_to be_nil
  end

  it "is idempotent: correcting the output yields no further changes" do
    source = "class Point\n  attr_reader :x, :y\n  def initialize(x, y)\n    @x = x\n    @y = y\n  end\nend\n"
    once = autocorrect(source, only: "DataBucket")
    expect(analyze(once, only: "DataBucket")).to be_empty
    expect(autocorrect(once, only: "DataBucket")).to eq(once)
  end

  it "rewrites correctly in the presence of multibyte source" do
    source = <<~RUBY
      # café ☕ configuration — keep this comment
      class Café
        attr_reader :naïve, :résumé

        def initialize(naïve, résumé)
          @naïve = naïve
          @résumé = résumé
        end
      end
    RUBY

    result = autocorrect(source, only: "DataBucket")
    expect(result).to eq(<<~RUBY)
      # café ☕ configuration — keep this comment
      Café = Data.define(:naïve, :résumé)
    RUBY
    expect(WhyClasses::Parser.parse(result).ast).not_to be_nil
  end

  it "discards a rewrite that would not parse (fail-safe)" do
    source_file = WhyClasses::SourceFile.new("(t).rb", "class Point\nend\n")
    bad = WhyClasses::Offense.new(
      rule_name: "DataBucket", message: "x", suggestion: "y",
      path: "(t).rb", line: 1, column: 0, severity: :convention,
      correctable: true,
      corrector: ->(rw) { rw.replace(source_file.ast.location.expression, "class Point") }
    )
    result = WhyClasses::Correction.apply(source_file, [bad])
    expect(result.source).to eq("class Point\nend\n")
    expect(result.applied).to eq(0)
  end
end

RSpec.describe WhyClasses::Formatters::DiffFormatter::UnifiedDiff do
  it "renders a unified diff of the change" do
    before = "class Point\n  attr_reader :x\nend\n"
    after = "Point = Struct.new(:x)\n"
    diff = described_class.render(before, after)
    expect(diff).to include("-class Point")
    expect(diff).to include("+Point = Struct.new(:x)")
    expect(diff).to start_with("@@")
  end
end
