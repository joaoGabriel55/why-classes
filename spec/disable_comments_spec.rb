# frozen_string_literal: true

RSpec.describe WhyClasses::DisableComments do
  it "suppresses a named rule for the whole file" do
    source = <<~RUBY
      # why-classes:disable DataBucket
      class Point
        attr_reader :x
        def initialize(x) = @x = x
      end
    RUBY

    expect(analyze(source, only: "DataBucket")).to be_empty
  end

  it "suppresses a rule only on the annotated line" do
    source = <<~RUBY
      class CreateUser # why-classes:disable-line FunctionBucket
        def call = :ok
      end

      class DeleteUser
        def call = :ok
      end
    RUBY

    offenses = analyze(source, only: "FunctionBucket")
    expect(offenses.map(&:line)).to eq([5])
  end

  it "suppresses everything with a bare disable" do
    source = <<~RUBY
      # why-classes:disable
      class CreateUser
        def call = :ok
      end
    RUBY

    expect(analyze(source, only: "FunctionBucket")).to be_empty
  end
end
