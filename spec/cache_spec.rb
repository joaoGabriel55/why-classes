# frozen_string_literal: true

require "tmpdir"

RSpec.describe WhyClasses::Cache do
  around do |example|
    Dir.mktmpdir { |dir| @dir = dir; example.run }
  end

  def build_cache
    described_class.new(dir: @dir, config_digest: "abc", rule_names: %w[DataBucket])
  end

  def source_file(source, path: "point.rb")
    WhyClasses::SourceFile.new(path, source)
  end

  it "round-trips offenses through disk, preserving the correctable marker" do
    sf = source_file("class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n")
    offenses = analyze(sf.source, only: "DataBucket")
    expect(offenses.first).to be_correctable

    build_cache.store(sf, offenses)
    restored = build_cache.fetch(sf)

    expect(restored.size).to eq(1)
    expect(restored.first.rule_name).to eq("DataBucket")
    expect(restored.first.message).to eq(offenses.first.message)
    expect(restored.first).to be_correctable      # marker survives
    expect(restored.first.corrector).to be_nil    # but the proc does not
  end

  it "misses when the file content changes" do
    sf = source_file("class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n")
    build_cache.store(sf, analyze(sf.source, only: "DataBucket"))

    changed = source_file("class Point\n  attr_reader :x, :y\n  def initialize(x, y)\n    @x = x\n    @y = y\n  end\nend\n")
    expect(build_cache.fetch(changed)).to be_nil
  end

  it "reuses cached results across Runner runs but still reports them" do
    out1 = StringIO.new
    out2 = StringIO.new
    path = File.join(@dir, "point.rb")
    File.write(path, "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n")
    opts = WhyClasses::Options.defaults(paths: [path], format: "clang", cache: true, cache_dir: File.join(@dir, "c"))

    WhyClasses::Runner.new(opts).run(io: out1)
    WhyClasses::Runner.new(opts).run(io: out2)

    expect(out1.string).to include("[DataBucket]")
    expect(out2.string).to eq(out1.string)
    expect(Dir[File.join(@dir, "c", "*.json")]).not_to be_empty
  end
end

require "stringio"
