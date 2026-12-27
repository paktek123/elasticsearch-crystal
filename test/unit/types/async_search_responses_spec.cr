require "../../spec_helper_base"
require "../support/fake_transport"

module TypedAsyncResponsesSpec
  record Book, title : String do
    include JSON::Serializable
  end

  # Hand-written fixtures with fake values, following the response shapes of
  # ES 8.19 / 9.6 in elasticsearch-specification.
  SHARDS = %("_shards":{"total":1,"successful":1,"skipped":0,"failed":0})
  HITS   = %("hits":{"total":{"value":1,"relation":"eq"},"max_score":1.0,"hits":[{"_index":"books","_id":"1","_score":1.0,"_source":{"title":"Fake"}}]})
  SEARCH = %({"took":3,"timed_out":false,#{SHARDS},#{HITS}})
  TIMES  = %("start_time_in_millis":1700000000000,"expiration_time_in_millis":1700000432000)

  RUNNING_8 = %({"id":"fakeid8","is_partial":true,"is_running":true,#{TIMES},
    "response":{"took":1,"timed_out":false,"num_reduce_phases":0,
      "_shards":{"total":3,"successful":0,"skipped":0,"failed":0},
      "hits":{"total":{"value":0,"relation":"gte"},"max_score":null,"hits":[]}}})

  # Completed within the wait time, so nothing was stored and there is no id.
  COMPLETED_9 = %({"is_partial":false,"is_running":false,#{TIMES},"completion_time_in_millis":1700000000009,
    "response":#{SEARCH},"some_9x_field":1})

  STATUS_8 = %({"id":"fakeid8","is_partial":true,"is_running":true,#{TIMES},
    "_shards":{"total":3,"successful":1,"skipped":0,"failed":0}})

  STATUS_9 = %({"id":"fakeid9","is_partial":false,"is_running":false,#{TIMES},"completion_time_in_millis":1700000000009,
    #{SHARDS},"completion_status":200,"_clusters":{"total":1},"some_9x_field":true})

  def self.client(body : String)
    c = Elasticsearch::Test::FakeClient.new
    c.recorder.response = Elasticsearch::API::Common::JsonResponse.new(200, JSON.parse(body), HTTP::Headers.new)
    c
  end
end

describe "Elasticsearch::Types async_search, template and reindex responses" do
  book = TypedAsyncResponsesSpec::Book

  it "async_search.submit_as parses a search that is still running (8.19)" do
    client = TypedAsyncResponsesSpec.client(TypedAsyncResponsesSpec::RUNNING_8)
    r = client.async_search.submit_as(book, {:index => "books"})
    client.recorder.last.path.should eq "books/_async_search"
    r.id.should eq "fakeid8"
    r.is_running.should be_true
    r.is_partial.should be_true
    r.completion_time_in_millis.should be_nil
    r.response.hits.hits.should be_empty
    r.response.hits.total.not_nil!.relation.should eq "gte"
  end

  it "async_search.get_as parses a completed search without an id (9.6)" do
    client = TypedAsyncResponsesSpec.client(TypedAsyncResponsesSpec::COMPLETED_9)
    r = client.async_search.get_as(book, {:id => "x"})
    client.recorder.last.path.should eq "_async_search/x"
    r.id.should be_nil
    r.is_running.should be_false
    r.start_time_in_millis.should eq 1700000000000
    r.expiration_time_in_millis.should eq 1700000432000
    r.completion_time_in_millis.should eq 1700000000009
    r.response.hits.hits.first.source.not_nil!.title.should eq "Fake"
    r.json_unmapped["some_9x_field"].as_i.should eq 1
  end

  it "async_search.status_as parses running and completed searches" do
    r = TypedAsyncResponsesSpec.client(TypedAsyncResponsesSpec::STATUS_8).async_search.status_as({:id => "x"})
    r.shards.total.should eq 3
    r.completion_status.should be_nil

    client = TypedAsyncResponsesSpec.client(TypedAsyncResponsesSpec::STATUS_9)
    r = client.async_search.status_as({:id => "x"})
    client.recorder.last.path.should eq "_async_search/status/x"
    r.completion_status.should eq 200
    r.completion_time_in_millis.should eq 1700000000009
  end

  it "search_template_as and msearch_template_as parse hits" do
    client = TypedAsyncResponsesSpec.client(TypedAsyncResponsesSpec::SEARCH)
    client.search_template_as(book, {:index => "books", :body => {"id" => "t"}}).hits.hits.size.should eq 1
    client.recorder.last.path.should eq "books/_search/template"

    client = TypedAsyncResponsesSpec.client(%({"took":1,"responses":[#{TypedAsyncResponsesSpec::SEARCH},
      {"error":{"type":"boom_exception","reason":"x"},"status":400}]}))
    r = client.msearch_template_as(book, {:body => [{} of String => String]})
    client.recorder.last.path.should eq "_msearch/template"
    r.responses[0].should be_a(Elasticsearch::Types::SearchResponse(TypedAsyncResponsesSpec::Book))
    r.responses[1].should be_a(Elasticsearch::Types::MsearchError)
  end

  it "reindex_as parses a finished reindex and a task" do
    body = {"source" => {"index" => "a"}, "dest" => {"index" => "b"}}
    client = TypedAsyncResponsesSpec.client(%({"took":5,"timed_out":false,"total":2,"created":2,"updated":0,"batches":1,"failures":[]}))
    r = client.reindex_as({:body => body})
    r.created.should eq 2
    r.task.should be_nil

    r = TypedAsyncResponsesSpec.client(%({"task":"node:1"})).reindex_as({:body => body, :wait_for_completion => "false"})
    r.task.should eq "node:1"
    r.created.should be_nil
    r.total.should be_nil
  end
end
