require "../support/fake_transport"

describe "Root document API query params (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "passes if_seq_no and if_primary_term on index, update and delete" do
    args = {:index => "i", :type => "_doc", :id => "1", :body => {"a" => "b"}, :if_seq_no => 3, :if_primary_term => 1}
    client.index(args)
    client.update({:index => "i", :id => "1", :body => {"doc" => {"a" => "b"}}, :if_seq_no => 3, :if_primary_term => 1})
    client.delete({:index => "i", :type => "_doc", :id => "1", :if_seq_no => 3, :if_primary_term => 1})

    client.recorder.requests.size.should eq 3
    client.recorder.requests.each do |r|
      r.params["if_seq_no"].should eq "3"
      r.params["if_primary_term"].should eq "1"
    end
  end

  it "passes require_alias on bulk" do
    client.bulk({:body => [{"index" => {"_index" => "i", "data" => {"a" => "b"}}}], :require_alias => true})
    client.recorder.last.params["require_alias"].should eq "true"
  end

  it "passes _source_includes on get" do
    client.get({:index => "i", :id => "1", :_source_includes => "title"})
    client.recorder.last.params["_source_includes"].should eq "title"
  end

  it "accepts op_type and require_alias on create" do
    client.create({:index => "i", :type => "_doc", :id => "1", :body => {"a" => "b"}, :op_type => "create", :require_alias => true})
    client.recorder.last.params.should eq({"op_type" => "create", "require_alias" => "true"})
  end

  it "rejects params that are not in the spec" do
    expect_raises(ArgumentError, "if_seq_no") do
      client.create({:index => "i", :type => "_doc", :id => "1", :body => {"a" => "b"}, :if_seq_no => 3})
    end
    expect_raises(ArgumentError, "_source_include") do
      client.get({:index => "i", :id => "1", :_source_include => "title"})
    end
    expect_raises(ArgumentError, "fields") do
      client.bulk({:body => "", :fields => "title"})
    end
    client.recorder.requests.should be_empty
  end
end
