require "./scroll_test"

# Request shape of async_search.submit through the real transport (local HTTP::Server).
module Elasticsearch
  module Test
    describe "async_search.submit (wire)" do
      it "sends query params in the URL and the search body only in the body" do
        with_recording_server do |client, req|
          client.async_search.submit({:index => "i", :body => {"query" => {"match_all" => {} of String => String}}, :wait_for_completion_timeout => "0s", :keep_alive => "1d"})
          req.method.should eq "POST"
          uri = URI.parse(req.resource)
          uri.path.should eq "/i/_async_search"
          params = HTTP::Params.parse(uri.query || "")
          params["wait_for_completion_timeout"].should eq "0s"
          params["keep_alive"].should eq "1d"
          params.has_key?("body").should be_false
          params.has_key?("index").should be_false
          req.resource.should_not contain("match_all")
          req.content_type.should eq "application/json"
          JSON.parse(req.body).as_h.keys.should eq ["query"]
        end
      end
    end
  end
end
