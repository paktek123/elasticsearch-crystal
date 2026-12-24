require "../spec_helper_base"
require "./support/pki"

module ClientCertSpec
  def self.config(settings : Hash(Symbol, String))
    Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Config.normalize(settings))
  end

  # A TLS server that only completes a handshake with a client certificate issued by `ca`.
  def self.serve(pki : SpecPKI::PKI, &)
    tls = OpenSSL::SSL::Context::Server.new
    tls.certificate_chain = pki.path("server.crt")
    tls.private_key = pki.path("server.key")
    tls.ca_certificates = pki.path("ca.crt")
    tls.verify_mode = OpenSSL::SSL::VerifyMode::PEER | OpenSSL::SSL::VerifyMode::FAIL_IF_NO_PEER_CERT
    server = HTTP::Server.new do |ctx|
      ctx.response.content_type = "application/json"
      ctx.response.headers["X-Elastic-Product"] = "Elasticsearch"
      ctx.response.print %({"tagline":"You Know, for Search"})
    end
    port = server.bind_tls("127.0.0.1", 0, tls).port
    spawn { server.listen }
    begin
      yield port
    ensure
      server.close
    end
  end

  def self.request(port : Int32, pki : SpecPKI::PKI, extra : Hash(Symbol, String))
    settings = {:scheme => "https", :host => "127.0.0.1", :port => port.to_s, :ca_file => pki.path("ca.crt")}
    client = Elasticsearch::API::Client.new(settings.merge(extra))
    begin
      client.info.to_s
    ensure
      client.close
    end
  end
end

describe "Elasticsearch::API::Common::Config :client_cert / :client_key" do
  it "requires both settings" do
    [{:client_cert => "/tmp/client.crt"}, {:client_key => "/tmp/client.key"}].each do |half|
      expect_raises(ArgumentError, /must be set together/) do
        ClientCertSpec.config(half.merge({:scheme => "https"}))
      end
    end
  end

  it "requires https" do
    expect_raises(ArgumentError, /require the https scheme/) do
      Elasticsearch::API::Client.new({:client_cert => "/tmp/client.crt", :client_key => "/tmp/client.key"})
    end
  end

  it "redacts PEM text given instead of a path from printed settings" do
    ["-----BEGIN PRIVATE KEY----- c2VjcmV0", "c2VjcmV0\nc2VjcmV0"].each do |text|
      redacted = Elasticsearch::API::Auth.redact({:client_cert => text, :client_key => text})
      redacted.should eq({:client_cert => "[REDACTED]", :client_key => "[REDACTED]"})
    end
  end

  if SpecPKI::OPENSSL.nil?
    pending "loads and presents the certificate (openssl not found)" { }
  else
    it "names the path, not the contents, of a file that cannot be loaded" do
      SpecPKI.with_pki do |pki|
        pki.leaf("client", "ca")
        pki.leaf("other", "ca")
        File.write(pki.path("garbage"), "not-a-pem-secret")
        good = {:scheme => "https", :client_cert => pki.path("client.crt"), :client_key => pki.path("client.key")}

        [{:client_cert, "missing"}, {:client_key, "missing"}, {:client_cert, "garbage"},
         {:client_key, "garbage"}, {:client_key, "other.key"}].each do |(setting, file)|
          error = expect_raises(ArgumentError, /Cannot load :#{setting}/) do
            ClientCertSpec.config(good.merge({setting => pki.path(file)}))
          end
          error.message.to_s.should contain pki.path(file)
          error.message.to_s.should_not contain "not-a-pem-secret"
        end
      end
    end

    it "keeps PEM text given instead of a path out of the error" do
      SpecPKI.with_pki do |pki|
        pki.leaf("client", "ca")
        pem = File.read(pki.path("client.key"))
        body = pem.lines[1]
        good = {:scheme => "https", :client_cert => pki.path("client.crt"), :client_key => pki.path("client.key")}

        # The whole PEM, a one-line PEM and a bare multi-line body.
        [pem, pem.gsub('\n', ' '), pem.lines[1..-2].join('\n')].each do |text|
          [:client_cert, :client_key].each do |setting|
            error = expect_raises(ArgumentError, /Cannot load :#{setting}: expected a file path/) do
              ClientCertSpec.config(good.merge({setting => text}))
            end
            error.inspect_with_backtrace.should_not contain body
          end
        end
      end
    end

    it "rejects an RSA key with an EC certificate" do
      SpecPKI.with_pki do |pki|
        pki.leaf("client", "ca")
        status = Process.run(SpecPKI::OPENSSL.not_nil!, ["genpkey", "-algorithm", "RSA", "-out", pki.path("rsa.key")],
          error: Process::Redirect::Close)
        status.success?.should be_true

        expect_raises(ArgumentError, /Cannot load :client_key .*not matching the certificate/) do
          ClientCertSpec.config({:scheme => "https", :client_cert => pki.path("client.crt"), :client_key => pki.path("rsa.key")})
        end
      end
    end

    it "shows the paths, not the key material, in inspect" do
      SpecPKI.with_pki do |pki|
        pki.leaf("client", "ca")
        config = ClientCertSpec.config({:scheme => "https", :client_cert => pki.path("client.crt"), :client_key => pki.path("client.key")})
        config.inspect.should contain pki.path("client.key")
        config.inspect.should_not contain "PRIVATE KEY"
      end
    end

    it "is accepted by a server requiring a client certificate, and rejected without one" do
      SpecPKI.with_pki do |pki|
        pki.leaf("server", "ca")
        pki.leaf("client", "ca")
        identity = {:client_cert => pki.path("client.crt"), :client_key => pki.path("client.key")}
        ClientCertSpec.serve(pki) do |port|
          ClientCertSpec.request(port, pki, identity).should contain "You Know, for Search"
          # Also applies to the context used for certificate pinning.
          pinned = Elasticsearch::API::Client.new(identity.merge({:scheme => "https", :host => "127.0.0.1",
                                                                  :port => port.to_s, :ca_fingerprint => pki.fingerprint("ca")}))
          pinned.info.to_s.should contain "You Know, for Search"
          pinned.close

          # TLS 1.3 reports the server's rejection on the first read, not in the handshake.
          error = expect_raises(Exception) { ClientCertSpec.request(port, pki, {} of Symbol => String) }
          (error.is_a?(OpenSSL::SSL::Error) || error.is_a?(Elasticsearch::ConnectionError)).should be_true
        end
      end
    end
  end
end
