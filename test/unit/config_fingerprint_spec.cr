require "../spec_helper_base"
require "http/server"
require "socket"
require "file_utils"

# `:ca_fingerprint` parsing and certificate pinning. The handshake tests generate a
# CA and a leaf certificate with the `openssl` CLI and serve them from a local TLS
# server, so they need `openssl` on the PATH and are skipped without it.
describe "Elasticsearch::API::Common::Config :ca_fingerprint" do
  fingerprint = "AB:CD:" + ("0" * 60)

  describe "parsing" do
    it "accepts colons, lowercase and uppercase hex" do
      Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings{:scheme => "https", :ca_fingerprint => fingerprint}).ca_fingerprint
        .should eq("abcd" + ("0" * 60))
      Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings{:scheme => "https", :ca_fingerprint => "abcd" + ("0" * 60)}).ca_fingerprint
        .should eq("abcd" + ("0" * 60))
    end

    it "is nil when not set" do
      Elasticsearch::API::Common::Config.new(Settings.new).ca_fingerprint.should be_nil
    end

    it "rejects values that are not 64 hex digits" do
      ["", "abcd", "zz" + ("0" * 62), ("0" * 66), "ab:cd" + ("0" * 58) + "g"].each do |bad|
        expect_raises(ArgumentError, /Invalid :ca_fingerprint/) do
          Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings{:scheme => "https", :ca_fingerprint => bad})
        end
      end
    end

    it "requires https" do
      expect_raises(ArgumentError, /requires the https scheme/) do
        Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings{:host => "localhost", :ca_fingerprint => fingerprint})
      end
    end

    it "does not include the fingerprint in an error message" do
      secret = "not-a-fingerprint-value"
      error = expect_raises(ArgumentError) do
        Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings{:scheme => "https", :ca_fingerprint => secret})
      end
      error.message.to_s.should_not contain secret
    end

    it "builds a verifying TLS context when set" do
      Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings{:scheme => "https", :ca_fingerprint => fingerprint}).tls_context.should_not be_nil
    end
  end

  describe "handshake" do
    openssl = Process.find_executable("openssl")

    if openssl.nil?
      pending "pins a certificate in the presented chain (openssl not found)" { }
    else
      it "pins a certificate in the presented chain and rejects others" do
        dir = File.join(Dir.tempdir, "es-fingerprint-#{Random::Secure.hex(6)}")
        Dir.mkdir_p(dir)
        begin
          run_openssl = ->(args : Array(String)) do
            output = IO::Memory.new
            status = Process.run(openssl.not_nil!, args, output: output, error: Process::Redirect::Close)
            raise "openssl #{args.first} failed" unless status.success?
            output.to_s
          end
          ca_key = File.join(dir, "ca.key")
          ca_crt = File.join(dir, "ca.crt")
          leaf_key = File.join(dir, "leaf.key")
          leaf_csr = File.join(dir, "leaf.csr")
          leaf_crt = File.join(dir, "leaf.crt")
          chain = File.join(dir, "chain.crt")
          ext = File.join(dir, "ext.cnf")
          File.write(ext, "subjectAltName=DNS:localhost,IP:127.0.0.1\nbasicConstraints=CA:FALSE\n")

          run_openssl.call(["req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1",
                            "-nodes", "-keyout", ca_key, "-out", ca_crt, "-days", "2", "-subj", "/CN=test-ca"])
          run_openssl.call(["req", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1",
                            "-nodes", "-keyout", leaf_key, "-out", leaf_csr, "-subj", "/CN=localhost"])
          run_openssl.call(["x509", "-req", "-in", leaf_csr, "-CA", ca_crt, "-CAkey", ca_key, "-CAcreateserial",
                            "-out", leaf_crt, "-days", "2", "-extfile", ext])
          File.write(chain, File.read(leaf_crt) + File.read(ca_crt))

          digest = ->(cert : String) do
            out = run_openssl.call(["x509", "-in", cert, "-noout", "-fingerprint", "-sha256"])
            out.split('=', 2).last.strip
          end
          ca_fp = digest.call(ca_crt)
          leaf_fp = digest.call(leaf_crt)

          server_tls = OpenSSL::SSL::Context::Server.new
          server_tls.certificate_chain = chain
          server_tls.private_key = leaf_key
          port = TCPServer.open("127.0.0.1", 0) { |s| s.local_address.port }
          server = HTTP::Server.new { |ctx| ctx.response.print "ok" }
          server.bind_tls("127.0.0.1", port, server_tls)
          spawn { server.listen }
          begin
            # The CA is not the leaf, but it is in the presented chain.
            [ca_fp, leaf_fp].each do |pin|
              config = Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings{:scheme => "https", :host => "127.0.0.1", :port => port, :ca_fingerprint => pin})
              client = HTTP::Client.new("127.0.0.1", port, tls: config.tls_context)
              client.get("/").body.should eq "ok"
              client.close
            end

            wrong = Elasticsearch::API::Common::Config.new(Elasticsearch::API::Common::Settings{:scheme => "https", :host => "127.0.0.1", :port => port,
                                                                                                :ca_fingerprint => "00" * 32})
            expect_raises(OpenSSL::SSL::Error) do
              HTTP::Client.new("127.0.0.1", port, tls: wrong.tls_context).get("/")
            end
          ensure
            server.close
          end
        ensure
          FileUtils.rm_rf(dir)
        end
      end
    end
  end
end
