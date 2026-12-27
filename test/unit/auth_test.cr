require "spec"
require "../../src/elasticsearch/api"

describe Elasticsearch::API::Auth do
  describe ".authorization_header" do
    it "returns nil without auth settings" do
      Elasticsearch::API::Auth.authorization_header({:host => "localhost", :port => 9200} of Symbol => String | Int32).should be_nil
    end

    it "passes an encoded api key through" do
      settings = {:host => "localhost", :scheme => "https", :api_key => "VnVhQ2ZHY0JDZGJrUW0tZTVhT3g6dWkybHAyYXhUTm1zeWFrdzl0dk5udw=="} of Symbol => String | Int32
      Elasticsearch::API::Auth.authorization_header(settings).should eq "ApiKey VnVhQ2ZHY0JDZGJrUW0tZTVhT3g6dWkybHAyYXhUTm1zeWFrdzl0dk5udw=="
    end

    it "base64-encodes an api key id and api key pair" do
      settings = {:host => "localhost", :scheme => "https", :api_key_id => "VuaCfGcBCdbkQm-e5aOx", :api_key => "ui2lp2axTNmsyakw9tvNnw"} of Symbol => String | Int32
      Elasticsearch::API::Auth.authorization_header(settings).should eq "ApiKey VnVhQ2ZHY0JDZGJrUW0tZTVhT3g6dWkybHAyYXhUTm1zeWFrdzl0dk5udw=="
    end

    it "builds a bearer header" do
      settings = {:host => "localhost", :scheme => "https", :bearer_token => "my-token"} of Symbol => String | Int32
      Elasticsearch::API::Auth.authorization_header(settings).should eq "Bearer my-token"
    end

    it "rejects api key together with bearer token" do
      settings = {:host => "localhost", :scheme => "https", :api_key => "k", :bearer_token => "t"} of Symbol => String | Int32
      expect_raises(ArgumentError, /Only one of :api_key or :bearer_token/) do
        Elasticsearch::API::Auth.authorization_header(settings)
      end
    end

    it "rejects api_key_id without api_key" do
      settings = {:host => "localhost", :api_key_id => "id"} of Symbol => String | Int32
      expect_raises(ArgumentError, /:api_key_id requires :api_key/) do
        Elasticsearch::API::Auth.validate!(settings)
      end
    end

    it "rejects cloud_id together with host" do
      settings = {:host => "localhost", :cloud_id => "foo:YmFyLmNsb3VkLmVzLmlvJGFiYzEyMyQ0NTY3ODk="} of Symbol => String | Int32
      expect_raises(ArgumentError, /:cloud_id or :host/) do
        Elasticsearch::API::Auth.validate!(settings)
      end
    end

    it "rejects empty credentials" do
      expect_raises(ArgumentError, /must not be empty/) { Elasticsearch::API::Auth.validate!({:host => "h", :scheme => "https", :api_key => ""} of Symbol => String | Int32) }
      expect_raises(ArgumentError, /must not be empty/) { Elasticsearch::API::Auth.validate!({:host => "h", :scheme => "https", :bearer_token => ""} of Symbol => String | Int32) }
    end

    it "refuses credentials over plain http unless explicitly allowed" do
      settings = {:host => "localhost", :scheme => "http", :api_key => "k"} of Symbol => String | Int32 | Bool
      expect_raises(ArgumentError, /plain http/) { Elasticsearch::API::Auth.validate!(settings) }
      settings[:allow_insecure_auth] = true
      Elasticsearch::API::Auth.validate!(settings)
    end

    it "defaults to https when credentials are set" do
      Elasticsearch::API::Auth.base_url({:host => "localhost", :port => 9200, :api_key => "k"} of Symbol => String | Int32).should eq "https://localhost:9200"
    end

    it "sends the Authorization header and redacts credentials in inspect" do
      client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :bearer_token => "s3cret-token"})
      client.build_headers["Authorization"].should eq "Bearer s3cret-token"
      client.inspect.should_not contain("s3cret-token")
      client.to_s.should_not contain("s3cret-token")
      client.cat.inspect.should_not contain("s3cret-token")
    end

    it "redacts credentials from Client#settings, :headers, :password and :url" do
      client = Elasticsearch::API::Client.new({
        :host     => "localhost",
        :port     => 9200,
        :password => "pw-secret",
        :url      => "https://user:url-secret@localhost:9200",
        :headers  => {"Authorization" => "Basic hdr-secret"},
      })
      shown = client.settings
      shown[:password].should eq "[REDACTED]"
      shown[:host].should eq "localhost"
      [client.inspect, client.to_s, client.settings.inspect, client.cat.inspect].each do |text|
        text.should_not contain("pw-secret")
        text.should_not contain("url-secret")
        text.should_not contain("hdr-secret")
      end
      client.inspect.should contain("Authorization")
    end

    it "prints :url, :proxy and :hosts from the host on" do
      {"https://user:fa@ke@es.local:9200", "https://user:12/ke@es.local:9200", "https://user:fa%40ke@es.local:9200"}.each do |url|
        Elasticsearch::API::Auth.redact({:url => url})[:url].should eq "https://[REDACTED]@es.local:9200"
        Elasticsearch::API::Auth.redact({:proxy => url})[:proxy].should eq "https://[REDACTED]@es.local:9200"
        Elasticsearch::API::Auth.redact({:hosts => [url, "https://b:9200"]})[:hosts].should eq %(["https://[REDACTED]@es.local:9200", "https://b:9200"])
      end
      Elasticsearch::API::Auth.redact({:url => "https://es.local:9200"})[:url].should eq "https://es.local:9200"
    end

    it "is enforced when constructing a client" do
      expect_raises(ArgumentError) do
        Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :api_key => "k", :bearer_token => "t"} of Symbol => String | Int32)
      end
    end
  end

  describe ".parse_cloud_id" do
    it "decodes host and es uuid with default port 443" do
      Elasticsearch::API::Auth.parse_cloud_id("foo:YmFyLmNsb3VkLmVzLmlvJGFiYzEyMyQ0NTY3ODk=").should eq({"abc123.bar.cloud.es.io", 443})
    end

    it "decodes an optional port" do
      Elasticsearch::API::Auth.parse_cloud_id("foo:YmFyLmNsb3VkLmVzLmlvOjkyNDMkYWJjMTIzJDQ1Njc4OQ==").should eq({"abc123.bar.cloud.es.io", 9243})
    end

    it "accepts data without a kibana uuid" do
      Elasticsearch::API::Auth.parse_cloud_id("foo:YmFyLmNsb3VkLmVzLmlvJGFiYzEyMw==").should eq({"abc123.bar.cloud.es.io", 443})
    end

    it "rejects input without a colon" do
      expect_raises(ArgumentError, /expected "name:base64_data"/) { Elasticsearch::API::Auth.parse_cloud_id("nocolon") }
    end

    it "describes what is wrong with an invalid value" do
      {"fakename", "fakename:!!!", "fakename:YmFy", "fakename:" + Base64.strict_encode("host:99999$es")}.each do |value|
        error = expect_raises(ArgumentError, /Invalid :cloud_id/) { Elasticsearch::API::Auth.parse_cloud_id(value) }
        error.message.to_s.should_not contain("fakename")
      end
    end

    it "rejects invalid base64" do
      expect_raises(ArgumentError, /not valid base64/) { Elasticsearch::API::Auth.parse_cloud_id("foo:!!!") }
    end

    it "decodes the go-elasticsearch TestCloudID vectors" do
      enc = ->(s : String) { "name:" + Base64.strict_encode(s) }
      Elasticsearch::API::Auth.parse_cloud_id(enc.call("host$es_uuid$kibana_uuid")).should eq({"es_uuid.host", 443})
      Elasticsearch::API::Auth.parse_cloud_id(enc.call("host:9243$es_uuid$kibana_uuid")).should eq({"es_uuid.host", 9243})
      Elasticsearch::API::Auth.parse_cloud_id(enc.call("host$es_uuid$")).should eq({"es_uuid.host", 443})
      Elasticsearch::API::Auth.parse_cloud_id(enc.call("host$es_uuid")).should eq({"es_uuid.host", 443})
      expect_raises(ArgumentError) { Elasticsearch::API::Auth.parse_cloud_id("foobar") }
      expect_raises(ArgumentError) { Elasticsearch::API::Auth.parse_cloud_id("foobar:xxxxx") }
    end

    it "accepts a port on the es_uuid segment" do
      Elasticsearch::API::Auth.parse_cloud_id("name:" + Base64.strict_encode("host$es_uuid:9243$kibana")).should eq({"es_uuid.host", 9243})
    end

    it "rejects out-of-range ports and invalid host characters" do
      expect_raises(ArgumentError, /out of range/) { Elasticsearch::API::Auth.parse_cloud_id("n:" + Base64.strict_encode("host:99999$es")) }
      expect_raises(ArgumentError, /invalid characters/) { Elasticsearch::API::Auth.parse_cloud_id("n:" + Base64.strict_encode("evil.com#$x")) }
    end

    it "rejects decoded data without a separator" do
      expect_raises(ArgumentError, /host\$es_uuid/) { Elasticsearch::API::Auth.parse_cloud_id("foo:YmFy") }
    end
  end

  describe ".base_url" do
    it "forces https for cloud ids" do
      settings = {:cloud_id => "foo:YmFyLmNsb3VkLmVzLmlvJGFiYzEyMyQ0NTY3ODk="} of Symbol => String | Int32
      Elasticsearch::API::Auth.base_url(settings).should eq "https://abc123.bar.cloud.es.io:443"
    end

    it "uses http host and port otherwise" do
      Elasticsearch::API::Auth.base_url({:host => "localhost", :port => 9200} of Symbol => String | Int32).should eq "http://localhost:9200"
    end
  end
end
