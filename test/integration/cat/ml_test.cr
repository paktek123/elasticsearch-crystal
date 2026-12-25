require "../../spec_helper"

# Skips when ML is not usable: not covered by the license, or disabled on the node.
private def when_ml_available(&)
  yield
rescue ex : Elasticsearch::AuthorizationError | Elasticsearch::BadRequestError
  message = ex.message.to_s
  raise ex unless message.includes?("license") || message.includes?("no handler found")
  puts "Skipping ML cat spec: #{message}"
end

describe "Cat: ML" do
  client = Elasticsearch::Test.client

  it "ml_jobs returns JSON" do
    when_ml_available do
      client.cat.ml_jobs({:format => "json"}).as(JSON::Any).as_a
    end
  end

  it "ml_datafeeds returns JSON" do
    when_ml_available do
      client.cat.ml_datafeeds({:format => "json"}).as(JSON::Any).as_a
    end
  end

  it "ml_data_frame_analytics returns JSON" do
    when_ml_available do
      client.cat.ml_data_frame_analytics({:format => "json"}).as(JSON::Any).as_a
    end
  end

  it "ml_trained_models returns JSON" do
    when_ml_available do
      client.cat.ml_trained_models({:format => "json"}).as(JSON::Any).as_a
    end
  end
end
