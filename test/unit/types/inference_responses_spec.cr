require "../support/fake_transport"

# Response shapes from the specification's inference/_types/Results.ts.
module TypedInferenceResponsesSpec
  ARGS = {:inference_id => "my-id", :body => {"input" => "x"}}

  def self.client(body : String)
    client = Elasticsearch::Test::FakeClient.new
    client.recorder.requests.clear
    # The real transport hands JSON bodies to the actions already parsed.
    client.recorder.response = Elasticsearch::API::Common::JsonResponse.new(200, JSON.parse(body), HTTP::Headers.new)
    client
  end
end

describe "Typed inference responses" do
  it "text_embedding_as parses float embeddings and tolerates unknown fields" do
    client = TypedInferenceResponsesSpec.client(%({"text_embedding":[{"embedding":[0.5,-1,2.5e-3],"new":1}],"meta":{}}))
    r = client.inference.text_embedding_as({:inference_id => "my-id", :body => {"input" => "x"}, :timeout => "5s"})
    r.text_embedding.not_nil!.first.embedding.should eq [0.5, -1.0, 0.0025]
    r.text_embedding_bytes.should be_nil
    r.text_embedding_bits.should be_nil

    request = client.recorder.last
    request.method.should eq "POST"
    request.path.should eq "_inference/text_embedding/my-id"
    request.params.should eq({"timeout" => "5s"})
    request.body.should eq %({"input":"x"})
  end

  it "text_embedding_as parses byte and bit embeddings" do
    client = TypedInferenceResponsesSpec.client(%({"text_embedding_bytes":[{"embedding":[-128,0,127]}]}))
    r = client.inference.text_embedding_as(TypedInferenceResponsesSpec::ARGS.dup)
    r.text_embedding_bytes.not_nil!.first.embedding.should eq [-128_i8, 0_i8, 127_i8]
    r.text_embedding.should be_nil

    client = TypedInferenceResponsesSpec.client(%({"text_embedding_bits":[{"embedding":[-85,3]}]}))
    r = client.inference.text_embedding_as(TypedInferenceResponsesSpec::ARGS.dup)
    r.text_embedding_bits.not_nil!.first.embedding.should eq [-85_i8, 3_i8]
    r.text_embedding_bytes.should be_nil
  end

  it "sparse_embedding_as parses token weights" do
    client = TypedInferenceResponsesSpec.client(%({"sparse_embedding":[{"is_truncated":false,"embedding":{"crystal":2.5,"ruby":1}}]}))
    item = client.inference.sparse_embedding_as(TypedInferenceResponsesSpec::ARGS.dup).sparse_embedding.first
    item.is_truncated.should be_false
    item.embedding.should eq({"crystal" => 2.5, "ruby" => 1.0})
    client.recorder.last.path.should eq "_inference/sparse_embedding/my-id"
  end

  it "rerank_as parses ranked documents with and without text" do
    client = TypedInferenceResponsesSpec.client(%({"rerank":[{"index":1,"relevance_score":0.98,"text":"crystal"},{"index":0,"relevance_score":0.1}]}))
    docs = client.inference.rerank_as(TypedInferenceResponsesSpec::ARGS.dup).rerank
    docs.map(&.index).should eq [1, 0]
    docs.map(&.relevance_score).should eq [0.98, 0.1]
    docs.map(&.text).should eq ["crystal", nil]
    client.recorder.last.path.should eq "_inference/rerank/my-id"
  end

  it "completion_as parses results" do
    client = TypedInferenceResponsesSpec.client(%({"completion":[{"result":"A language."}]}))
    r = client.inference.completion_as(TypedInferenceResponsesSpec::ARGS.dup)
    r.completion.map(&.result).should eq ["A language."]
    client.recorder.last.path.should eq "_inference/completion/my-id"
  end

  it "raises ArgumentError for an error body" do
    body = %({"error":{"type":"resource_not_found_exception","reason":"Inference endpoint not found [my-id]"},"status":404})
    args = -> { TypedInferenceResponsesSpec::ARGS.dup }
    inference = TypedInferenceResponsesSpec.client(body).inference
    [
      -> { inference.text_embedding_as(args.call); nil },
      -> { inference.sparse_embedding_as(args.call); nil },
      -> { inference.rerank_as(args.call); nil },
      -> { inference.completion_as(args.call); nil },
    ].each do |call|
      expect_raises(ArgumentError, "resource_not_found_exception Inference endpoint not found") { call.call }
    end
  end
end
