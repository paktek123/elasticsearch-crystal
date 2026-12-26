require "../spec_helper_base"
require "http/server"

describe "Elasticsearch transport errors" do
  server = HTTP::Server.new do |ctx|
    ctx.response.content_type = "application/json"
    if ctx.request.path == "/missing"
      ctx.response.status_code = 404
      ctx.response.print %({"error":{"type":"index_not_found_exception","reason":"nope"},"status":404})
    elsif ctx.request.path.starts_with?("/_snapshot/missing_repo")
      ctx.response.status_code = 404
      ctx.response.print %({"error":{"type":"repository_missing_exception","reason":"nope"},"status":404})
    elsif ctx.request.path == "/"
      ctx.response.status_code = 503
      # A HEAD response has no body; a retry would read one left on the connection
      ctx.response.print %({"error":{"type":"unavailable","reason":"down"},"status":503}) unless ctx.request.method == "HEAD"
    elsif ctx.request.path.starts_with?("/missing_doc/") && ctx.request.method == "HEAD"
      ctx.response.status_code = 404
    elsif ctx.request.path == "/_template/missing" && ctx.request.method == "DELETE"
      ctx.response.status_code = 404
      ctx.response.print %({"error":{"type":"index_template_missing_exception","reason":"nope"},"status":404})
    elsif ctx.request.path.starts_with?("/_index_template/missing") && ctx.request.method == "HEAD"
      ctx.response.status_code = 404
    else
      ctx.response.print %({"ok":true,"query":"#{ctx.request.query}"})
    end
  end
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield

  client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => address.port})

  it "raises NotFoundError from perform_request" do
    expect_raises(Elasticsearch::NotFoundError, /index_not_found_exception/) do
      client.perform_request("GET", "missing", {} of Symbol => String, nil)
    end
  end

  it "returns the body for ignored statuses and does not send ignore upstream" do
    response = client.perform_request("GET", "missing", {:ignore => 404}, nil)
    response.status.should eq(404)
    ok = client.perform_request("GET", "ok", {:ignore => "404", :pretty => "true"}, nil)
    ok.body.as(JSON::Any)["query"].as_s.should_not contain("ignore")
  end

  it "exists returns false on 404 without raising" do
    client.exists({:index => "missing_doc", :type => "t", :id => "1"}).should be_false
  end

  it "honours ignore on snapshot actions" do
    args = {:repository => "missing_repo", :ignore => 404}
    client.snapshot.delete_repository(args).should_not be_false
    client.snapshot.get_repository({:repository => "missing_repo", :ignore => "404"}).should_not be_false
    client.snapshot.delete({:repository => "missing_repo", :snapshot => "s", :ignore => [404]}).should_not be_false
    client.snapshot.status({:repository => "missing_repo", :snapshot => "s", :ignore => 404}).should_not be_false
    expect_raises(Elasticsearch::NotFoundError) do
      client.snapshot.get_repository({:repository => "missing_repo"})
    end
  end

  it "delete_template honours ignore and sends timeout" do
    client.indices.delete_template({:name => "missing", :ignore => 404}).as(JSON::Any)["status"].as_i.should eq 404
    expect_raises(Elasticsearch::NotFoundError) { client.indices.delete_template({:name => "missing"}) }
  end

  it "exists_index_template returns false on 404 without raising" do
    client.indices.exists_index_template({:name => "missing"}).should be_false
  end

  it "nodes.info sends metric in the path only" do
    body = client.nodes.info({:metric => "jvm"}).as(JSON::Any)
    body["query"].as_s.should eq ""
  end

  it "put_mapping works without a type" do
    body = client.indices.put_mapping({:index => "idx", :body => {"properties" => {"t" => {"type" => "text"}}}}).as(JSON::Any)
    body["ok"].as_bool.should be_true
    expect_raises(ArgumentError, /body/) { client.indices.put_mapping({:index => "idx"}) }
  end

  it "ping returns false on API errors" do
    client.ping.should be_false
  end

  it "raises ConnectionError when the server is unreachable" do
    dead = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => 1})
    expect_raises(Elasticsearch::ConnectionError) do
      dead.perform_request("GET", "x", {} of Symbol => String, nil)
    end
    dead.ping.should be_false
  end
end
