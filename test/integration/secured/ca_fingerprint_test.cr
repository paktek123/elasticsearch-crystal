require "../../spec_helper_base"

# Integration test for `:ca_fingerprint` against a secured cluster (ES 8.x/9.x default install).
#
# Skipped unless ELASTIC_PASSWORD and ES_CA_FINGERPRINT are set. ES_CA_FINGERPRINT is the
# SHA-256 fingerprint printed by the setup (or of http_ca.crt). Optional: ES_SECURE_HOST
# (default localhost), ES_SECURE_PORT (default 9200).
describe "Secured cluster with ca_fingerprint" do
  password = ENV["ELASTIC_PASSWORD"]?
  fingerprint = ENV["ES_CA_FINGERPRINT"]?

  if password.nil? || fingerprint.nil?
    pending "connects with a pinned fingerprint (ELASTIC_PASSWORD or ES_CA_FINGERPRINT not set)" { }
  else
    it "connects when the fingerprint matches and fails when it does not" do
      host = ENV.fetch("ES_SECURE_HOST", "localhost")
      port = ENV.fetch("ES_SECURE_PORT", "9200").to_i
      subject = Elasticsearch::Test::Client.new(Elasticsearch::API::Common::Settings{
        :scheme         => "https",
        :host           => host,
        :port           => port,
        :user           => "elastic",
        :password       => password,
        :ca_fingerprint => fingerprint,
      })
      subject.info.should_not be_nil

      wrong = Elasticsearch::Test::Client.new(Elasticsearch::API::Common::Settings{
        :scheme         => "https",
        :host           => host,
        :port           => port,
        :user           => "elastic",
        :password       => password,
        :ca_fingerprint => "00" * 32,
      })
      expect_raises(Elasticsearch::ConnectionError, /:ca_fingerprint/) { wrong.info }
    end
  end
end
