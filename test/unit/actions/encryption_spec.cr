require "../support/fake_transport"

describe "Encryption: reset" do
  it "sends POST _encryption/_reset with accept_data_loss=true" do
    client = Elasticsearch::Test::FakeClient.new
    client.encryption.reset({:accept_data_loss => true})

    request = client.recorder.last
    request.method.should eq("POST")
    request.path.should eq("_encryption/_reset")
    request.params.should eq({"accept_data_loss" => "true"})
    request.body.should be_nil
  end

  it "sends master_timeout and timeout" do
    client = Elasticsearch::Test::FakeClient.new
    client.encryption.reset({:accept_data_loss => true, :master_timeout => "10s", :timeout => "20s"})

    client.recorder.last.params.should eq({"accept_data_loss" => "true", "master_timeout" => "10s", "timeout" => "20s"})
  end

  it "does not modify the caller's arguments" do
    client = Elasticsearch::Test::FakeClient.new
    arguments = {:accept_data_loss => true, :timeout => "20s"}
    client.encryption.reset(arguments)

    arguments.should eq({:accept_data_loss => true, :timeout => "20s"})
  end

  it "raises before any request unless accept_data_loss is exactly true" do
    client = Elasticsearch::Test::FakeClient.new

    expect_raises(ArgumentError, "accept_data_loss") { client.encryption.reset }
    expect_raises(ArgumentError, "accept_data_loss") { client.encryption.reset({:timeout => "20s"}) }
    expect_raises(ArgumentError, "accept_data_loss") { client.encryption.reset({:accept_data_loss => false}) }
    expect_raises(ArgumentError, "accept_data_loss") { client.encryption.reset({:accept_data_loss => "true"}) }
    expect_raises(ArgumentError, "accept_data_loss") { client.encryption.reset({:accept_data_loss => nil}) }

    client.recorder.requests.should be_empty
  end

  it "rejects unknown parameters" do
    client = Elasticsearch::Test::FakeClient.new

    expect_raises(ArgumentError, "wait_for_completion") do
      client.encryption.reset({:accept_data_loss => true, :wait_for_completion => true})
    end

    client.recorder.requests.should be_empty
  end
end
