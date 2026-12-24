require "../support/fake_transport"

describe "Root search API query params (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "search sends track_total_hits" do
    client.search({:index => "i", :track_total_hits => true})
    client.recorder.last.params["track_total_hits"].should eq "true"
  end

  it "count sends terminate_after" do
    client.count({:index => "i", :terminate_after => 10})
    client.recorder.last.params["terminate_after"].should eq "10"
  end

  it "delete_by_query sends max_docs" do
    client.delete_by_query({:index => "i", :max_docs => 5})
    client.recorder.last.params["max_docs"].should eq "5"
  end

  it "update_by_query sends slices" do
    client.update_by_query({:index => "i", :slices => "auto"})
    client.recorder.last.params["slices"].should eq "auto"
  end

  it "rejects params removed from the spec" do
    expect_raises(ArgumentError) { client.search({:index => "i", :_source_include => "a"}) }
    expect_raises(ArgumentError) { client.delete_by_query({:index => "i", :size => 5}) }
    expect_raises(ArgumentError) { client.update_by_query({:index => "i", :size => 5}) }
  end
end
