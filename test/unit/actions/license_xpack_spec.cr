require "../support/fake_transport"

describe "License and X-Pack request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  describe "license" do
    it "get: GET _license with params" do
      client.license.get({:local => "true"})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_license"
      r.params["local"].should eq "true"
      r.body.should be_nil
    end

    it "post: PUT _license with the license as body" do
      client.license.post({:body => {"licenses" => ["x"]}, :acknowledge => "true"})
      r = client.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "_license"
      r.params["acknowledge"].should eq "true"
      r.params.has_key?("body").should be_false
      r.body.should eq %({"licenses":["x"]})
    end

    it "post: raises ArgumentError without a body" do
      expect_raises(ArgumentError, "Required argument 'body' missing") do
        client.license.post
      end
    end

    it "delete: DELETE _license" do
      client.license.delete
      r = client.recorder.last
      r.method.should eq "DELETE"
      r.path.should eq "_license"
    end

    it "get_basic_status: GET _license/basic_status" do
      client.license.get_basic_status
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_license/basic_status"
    end

    it "get_trial_status: GET _license/trial_status" do
      client.license.get_trial_status
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_license/trial_status"
    end

    it "post_start_basic: POST _license/start_basic" do
      client.license.post_start_basic({:acknowledge => "true"})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_license/start_basic"
      r.params["acknowledge"].should eq "true"
    end

    it "post_start_trial: POST _license/start_trial" do
      client.license.post_start_trial({:acknowledge => "true"})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_license/start_trial"
      r.params["acknowledge"].should eq "true"
    end
  end

  describe "xpack" do
    it "info: GET _xpack with params" do
      client.xpack.info({:categories => "build"})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_xpack"
      r.params["categories"].should eq "build"
    end

    it "usage: GET _xpack/usage" do
      client.xpack.usage
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_xpack/usage"
    end
  end
end
