require "../support/fake_transport"

describe "list arguments made only of commas" do
  it "are treated as blank" do
    client = Elasticsearch::Test::FakeClient.new
    expect_raises(ArgumentError, "must not be nil or blank") do
      client.indices.delete({:index => [","]})
    end
  end
end
