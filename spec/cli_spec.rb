# frozen_string_literal: true

require "stringio"
require "tmpdir"

RSpec.describe WhyClasses::CLI do
  def run(argv)
    out = StringIO.new
    err = StringIO.new
    code = described_class.new(argv, io: out, err: err).run
    [code, out.string, err.string]
  end

  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      Dir.chdir(dir) { example.run }
    end
  end

  def write(name, contents)
    path = File.join(@dir, name)
    File.write(path, contents)
    path
  end

  it "reports offenses and exits 1 by default" do
    path = write("point.rb", "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n")
    code, out, = run([path])
    expect(out).to include("[DataBucket]")
    expect(code).to eq(1)
  end

  it "exits 0 when nothing is found" do
    path = write("clean.rb", "class Account\n  def initialize(id) = @id = id\n  def charge(n) = @id\nend\n")
    code, = run([path])
    expect(code).to eq(0)
  end

  it "exits 0 regardless of offenses with --fail-level none" do
    path = write("point.rb", "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n")
    code, = run(["--fail-level", "none", path])
    expect(code).to eq(0)
  end

  it "writes corrections with --fix" do
    path = write("point.rb", "class Point\n  attr_reader :x, :y\n  def initialize(x, y)\n    @x = x\n    @y = y\n  end\nend\n")
    run(["--fix", path])
    expect(File.read(path)).to eq("Point = Data.define(:x, :y)\n")
  end

  it "leaves unsafe-tier smells untouched with plain --fix" do
    original = "class CreateUser\n  def call\n    :ok\n  end\nend\n"
    path = write("svc.rb", original)
    run(["--fix", path])
    expect(File.read(path)).to eq(original)
  end

  it "rewrites unsafe-tier smells with --fix-unsafe" do
    path = write("svc.rb", "class CreateUser\n  def call\n    :ok\n  end\nend\n")
    run(["--fix-unsafe", path])
    expect(File.read(path)).to include("module CreateUser")
    expect(File.read(path)).to include("module_function")
  end

  it "does not write files with --diff" do
    original = "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n"
    path = write("point.rb", original)
    code, out, = run(["--diff", path])
    expect(out).to include("Point = Data.define(:x)")
    expect(File.read(path)).to eq(original)
    expect(code).to eq(1)
  end

  it "emits JSON with --format json" do
    path = write("point.rb", "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n")
    _, out, = run(["--format", "json", path])
    payload = JSON.parse(out)
    expect(payload.dig("summary", "offenses")).to eq(1)
    expect(payload.dig("files", 0, "offenses", 0, "rule")).to eq("DataBucket")
  end

  it "restricts rules with --only" do
    path = write("mix.rb", "class Point\n  attr_reader :x\n  def initialize(x) = @x = x\nend\n\nclass Job\n  def call = :ok\nend\n")
    _, out, = run(["--only", "FunctionBucket", path])
    expect(out).to include("[FunctionBucket]")
    expect(out).not_to include("[DataBucket]")
  end

  it "lists rules and exits 0" do
    code, out, = run(["--list-rules"])
    expect(out).to include("DataBucket")
    expect(out).to include("StatelessSingletonMethods")
    expect(code).to eq(0)
  end

  it "prints the version" do
    code, out, = run(["--version"])
    expect(out.strip).to eq(WhyClasses::VERSION)
    expect(code).to eq(0)
  end

  it "rejects an unknown format" do
    code, _, err = run(["--format", "nope"])
    expect(code).to eq(2)
    expect(err).to include("unknown format")
  end
end
