require "../spec_helper"

# Requires a running Elasticsearch (port 9250 like the other integration specs).
# Not runnable without a cluster. The deprecated call below (a typed `_count`
# request, deprecated in 7.x) only emits a Warning header on ES 7.x, so the
# deprecation assertion is skipped on other major versions.
describe "Integration: response metadata" do
  subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

  it "returns status and headers with :meta => true" do
    r = subject.info({:meta => true}).as(Elasticsearch::API::Common::Response)
    r.status.should eq 200
    r.headers["Content-Type"].should contain("application/json")
    r["version"]["number"].as_s.should_not be_empty
  end

  it "exposes deprecation warnings (ES 7.x only)" do
    info = subject.info({:meta => true}).as(Elasticsearch::API::Common::Response)
    if info["version"]["number"].as_s.starts_with?("7.")
      r = subject.count({:index => "_all", :type => "_doc", :meta => true}).as(Elasticsearch::API::Common::Response)
      r.warnings.should_not be_empty
    end
  end
end
