require "../support/fake_transport"

describe "knn_eval (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new
  body = {"field" => "vec", "k" => 10, "query_source" => {"from" => "docs", "size" => 5}, "knn_settings" => [{"visit_percentage" => 1}]}

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "POSTs the body to /{index}/_knn_eval" do
    client.knn_eval({:index => "vectors", :body => body})
    request = client.recorder.last
    request.method.should eq "POST"
    request.path.should eq "vectors/_knn_eval"
    request.body.should eq body.to_json
    request.params.should be_empty
  end

  it "uses GET without a body" do
    client.knn_eval({:index => "vectors"})
    client.recorder.last.method.should eq "GET"
    client.recorder.last.body.should be_nil
  end

  it "escapes each index of a comma-separated list or an array" do
    client.knn_eval({:index => "a b,c/d"})
    client.recorder.last.path.should eq "a%20b,c%2Fd/_knn_eval"

    client.knn_eval({:index => ["a", "b?"]})
    client.recorder.last.path.should eq "a,b%3F/_knn_eval"
  end

  it "sends the query params of the specification" do
    client.knn_eval({:index => "i", :ignore_unavailable => true, :allow_no_indices => false,
                     :expand_wildcards => ["open", "hidden"], :wait_for_completion => false})
    client.recorder.last.params.should eq({"ignore_unavailable" => "true", "allow_no_indices" => "false",
                                           "expand_wildcards" => "open,hidden", "wait_for_completion" => "false"})
  end

  it "requires an index and sends nothing without one" do
    expect_raises(ArgumentError) { client.knn_eval({:body => body}) }
    expect_raises(ArgumentError) { client.knn_eval({:index => ""}) }
    expect_raises(ArgumentError) { client.knn_eval({:index => ".."}) }
    client.recorder.requests.should be_empty
  end

  it "rejects unknown query params" do
    expect_raises(ArgumentError) { client.knn_eval({:index => "i", :routing => "r"}) }
  end

  it "leaves the arguments of the caller intact" do
    arguments = {:index => "i", :body => body, :wait_for_completion => true}
    client.knn_eval(arguments)
    arguments.keys.should eq [:index, :body, :wait_for_completion]
  end
end
