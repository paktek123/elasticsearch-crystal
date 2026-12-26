require "http/server"
require "file_utils"

# Throwaway PKI made with the `openssl` CLI for TLS specs. Specs that use it must
# be skipped when `SpecPKI::OPENSSL` is nil.
module SpecPKI
  OPENSSL = Process.find_executable("openssl")
  SANS    = "DNS:localhost,IP:127.0.0.1"

  # A temporary directory of certificates; names refer to `<name>.crt` / `<name>.key`.
  class PKI
    def initialize(@dir : String)
    end

    def path(file : String) : String
      File.join(@dir, file)
    end

    def ca(name : String, issuer : String? = nil) : Nil
      issue(name, issuer, "basicConstraints=critical,CA:TRUE")
    end

    def leaf(name : String, issuer : String, sans = SANS, expired = false) : Nil
      issue(name, issuer, "basicConstraints=CA:FALSE\nsubjectAltName=#{sans}", expired)
    end

    def fingerprint(name : String) : String
      openssl(["x509", "-in", path("#{name}.crt"), "-noout", "-fingerprint", "-sha256"]).split('=', 2).last.strip
    end

    # Serves the certificates in `chain` (server certificate first) and yields the port.
    # With `client_ca`, the handshake requires a client certificate issued by that CA.
    # The headers of each request received are appended to `seen`.
    def serve(chain : Array(String), client_ca : String? = nil, seen : Array(HTTP::Headers)? = nil, &)
      File.write(path("chain.pem"), chain.join { |name| File.read(path("#{name}.crt")) })
      tls = OpenSSL::SSL::Context::Server.new
      tls.certificate_chain = path("chain.pem")
      tls.private_key = path("#{chain.first}.key")
      if client_ca
        tls.ca_certificates = path("#{client_ca}.crt")
        tls.verify_mode = OpenSSL::SSL::VerifyMode::PEER | OpenSSL::SSL::VerifyMode::FAIL_IF_NO_PEER_CERT
      end
      server = HTTP::Server.new do |ctx|
        seen.try &.<<(ctx.request.headers)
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

    # `openssl ca` is used for signing because it can set dates in the past.
    private def issue(name, issuer, extensions, expired = false)
      File.write(path("#{name}.ext"), extensions + "\n")
      key = ["-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes",
             "-keyout", path("#{name}.key"), "-subj", "/CN=#{name}"]
      openssl(["req", "-new", "-out", path("#{name}.csr")] + key)
      File.write(path("index.txt"), "")
      File.write(path("ca.cnf"), <<-CNF)
        [ca]
        default_ca = spec
        [spec]
        database = #{path("index.txt")}
        new_certs_dir = #{@dir}
        serial = #{path("serial")}
        default_md = sha256
        policy = any
        unique_subject = no
        [any]
        commonName = supplied
        CNF
      dates = expired ? ["-startdate", "20000101000000Z", "-enddate", "20000102000000Z"] : ["-days", "2"]
      signer = issuer ? ["-cert", path("#{issuer}.crt"), "-keyfile", path("#{issuer}.key")] : ["-selfsign", "-keyfile", path("#{name}.key")]
      openssl(["ca", "-batch", "-notext", "-rand_serial", "-config", path("ca.cnf"), "-extfile", path("#{name}.ext"),
               "-in", path("#{name}.csr"), "-out", path("#{name}.crt")] + signer + dates)
    end

    private def openssl(args : Array(String)) : String
      output = IO::Memory.new
      status = Process.run(OPENSSL.not_nil!, args, output: output, error: Process::Redirect::Close)
      raise "openssl #{args.first} failed" unless status.success?
      output.to_s
    end
  end

  def self.with_pki(&)
    dir = File.join(Dir.tempdir, "es-spec-pki-#{Random::Secure.hex(6)}")
    Dir.mkdir_p(dir)
    begin
      pki = PKI.new(dir)
      pki.ca("ca")
      yield pki
    ensure
      FileUtils.rm_rf(dir)
    end
  end
end
