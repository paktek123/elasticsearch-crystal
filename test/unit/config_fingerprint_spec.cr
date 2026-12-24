require "../spec_helper_base"
require "socket"
require "./support/pki"

# `:ca_fingerprint` parsing and certificate pinning. The handshake tests generate
# certificates with the `openssl` CLI and serve them from a local TLS server, so
# they need `openssl` on the PATH and are skipped without it.
module FingerprintSpec
  def self.config(extra = {} of Symbol => String)
    settings = Elasticsearch::API::Common::Settings{:scheme => "https"}
    extra.each { |key, value| settings[key] = value }
    Elasticsearch::API::Common::Config.new(settings)
  end

  # One request through the API client and its connection pool.
  def self.request(port : Int32, pin : String)
    client = Elasticsearch::API::Client.new({:scheme => "https", :host => "127.0.0.1", :port => port, :ca_fingerprint => pin})
    begin
      client.info
    ensure
      client.close
    end
  end

  def self.accepts(port, pin)
    request(port, pin).to_s.should contain "You Know, for Search"
  end

  def self.rejects(port, pin)
    error = expect_raises(Elasticsearch::ConnectionError, /:ca_fingerprint/) { request(port, pin) }
    error.cause.should be_a(OpenSSL::SSL::Error)
  end
end

describe "Elasticsearch::API::Common::Config :ca_fingerprint" do
  fingerprint = "AB:CD:" + ("0" * 60)

  describe "parsing" do
    it "accepts colons, lowercase and uppercase hex" do
      [fingerprint, "abcd" + ("0" * 60)].each do |value|
        FingerprintSpec.config({:ca_fingerprint => value}).ca_fingerprint.should eq("abcd" + ("0" * 60))
      end
    end

    it "is nil when not set" do
      Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings.new).ca_fingerprint.should be_nil
    end

    it "rejects values that are not 64 hex digits" do
      ["", "abcd", "zz" + ("0" * 62), ("0" * 66), "ab:cd" + ("0" * 58) + "g"].each do |bad|
        expect_raises(ArgumentError, /Invalid :ca_fingerprint/) do
          FingerprintSpec.config({:ca_fingerprint => bad})
        end
      end
    end

    it "requires https" do
      expect_raises(ArgumentError, /requires the https scheme/) do
        FingerprintSpec.config({:scheme => "http", :ca_fingerprint => fingerprint})
      end
    end

    it "cannot be combined with :verify => false" do
      expect_raises(ArgumentError, /cannot be combined with `:verify => false`/) do
        FingerprintSpec.config({:ca_fingerprint => fingerprint, :verify => "false"})
      end
    end

    it "cannot be combined with :ca_file" do
      expect_raises(ArgumentError, /cannot be combined with `:ca_file`/) do
        FingerprintSpec.config({:ca_fingerprint => fingerprint, :ca_file => "/path/to/ca.crt"})
      end
    end

    it "does not include the fingerprint in an error message" do
      secret = "not-a-fingerprint-value"
      error = expect_raises(ArgumentError) { FingerprintSpec.config({:ca_fingerprint => secret}) }
      error.message.to_s.should_not contain secret
    end

    it "builds a verifying TLS context when set" do
      FingerprintSpec.config({:ca_fingerprint => fingerprint}).tls_context.should_not be_nil
    end
  end

  describe "handshake" do
    if SpecPKI::OPENSSL.nil?
      pending "pins a certificate in the presented chain (openssl not found)" { }
    else
      it "accepts a CA or server certificate pin and rejects any other" do
        SpecPKI.with_pki do |pki|
          pki.leaf("leaf", "ca")
          pki.serve(["leaf", "ca"]) do |port|
            FingerprintSpec.accepts(port, pki.fingerprint("ca"))
            FingerprintSpec.accepts(port, pki.fingerprint("leaf"))
            FingerprintSpec.rejects(port, "00" * 32)
          end
        end
      end

      it "rejects a server certificate that the pinned CA did not issue" do
        SpecPKI.with_pki do |pki|
          pki.ca("other-ca")
          pki.leaf("unrelated", "other-ca")
          pki.serve(["unrelated", "ca"]) do |port|
            FingerprintSpec.rejects(port, pki.fingerprint("ca"))
          end
        end
      end

      it "checks expiry for a CA pin but not for a server certificate pin" do
        SpecPKI.with_pki do |pki|
          pki.leaf("expired", "ca", expired: true)
          pki.serve(["expired", "ca"]) do |port|
            FingerprintSpec.rejects(port, pki.fingerprint("ca"))
            FingerprintSpec.accepts(port, pki.fingerprint("expired"))
          end
        end
      end

      it "checks the hostname for a CA pin" do
        SpecPKI.with_pki do |pki|
          pki.leaf("elsewhere", "ca", sans: "DNS:elsewhere.test")
          pki.serve(["elsewhere", "ca"]) do |port|
            FingerprintSpec.rejects(port, pki.fingerprint("ca"))
          end
        end
      end

      it "accepts a pinned intermediate CA" do
        SpecPKI.with_pki do |pki|
          pki.ca("intermediate", "ca")
          pki.leaf("leaf", "intermediate")
          pki.serve(["leaf", "intermediate"]) do |port|
            FingerprintSpec.accepts(port, pki.fingerprint("intermediate"))
          end
        end
      end
    end
  end
end
