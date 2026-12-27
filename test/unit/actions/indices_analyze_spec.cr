require "../support/fake_transport"

describe "Indices analyze (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "sends text and analyzer in the body" do
    client.indices.analyze({:text => "Foo Bar", :analyzer => "standard"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_analyze"
    r.params.should be_empty
    JSON.parse(r.body.not_nil!).should eq JSON.parse(%({"text":"Foo Bar","analyzer":"standard"}))
  end

  it "sends every option as a body field and keeps common params in the query" do
    client.indices.analyze({
      :index => "i", :attributes => "keyword,type", :char_filter => ["html_strip"], :explain => true,
      :field => "title", :filter => "lowercase", :normalizer => "n", :text => "a", :tokenizer => "standard",
      :pretty => true,
    })
    r = client.recorder.last
    r.path.should eq "i/_analyze"
    r.params.should eq({"pretty" => "true"})
    JSON.parse(r.body.not_nil!).should eq JSON.parse(%({
      "attributes": ["keyword", "type"], "char_filter": ["html_strip"], "explain": true, "field": "title",
      "filter": ["lowercase"], "normalizer": "n", "text": "a", "tokenizer": "standard"
    }))
  end

  it "maps the filter and char filter aliases" do
    client.indices.analyze({:text => "a", :filters => "lowercase", :token_filters => ["stop"], :char_filters => "html_strip,mapping"})
    body = JSON.parse(client.recorder.last.body.not_nil!)
    body["filter"].should eq JSON.parse(%(["lowercase","stop"]))
    body["char_filter"].should eq JSON.parse(%(["html_strip","mapping"]))
  end

  it "does not split text on commas and accepts an Array of texts" do
    client.indices.analyze({:text => "a, b"})
    JSON.parse(client.recorder.last.body.not_nil!)["text"].should eq "a, b"

    client.indices.analyze({:text => ["a, b", "c"]})
    JSON.parse(client.recorder.last.body.not_nil!)["text"].should eq JSON.parse(%(["a, b","c"]))
  end

  it "raises when :body is combined with an option" do
    expect_raises(ArgumentError, "body") do
      client.indices.analyze({:body => {"text" => "a"}, :analyzer => "standard"})
    end
    client.recorder.requests.should be_empty
  end

  it "sends :body unchanged" do
    client.indices.analyze({:index => "i", :body => {"text" => "a"}})
    r = client.recorder.last
    r.path.should eq "i/_analyze"
    r.params.should be_empty
    r.body.should eq %({"text":"a"})
  end

  it "sends no body when there is nothing to send" do
    client.indices.analyze
    client.recorder.last.body.should be_nil
  end

  it "rejects :prefer_local" do
    expect_raises(ArgumentError) { client.indices.analyze({:text => "a", :prefer_local => true}) }
  end

  it "does not change the arguments of the caller" do
    arguments = {:index => "i", :text => "a"}
    client.indices.analyze(arguments)
    arguments.should eq({:index => "i", :text => "a"})
  end
end
