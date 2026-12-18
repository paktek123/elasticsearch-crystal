require "../../spec_helper"

# Requires a running Elasticsearch (port 9250 like the other integration specs).
# The deprecated call below (a typed `_count` request, deprecated in 7.x) only
# emits a Warning header on ES 7.x, so the deprecation assertion is skipped on
# other major versions.
describe "Integration: response metadata" do
  subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

  it "returns status and headers from count_with_meta" do
    r = subject.count_with_meta({:index => "_all"})
    r.status.should eq 200
    r.headers["Content-Type"].should contain("application/json")
    r["count"].as_i.should be >= 0
  end

  it "exposes deprecation warnings (ES 7.x only)" do
    version = subject.info.as(JSON::Any)["version"]["number"].as_s
    if version.starts_with?("7.")
      r = subject.count_with_meta({:index => "_all", :type => "_doc"})
      r.warnings.should_not be_empty
    end
  end
end
