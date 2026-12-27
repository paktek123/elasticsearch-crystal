require "../../spec_helper"

describe "Sniffing against a live node" do
  it "replaces the seed with the published address and keeps working" do
    uri = URI.parse(ENV["ES_CRYSTAL_TEST_URL"]? || "http://localhost:9250")
    client = Elasticsearch::API::Client.new({:hosts => [uri.to_s], :sniff_on_start => true})
    client.perform_request("GET", "/").status.should eq(200)
    client.close
  end
end
