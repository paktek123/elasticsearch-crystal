require "../support/fake_transport"

describe "Inference request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "lists endpoints with no path arguments" do
    client.inference.get
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_inference"
    r.params.should be_empty
  end

  it "gets one endpoint without sending path arguments as query params" do
    client.inference.get({:task_type => "sparse_embedding", :inference_id => "my-id"})
    r = client.recorder.last
    r.path.should eq "_inference/sparse_embedding/my-id"
    r.params.should be_empty
  end

  it "creates an endpoint without task_type" do
    client.inference.put({:inference_id => "my-id", :body => {"service" => "elser"}, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_inference/my-id"
    r.body.should eq %({"service":"elser"})
    r.params.should eq({"timeout" => "5s"})
  end

  it "never puts the body into the params" do
    client.inference.put({:inference_id => "my-id", :body => {"service_settings" => {"api_key" => "k"}}})
    client.recorder.last.params.has_key?("body").should be_false
  end

  it "updates and deletes with an optional task_type" do
    client.inference.update({:inference_id => "my-id", :body => {"a" => "b"}})
    client.recorder.last.path.should eq "_inference/my-id/_update"
    client.inference.update({:task_type => "rerank", :inference_id => "my-id", :body => {"a" => "b"}})
    client.recorder.last.path.should eq "_inference/rerank/my-id/_update"
    client.inference.delete({:inference_id => "my-id", :force => true})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_inference/my-id"
    r.params.should eq({"force" => "true"})
  end

  it "performs inference and the task-type wrappers" do
    client.inference.inference({:inference_id => "my-id", :body => {"input" => "x"}})
    client.recorder.last.method.should eq "POST"
    client.recorder.last.path.should eq "_inference/my-id"
    client.inference.rerank({:inference_id => "my-id", :body => {"input" => "x"}})
    client.recorder.last.path.should eq "_inference/rerank/my-id"
    client.inference.text_embedding({:inference_id => "my-id", :body => {"input" => "x"}})
    client.recorder.last.path.should eq "_inference/text_embedding/my-id"
    client.inference.sparse_embedding({:inference_id => "my-id", :body => {"input" => "x"}})
    client.recorder.last.path.should eq "_inference/sparse_embedding/my-id"
    client.inference.completion({:inference_id => "my-id", :body => {"input" => "x"}})
    client.recorder.last.path.should eq "_inference/completion/my-id"
  end

  it "performs embedding inference with a timeout and body" do
    body = {"input" => ["a", "b"], "input_type" => "search", "task_settings" => {"k" => "v"}}
    client.inference.embedding({:inference_id => "my/id", :body => body, :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_inference/embedding/my%2Fid"
    r.params.should eq({"timeout" => "10s"})
    r.body.should eq body.to_json
  end

  it "performs the 9.6 chat completion, decision and document extraction APIs" do
    body = {"input" => "x"}
    # Actions delete keys from the hash they are given, so each call gets its own.
    args = -> { {:inference_id => "my/id", :body => body, :timeout => "10s"} }
    {
      "chat_completion"     => -> { client.inference.chat_completion(args.call) },
      "decision"            => -> { client.inference.decision(args.call) },
      "document_extraction" => -> { client.inference.document_extraction(args.call) },
    }.each do |task_type, call|
      call.call
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_inference/#{task_type}/my%2Fid"
      r.params.should eq({"timeout" => "10s"})
      r.body.should eq body.to_json
    end
  end

  it "requires inference_id and body for the 9.6 APIs" do
    expect_raises(ArgumentError, "inference_id") { client.inference.chat_completion({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError, "inference_id") { client.inference.decision({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError, "inference_id") { client.inference.document_extraction({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError, "body") { client.inference.chat_completion({:inference_id => "i"}) }
    expect_raises(ArgumentError, "body") { client.inference.decision({:inference_id => "i"}) }
    expect_raises(ArgumentError, "body") { client.inference.document_extraction({:inference_id => "i"}) }
    client.recorder.requests.should be_empty
  end

  it "requires inference_id and body for embedding" do
    expect_raises(ArgumentError, "Required argument 'inference_id' missing") do
      client.inference.embedding({:body => {"input" => "a"}})
    end
    expect_raises(ArgumentError, "Required argument 'body' missing") do
      client.inference.embedding({:inference_id => "my-id"})
    end
    client.recorder.requests.should be_empty
  end

  it "lists the endpoints of a task type with _all, not as an inference ID" do
    client.inference.get({:task_type => "sparse_embedding"})
    client.recorder.last.path.should eq "_inference/sparse_embedding/_all"
  end

  it "rejects dot segments in path arguments" do
    expect_raises(ArgumentError) { client.inference.get({:task_type => "sparse_embedding", :inference_id => ".."}) }
    expect_raises(ArgumentError) { client.inference.put({:inference_id => ".", :body => {"service" => "elser"}}) }
    expect_raises(ArgumentError) { client.inference.delete({:inference_id => ".."}) }
  end

  it "percent-encodes path segments" do
    client.inference.get({:task_type => "a/b", :inference_id => "x?force=true#"})
    client.recorder.last.path.should eq "_inference/a%2Fb/x%3Fforce%3Dtrue%23"
  end

  it "rejects missing or blank inference_id" do
    expect_raises(ArgumentError) { client.inference.delete({:task_type => "my-endpoint"}) }
    expect_raises(ArgumentError) { client.inference.delete({:task_type => "my-endpoint", :inference_id => ""}) }
    expect_raises(ArgumentError) { client.inference.put({:inference_id => " ", :body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.inference.rerank({:body => {"input" => "a"}}) }
    client.recorder.requests.should be_empty
  end

  it "requires a body for put, update and inference" do
    expect_raises(ArgumentError) { client.inference.put({:inference_id => "i"}) }
    expect_raises(ArgumentError) { client.inference.update({:inference_id => "i"}) }
    expect_raises(ArgumentError) { client.inference.inference({:inference_id => "i"}) }
  end

  it "puts the region policy with its body and no params" do
    client.inference.put_region_policy({:body => {"region_policy" => {"a" => "b"}}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_inference/_region_policy"
    r.body.should eq %({"region_policy":{"a":"b"}})
    r.params.should be_empty
  end

  it "sends force as true or false when putting the region policy" do
    {true, false}.each do |force|
      client.inference.put_region_policy({:body => {"region_policy" => {"a" => "b"}}, :force => force})
      client.recorder.last.params.should eq({"force" => force.to_s})
    end
  end

  it "requires a body to put the region policy" do
    expect_raises(ArgumentError, "body") { client.inference.put_region_policy }
    expect_raises(ArgumentError, "body") { client.inference.put_region_policy({:force => true}) }
    client.recorder.requests.should be_empty
  end

  it "gets and deletes the region policy" do
    client.inference.get_region_policy
    client.inference.delete_region_policy
    client.recorder.requests.map(&.method).should eq ["GET", "DELETE"]
    client.recorder.requests.each do |r|
      r.path.should eq "_inference/_region_policy"
      r.params.should be_empty
      r.body.should be_nil
    end
  end

  it "creates service endpoints at the task type and inference ID path" do
    body = {"service" => "openai", "service_settings" => {"model_id" => "m"}}
    client.inference.put_openai({:task_type => "text_embedding", :inference_id => "my-id", :body => body, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_inference/text_embedding/my-id"
    r.params.should eq({"timeout" => "5s"})
    r.body.should eq body.to_json
    client.inference.put_elasticsearch({:task_type => "rerank", :inference_id => "my/id", :body => body})
    client.recorder.last.path.should eq "_inference/rerank/my%2Fid"
    client.inference.put_hugging_face({:task_type => "a/b", :inference_id => "x?y", :body => body})
    client.recorder.last.path.should eq "_inference/a%2Fb/x%3Fy"
  end

  it "has a working put_<service> method for every listed service" do
    args = {:task_type => "completion", :inference_id => "my-id", :body => {"a" => "b"}}
    {% for service in Elasticsearch::API::Inference::Actions::PUT_SERVICES %}
      client.inference.put_{{service.id}}(args.dup)
    {% end %}
    requests = client.recorder.requests
    requests.size.should eq 26
    requests.each do |r|
      r.method.should eq "PUT"
      r.path.should eq "_inference/completion/my-id"
    end
  end

  it "requires task_type, inference_id and body for a service endpoint" do
    body = {"service" => "openai"}
    expect_raises(ArgumentError, "Required argument 'task_type' missing") do
      client.inference.put_openai({:inference_id => "my-id", :body => body})
    end
    expect_raises(ArgumentError, "Required argument 'inference_id' missing") do
      client.inference.put_openai({:task_type => "completion", :body => body})
    end
    expect_raises(ArgumentError, "Required argument 'body' missing") do
      client.inference.put_openai({:task_type => "completion", :inference_id => "my-id"})
    end
    expect_raises(ArgumentError, "Argument 'task_type' must not be '.' or '..'") do
      client.inference.put_openai({:task_type => "..", :inference_id => "my-id", :body => body})
    end
    client.recorder.requests.should be_empty
  end
end
