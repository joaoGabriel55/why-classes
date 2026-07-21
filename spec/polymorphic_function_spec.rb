# frozen_string_literal: true

RSpec.describe WhyClasses::Rules::SingleAttributeReader do
  def enabled(style: "entity")
    config("Rules" => { "SingleAttributeReader" => { "Enabled" => true, "ParameterStyle" => style } })
  end

  def fix(source, **opts)
    autocorrect(source, only: "SingleAttributeReader", fix_unsafe: true, **opts)
  end

  let(:person) do
    <<~RUBY
      class Person
        def initialize(date_of_birth)
          @date_of_birth = date_of_birth
        end

        def age_in_seconds
          Time.now - @date_of_birth
        end
      end
    RUBY
  end

  it "extracts the method as a freestanding function (entity style)" do
    expect(fix(person, configuration: enabled)).to eq(<<~RUBY)
      class Person
        def initialize(date_of_birth)
          @date_of_birth = date_of_birth
        end
      end

      def age_in_seconds(entity)
        Time.now - entity.date_of_birth
      end
    RUBY
  end

  it "extracts using the bare value (attribute style)" do
    expect(fix(person, configuration: enabled(style: "attribute"))).to eq(<<~RUBY)
      class Person
        def initialize(date_of_birth)
          @date_of_birth = date_of_birth
        end
      end

      def age_in_seconds(date_of_birth)
        Time.now - date_of_birth
      end
    RUBY
  end

  it "preserves indentation when the class is nested in a module" do
    source = <<~RUBY
      module People
        class Person
          def initialize(dob)
            @dob = dob
          end

          def age
            Time.now - @dob
          end
        end
      end
    RUBY

    result = fix(source, configuration: enabled)
    expect(result).to include("  def age(entity)\n    Time.now - entity.dob\n  end")
    expect(WhyClasses::Parser.parse(result).ast).not_to be_nil
  end

  it "produces output that parses and is idempotent" do
    once = fix(person, configuration: enabled)
    expect(WhyClasses::Parser.parse(once).ast).not_to be_nil
    expect(analyze(once, only: "SingleAttributeReader", configuration: enabled)).to be_empty
    expect(fix(once, configuration: enabled)).to eq(once)
  end

  it "reports but does not extract a method that calls a sibling method" do
    source = <<~RUBY
      class Person
        def age
          formatted(@dob)
        end

        def formatted(x) = x
      end
    RUBY

    offenses = analyze(source, only: "SingleAttributeReader", configuration: enabled)
    age = offenses.find { |o| o.message.include?("#age") }
    expect(age).not_to be_nil
    expect(age).not_to be_correctable
  end

  it "does not extract a method that already takes parameters" do
    source = <<~RUBY
      class Person
        def age(now)
          now - @dob
        end
      end
    RUBY

    expect(analyze(source, only: "SingleAttributeReader", configuration: enabled).first).not_to be_correctable
  end

  it "does not extract a method that leans on self" do
    source = <<~RUBY
      class Person
        def age
          self.tap { @dob }
        end
      end
    RUBY

    offense = analyze(source, only: "SingleAttributeReader", configuration: enabled).first
    expect(offense).not_to be_correctable
  end
end
